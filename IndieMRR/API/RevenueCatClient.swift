import Foundation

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

    func fetchAllProjectMetrics(keys: [RevenueCatKeyEntry]) async throws -> [ProjectMetrics] {
        var pairs: [(project: RevenueCatProject, secretKey: String)] = []
        var seenProjectIDs: Set<String> = []

        for entry in keys {
            let key = entry.trimmedSecretKey
            guard !key.isEmpty else { continue }
            let projects = try await fetchProjects(secretKey: key)
            for project in projects where seenProjectIDs.insert(project.id).inserted {
                pairs.append((project: project, secretKey: key))
            }
        }

        guard !pairs.isEmpty else { return [] }

        return try await withThrowingTaskGroup(of: ProjectMetrics.self) { group in
            var results: [ProjectMetrics] = []
            results.reserveCapacity(pairs.count)

            var iterator = pairs.makeIterator()
            var inFlight = 0

            while inFlight < Self.maxConcurrentOverviewFetches, let next = iterator.next() {
                inFlight += 1
                group.addTask {
                    try await self.fetchOverview(project: next.project, secretKey: next.secretKey)
                }
            }

            while let metric = try await group.next() {
                results.append(metric)
                if let next = iterator.next() {
                    group.addTask {
                        try await self.fetchOverview(project: next.project, secretKey: next.secretKey)
                    }
                }
            }

            return results
        }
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
