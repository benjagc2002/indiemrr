import Foundation

struct MetricsFetchResult: Equatable, Sendable {
    let projects: [ProjectMetrics]
    /// Non-fatal problem summary (some keys/projects failed); nil when everything succeeded.
    let warning: String?
}

struct RevenueCatClient: Sendable {
    private static let baseURL = URL(string: "https://api.revenuecat.com")!
    private static let maxPages = 10
    private static let maxConcurrentOverviewFetches = 4

    private let session: URLSession

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 20
            config.timeoutIntervalForResource = 45
            config.httpCookieAcceptPolicy = .never
            config.httpShouldSetCookies = false
            self.session = URLSession(configuration: config)
        }
    }

    func testKey(_ secretKey: String) async throws -> [RevenueCatProject] {
        let trimmed = secretKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("sk_"), trimmed.count >= 8 else {
            throw RevenueCatError.invalidKeyFormat
        }

        let projects = try await fetchProjects(secretKey: trimmed)
        if let first = projects.first {
            // Verify charts_metrics:overview:read permission up front so 403 surfaces during setup.
            _ = try await fetchOverview(project: first, secretKey: trimmed)
        }
        return projects
    }

    /// Aggregates every project reachable with the given keys. A key (or project) that fails does not
    /// discard the others: the failure is summarized in `warning`. Throws only if nothing succeeded
    /// (or on cancellation).
    func fetchAllProjectMetrics(keys: [RevenueCatKeyEntry]) async throws -> MetricsFetchResult {
        // Every key that can see a project, in key order: if the first one lacks a permission
        // (e.g. charts_metrics), the overview is retried with the next one.
        var pairs: [(project: RevenueCatProject, secretKeys: [String])] = []
        var indexByProjectID: [String: Int] = [:]
        var failures: [Error] = []

        for entry in keys {
            let key = entry.trimmedSecretKey
            guard !key.isEmpty else { continue }
            do {
                let projects = try await fetchProjects(secretKey: key)
                for project in projects {
                    if let index = indexByProjectID[project.id] {
                        pairs[index].secretKeys.append(key)
                    } else {
                        indexByProjectID[project.id] = pairs.count
                        pairs.append((project: project, secretKeys: [key]))
                    }
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                try Task.checkCancellation()
                failures.append(error)
            }
        }

        guard !pairs.isEmpty else {
            if let first = failures.first { throw first }
            return MetricsFetchResult(projects: [], warning: nil)
        }

        let outcomes = await withTaskGroup(of: Result<ProjectMetrics, Error>.self) { group in
            var results: [Result<ProjectMetrics, Error>] = []
            results.reserveCapacity(pairs.count)

            var iterator = pairs.makeIterator()
            var inFlight = 0

            func add(_ next: (project: RevenueCatProject, secretKeys: [String])) {
                group.addTask {
                    var lastError: Error = RevenueCatError.invalidResponse
                    for key in next.secretKeys {
                        do {
                            return .success(try await self.fetchOverview(project: next.project, secretKey: key))
                        } catch is CancellationError {
                            return .failure(CancellationError())
                        } catch {
                            lastError = error
                        }
                    }
                    return .failure(lastError)
                }
            }

            while inFlight < Self.maxConcurrentOverviewFetches, let next = iterator.next() {
                inFlight += 1
                add(next)
            }

            while let outcome = await group.next() {
                results.append(outcome)
                if let next = iterator.next() { add(next) }
            }
            return results
        }

        try Task.checkCancellation()

        var metrics: [ProjectMetrics] = []
        for outcome in outcomes {
            switch outcome {
            case .success(let metric): metrics.append(metric)
            case .failure(let error):
                if error is CancellationError { throw error }
                failures.append(error)
            }
        }

        guard !metrics.isEmpty else {
            if let first = failures.first { throw first }
            return MetricsFetchResult(projects: [], warning: nil)
        }
        return MetricsFetchResult(projects: metrics, warning: Self.warningSummary(for: failures))
    }

    /// e.g. "2 keys failed: API key lacks charts_metrics:overview:read permission." Never includes keys.
    private static func warningSummary(for failures: [Error]) -> String? {
        guard !failures.isEmpty else { return nil }
        var seen: Set<String> = []
        let messages = failures.map { $0.localizedDescription }.filter { seen.insert($0).inserted }
        let noun = failures.count == 1 ? "key failed" : "keys failed"
        return "\(failures.count) \(noun): " + messages.joined(separator: " ")
    }

    func fetchProjects(secretKey: String) async throws -> [RevenueCatProject] {
        var allProjects: [RevenueCatProject] = []
        var nextURL: URL? = Self.baseURL.appendingPathComponent("v2/projects")
        var pageCount = 0

        while let url = nextURL, pageCount < Self.maxPages {
            try Task.checkCancellation()
            pageCount += 1

            let data = try await performGET(url: url, secretKey: secretKey, projectName: nil)
            let page = try RevenueCatParser.parseProjects(from: data)
            allProjects.append(contentsOf: page.projects)

            if let nextPath = page.nextPage {
                nextURL = resolvePaginationURL(nextPath)
            } else {
                nextURL = nil
            }
        }

        return allProjects
    }

    func fetchOverview(project: RevenueCatProject, secretKey: String) async throws -> ProjectMetrics {
        let encodedID = project.id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? project.id
        guard let url = URL(string: "/v2/projects/\(encodedID)/metrics/overview", relativeTo: Self.baseURL)?.absoluteURL else {
            throw RevenueCatError.invalidResponse
        }

        let data = try await performGET(url: url, secretKey: secretKey, projectName: project.name)
        return try RevenueCatParser.parseOverview(
            from: data,
            projectID: project.id,
            projectName: project.name
        )
    }

    private func performGET(url: URL, secretKey: String, projectName: String?) async throws -> Data {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(secretKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw RevenueCatError.networkError(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw RevenueCatError.invalidResponse
        }

        let retryAfter = http.value(forHTTPHeaderField: "Retry-After")
        try RevenueCatParser.validateHTTPStatus(
            http.statusCode,
            body: data,
            retryAfterHeader: retryAfter,
            projectName: projectName
        )

        return data
    }

    private func resolvePaginationURL(_ nextPage: String) -> URL? {
        if let absolute = URL(string: nextPage),
           let host = absolute.host?.lowercased(),
           host == "api.revenuecat.com",
           absolute.scheme?.lowercased() == "https"
        {
            return absolute
        }
        if nextPage.hasPrefix("/") {
            return URL(string: nextPage, relativeTo: Self.baseURL)?.absoluteURL
        }
        return nil
    }
}
