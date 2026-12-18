import Foundation

struct RevenueCatKeyEntry: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    var label: String
    var secretKey: String

    init(id: UUID = UUID(), label: String = "", secretKey: String) {
        self.id = id
        self.label = label.trimmingCharacters(in: .whitespacesAndNewlines)
        self.secretKey = secretKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var displayLabel: String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "RevenueCat Key" : trimmed
    }

    var trimmedSecretKey: String {
        secretKey.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isValidFormat: Bool {
        let key = trimmedSecretKey
        return key.hasPrefix("sk_") && key.count >= 8
    }

    var maskedKey: String {
        let key = trimmedSecretKey
        guard key.count > 7 else { return "sk_••••" }
        let suffix = key.suffix(4)
        return "sk_••••\(suffix)"
    }
}

struct RevenueCatProject: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let name: String
}

struct ProjectMetrics: Codable, Identifiable, Equatable, Sendable {
    var id: String { projectID }

    let projectID: String
    let projectName: String
    let mrr: Double
    let revenue28d: Double
    let activeSubscriptions: Int
    let activeTrials: Int
    let newCustomers: Int
    let activeUsers: Int
    let currencyCode: String
    let currencySymbol: String
    let lastUpdatedAt: Date?
}

enum RevenueCatError: LocalizedError, Equatable, Sendable {
    case invalidKeyFormat
    case unauthorized
    case missingOverviewPermission(projectName: String?)
    case rateLimited(retryAfterSeconds: Int?)
    case httpError(statusCode: Int, message: String?)
    case invalidResponse
    case decodingFailed(String)
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .invalidKeyFormat:
            return "RevenueCat API v2 secret keys must start with sk_."
        case .unauthorized:
            return "Invalid RevenueCat API key (HTTP 401). Check your secret key in Settings."
        case .missingOverviewPermission(let projectName):
            if let projectName, !projectName.isEmpty {
                return "API key lacks charts_metrics:overview:read permission for \(projectName)."
            }
            return "API key lacks charts_metrics:overview:read permission."
        case .rateLimited(let retryAfter):
            if let retryAfter {
                return "RevenueCat rate limit reached (HTTP 429). Retry in \(retryAfter)s."
            }
            return "RevenueCat rate limit reached (HTTP 429). Will retry automatically."
        case .httpError(let statusCode, let message):
            if let message, !message.isEmpty {
                return "RevenueCat API error (\(statusCode)): \(message)"
            }
            return "RevenueCat API error (HTTP \(statusCode))."
        case .invalidResponse:
            return "Received an invalid response from RevenueCat."
        case .decodingFailed(let detail):
            return "Could not parse RevenueCat response: \(detail)"
        case .networkError(let detail):
            return "Network error contacting RevenueCat: \(detail)"
        }
    }
}

enum RevenueCatParser {
    static func validateHTTPStatus(
        _ statusCode: Int,
        body: Data?,
        retryAfterHeader: String? = nil,
        projectName: String? = nil
    ) throws {
        switch statusCode {
        case 200..<300:
            return
        case 401:
            throw RevenueCatError.unauthorized
        case 403:
            throw RevenueCatError.missingOverviewPermission(projectName: projectName)
        case 429:
            let retryAfter = retryAfterHeader.flatMap { Int($0.trimmingCharacters(in: .whitespaces)) }
            throw RevenueCatError.rateLimited(retryAfterSeconds: retryAfter)
        default:
            let message = extractErrorMessage(from: body)
            throw RevenueCatError.httpError(statusCode: statusCode, message: message)
        }
    }

    static func parseProjects(from data: Data) throws -> (projects: [RevenueCatProject], nextPage: String?) {
        let jsonObject: Any
        do {
            jsonObject = try JSONSerialization.jsonObject(with: data, options: [])
        } catch {
            throw RevenueCatError.decodingFailed("invalid JSON")
        }

        guard let root = jsonObject as? [String: Any] else {
            throw RevenueCatError.decodingFailed("expected JSON object for projects list")
        }

        let rawItems = root["items"] as? [[String: Any]] ?? []
        var projects: [RevenueCatProject] = []
        projects.reserveCapacity(rawItems.count)

        for item in rawItems {
            guard let id = item["id"] as? String, !id.isEmpty else {
                continue
            }
            let rawName = (item["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let name = (rawName?.isEmpty == false) ? rawName! : id
            projects.append(RevenueCatProject(id: id, name: name))
        }

        let nextPage: String?
        if let rawNext = root["next_page"] as? String, !rawNext.isEmpty {
            nextPage = rawNext
        } else {
            nextPage = nil
        }

        return (projects, nextPage)
    }

    static func parseOverview(
        from data: Data,
        projectID: String,
        projectName: String
    ) throws -> ProjectMetrics {
        let jsonObject: Any
        do {
            jsonObject = try JSONSerialization.jsonObject(with: data, options: [])
        } catch {
            throw RevenueCatError.decodingFailed("invalid JSON")
        }

        guard let root = jsonObject as? [String: Any] else {
            throw RevenueCatError.decodingFailed("expected JSON object for overview metrics")
        }

        guard let rawMetrics = root["metrics"] as? [[String: Any]] else {
            // If `metrics` key is missing entirely on a non-error payload, treat defensively as empty
            if root["metrics"] == nil {
                return ProjectMetrics(
                    projectID: projectID,
                    projectName: projectName,
                    mrr: 0,
                    revenue28d: 0,
                    activeSubscriptions: 0,
                    activeTrials: 0,
                    newCustomers: 0,
                    activeUsers: 0,
                    currencyCode: "USD",
                    currencySymbol: "$",
                    lastUpdatedAt: nil
                )
            }
            throw RevenueCatError.decodingFailed("`metrics` is not an array")
        }

        var mrr: Double = 0
        var revenue28d: Double = 0
        var activeSubscriptions: Int = 0
        var activeTrials: Int = 0
        var newCustomers: Int = 0
        var activeUsers: Int = 0
        var mrrCurrency: (code: String, symbol: String)?
        var revenueCurrency: (code: String, symbol: String)?
        var latestUpdate: Date?

        for item in rawMetrics {
            guard let metricID = (item["id"] as? String)?.lowercased() else {
                continue
            }

            if let updated = parseMetricTimestamp(from: item) {
                if let existing = latestUpdate {
                    if updated > existing { latestUpdate = updated }
                } else {
                    latestUpdate = updated
                }
            }

            guard let numericValue = parseDouble(item["value"]), numericValue.isFinite else {
                continue
            }

            let unit = item["unit"] as? String

            switch metricID {
            case "mrr":
                mrr = numericValue
                if let parsedCurrency = parseCurrency(fromUnit: unit) {
                    mrrCurrency = parsedCurrency
                }
            case "revenue":
                revenue28d = numericValue
                if let parsedCurrency = parseCurrency(fromUnit: unit) {
                    revenueCurrency = parsedCurrency
                }
            case "active_subscriptions":
                activeSubscriptions = max(0, Int(numericValue.rounded()))
            case "active_trials":
                activeTrials = max(0, Int(numericValue.rounded()))
            case "new_customers":
                newCustomers = max(0, Int(numericValue.rounded()))
            case "active_users":
                activeUsers = max(0, Int(numericValue.rounded()))
            default:
                // Unknown metric IDs are ignored defensively.
                continue
            }
        }

        let resolvedCurrency = mrrCurrency ?? revenueCurrency ?? (code: "USD", symbol: "$")

        return ProjectMetrics(
            projectID: projectID,
            projectName: projectName,
            mrr: mrr,
            revenue28d: revenue28d,
            activeSubscriptions: activeSubscriptions,
            activeTrials: activeTrials,
            newCustomers: newCustomers,
            activeUsers: activeUsers,
            currencyCode: resolvedCurrency.code,
            currencySymbol: resolvedCurrency.symbol,
            lastUpdatedAt: latestUpdate
        )
    }

    static func parseCurrency(fromUnit unit: String?) -> (code: String, symbol: String)? {
        guard let raw = unit?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }

        switch raw {
        case "$", "US$", "USD":
            return ("USD", "$")
        case "€", "EUR":
            return ("EUR", "€")
        case "£", "GBP":
            return ("GBP", "£")
        case "¥", "JPY":
            return ("JPY", "¥")
        case "CA$", "CAD":
            return ("CAD", "CA$")
        case "A$", "AUD":
            return ("AUD", "A$")
        case "CHF":
            return ("CHF", "CHF ")
        case "R$", "BRL":
            return ("BRL", "R$")
        case "₹", "INR":
            return ("INR", "₹")
        case "#", "%":
            return nil
        default:
            let upper = raw.uppercased()
            if upper.count == 3, upper.allSatisfy(\.isASCII), upper.allSatisfy(\.isLetter) {
                return (upper, currencySymbol(forCode: upper))
            }
            return nil
        }
    }

    static func currencySymbol(forCode code: String) -> String {
        switch code.uppercased() {
        case "USD": return "$"
        case "EUR": return "€"
        case "GBP": return "£"
        case "JPY": return "¥"
        case "CAD": return "CA$"
        case "AUD": return "A$"
        case "BRL": return "R$"
        case "INR": return "₹"
        default:
            let formatter = NumberFormatter()
            formatter.numberStyle = .currency
            formatter.currencyCode = code.uppercased()
            formatter.locale = Locale(identifier: "en_US")
            return formatter.currencySymbol ?? "\(code.uppercased()) "
        }
    }

    private static func parseDouble(_ raw: Any?) -> Double? {
        guard let raw, !(raw is NSNull) else { return nil }
        if let number = raw as? NSNumber {
            // Avoid interpreting JSON booleans (`true`/`false`) as 1/0.
            if CFGetTypeID(number) == CFBooleanGetTypeID() {
                return nil
            }
            return number.doubleValue
        }
        if let double = raw as? Double { return double }
        if let int = raw as? Int { return Double(int) }
        if let string = raw as? String {
            return Double(string.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }

    private static func parseMetricTimestamp(from item: [String: Any]) -> Date? {
        if let iso = item["last_updated_at_iso8601"] as? String {
            let formatterWithFractional = ISO8601DateFormatter()
            formatterWithFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatterWithFractional.date(from: iso) {
                return date
            }
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime]
            if let date = formatter.date(from: iso) {
                return date
            }
        }
        if let epoch = parseDouble(item["last_updated_at"]) {
            // RevenueCat v2 returns timestamps in milliseconds when > 1e12, or seconds otherwise.
            let seconds = epoch > 1_000_000_000_000 ? epoch / 1000.0 : epoch
            return Date(timeIntervalSince1970: seconds)
        }
        return nil
    }

    private static func extractErrorMessage(from body: Data?) -> String? {
        guard let body, !body.isEmpty,
              let json = try? JSONSerialization.jsonObject(with: body) as? [String: Any]
        else {
            return nil
        }
        if let message = json["message"] as? String, !message.isEmpty {
            return message
        }
        if let detail = json["detail"] as? String, !detail.isEmpty {
            return detail
        }
        return nil
    }
}
