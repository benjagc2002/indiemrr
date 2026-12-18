import Foundation

struct MRRHistoryData: Codable, Equatable, Sendable {
    var schemaVersion: Int
    /// Maps UTC ISO date (`yyyy-MM-dd`) -> `[projectID: mrr]`.
    var dailyByDate: [String: [String: Double]]

    init(schemaVersion: Int = 1, dailyByDate: [String: [String: Double]] = [:]) {
        self.schemaVersion = schemaVersion
        self.dailyByDate = dailyByDate
    }
}

struct MRRDelta: Equatable, Sendable {
    let currentMRR: Double
    let baselineMRR: Double
    let baselineDateKey: String
    let amountChange: Double
    let percentChange: Double?
}

enum SparklineNormalizer {
    /// Normalizes raw values into `[0.0, 1.0]` for sparkline rendering.
    /// - Empty -> `[]`
    /// - Single point or flat series -> `0.5`
    static func normalize(_ values: [Double]) -> [Double] {
        guard !values.isEmpty else { return [] }
        guard values.count > 1 else { return [0.5] }

        let finite = values.map { $0.isFinite ? $0 : 0 }
        guard let minVal = finite.min(), let maxVal = finite.max() else {
            return []
        }

        let span = maxVal - minVal
        guard span > 0 else {
            return Array(repeating: 0.5, count: finite.count)
        }

        return finite.map { value in
            let normalized = (value - minVal) / span
            return min(max(normalized, 0.0), 1.0)
        }
    }
}

struct MRRHistoryStore: Sendable {
    private static let maxRetentionDays = 365
    private static let deltaLookbackDays = 30
    private static let deltaToleranceDays = 4

    let fileURL: URL

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            self.fileURL = appSupport
                .appendingPathComponent("IndieMRR", isDirectory: true)
                .appendingPathComponent("history.json")
        }
    }

    func load() -> MRRHistoryData {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(MRRHistoryData.self, from: data)
        else {
            return MRRHistoryData()
        }
        return decoded
    }

    func save(_ history: MRRHistoryData) throws {
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(history)
        try data.write(to: fileURL, options: .atomic)
    }

    func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }

    @discardableResult
    func record(projects: [ProjectMetrics], on date: Date = Date()) throws -> MRRHistoryData {
        var history = load()
        let key = Self.dateKey(for: date)

        var dayMap: [String: Double] = [:]
        for project in projects {
            dayMap[project.projectID] = project.mrr
        }
        history.dailyByDate[key] = dayMap

        // Prune records older than retention window.
        if let cutoffDate = Self.utcCalendar.date(byAdding: .day, value: -Self.maxRetentionDays, to: date) {
            let cutoffKey = Self.dateKey(for: cutoffDate)
            history.dailyByDate = history.dailyByDate.filter { $0.key >= cutoffKey }
        }

        try save(history)
        return history
    }

    static func delta30Days(
        history: MRRHistoryData,
        currentMRR: Double,
        asOf date: Date,
        projectIDs: Set<String>? = nil
    ) -> MRRDelta? {
        guard let targetDate = utcCalendar.date(byAdding: .day, value: -deltaLookbackDays, to: date) else {
            return nil
        }

        let targetKey = dateKey(for: targetDate)

        // 1. Exact 30-day match.
        if let exact = history.dailyByDate[targetKey] {
            let baseline = totalMRR(in: exact, projectIDs: projectIDs)
            return makeDelta(currentMRR: currentMRR, baselineMRR: baseline, dateKey: targetKey)
        }

        // 2. Nearest recorded date within ±tolerance days of 30 days ago (preferring older on tie).
        for offset in 1...deltaToleranceDays {
            if let olderDate = utcCalendar.date(byAdding: .day, value: -offset, to: targetDate) {
                let olderKey = dateKey(for: olderDate)
                if let entry = history.dailyByDate[olderKey] {
                    let baseline = totalMRR(in: entry, projectIDs: projectIDs)
                    return makeDelta(currentMRR: currentMRR, baselineMRR: baseline, dateKey: olderKey)
                }
            }
            if let newerDate = utcCalendar.date(byAdding: .day, value: offset, to: targetDate) {
                let newerKey = dateKey(for: newerDate)
                if let entry = history.dailyByDate[newerKey] {
                    let baseline = totalMRR(in: entry, projectIDs: projectIDs)
                    return makeDelta(currentMRR: currentMRR, baselineMRR: baseline, dateKey: newerKey)
                }
            }
        }

        return nil
    }

    static func sparklineSeries(
        history: MRRHistoryData,
        days: Int = 30,
        asOf date: Date,
        currentMRR: Double? = nil,
        projectIDs: Set<String>? = nil
    ) -> [Double] {
        let clampedDays = max(1, days)
        let todayKey = dateKey(for: date)
        let startDate = utcCalendar.date(byAdding: .day, value: -(clampedDays - 1), to: date) ?? date
        let startKey = dateKey(for: startDate)

        var sortedKeys = history.dailyByDate.keys
            .filter { $0 >= startKey && $0 <= todayKey }
            .sorted()

        var values = sortedKeys.compactMap { key -> Double? in
            guard let entry = history.dailyByDate[key] else { return nil }
            return totalMRR(in: entry, projectIDs: projectIDs)
        }

        if let currentMRR {
            if sortedKeys.last == todayKey, !values.isEmpty {
                values[values.count - 1] = currentMRR
            } else {
                sortedKeys.append(todayKey)
                values.append(currentMRR)
            }
        }

        return values
    }

    static func dateKey(for date: Date) -> String {
        let comps = utcCalendar.dateComponents([.year, .month, .day], from: date)
        let year = comps.year ?? 1970
        let month = comps.month ?? 1
        let day = comps.day ?? 1
        return String(format: "%04d-%02d-%02d", year, month, day)
    }

    private static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private static func totalMRR(in entry: [String: Double], projectIDs: Set<String>?) -> Double {
        guard let projectIDs, !projectIDs.isEmpty else {
            return entry.values.reduce(0, +)
        }
        return entry.reduce(0.0) { partial, pair in
            projectIDs.contains(pair.key) ? partial + pair.value : partial
        }
    }

    private static func makeDelta(
        currentMRR: Double,
        baselineMRR: Double,
        dateKey: String
    ) -> MRRDelta {
        let amount = currentMRR - baselineMRR
        let percent: Double? = baselineMRR > 0 ? ((amount / baselineMRR) * 100.0) : nil
        return MRRDelta(
            currentMRR: currentMRR,
            baselineMRR: baselineMRR,
            baselineDateKey: dateKey,
            amountChange: amount,
            percentChange: percent
        )
    }
}
