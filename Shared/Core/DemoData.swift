import Foundation

enum DemoData {
    /// Goal shown in demo mode and in the README screenshots.
    static let goalAmount: Double = 2_500

    static func isDemoLaunch() -> Bool {
        if UserDefaults.standard.bool(forKey: "demo") {
            return true
        }
        let args = ProcessInfo.processInfo.arguments
        if let idx = args.firstIndex(of: "-demo"), idx + 1 < args.count {
            let value = args[idx + 1].lowercased()
            return value == "yes" || value == "true" || value == "1"
        }
        return args.contains("--demo")
    }

    static func snapshot(
        appearanceMode: AppearanceMode = .automatic,
        referenceDate: Date = Date()
    ) -> WidgetSnapshot {
        let projects: [ProjectSnapshot] = [
            ProjectSnapshot(
                id: "demo-lumen",
                name: "Lumen",
                mrr: 684,
                revenue28d: 742,
                activeTrials: 24,
                activeSubscriptions: 118
            ),
            ProjectSnapshot(
                id: "demo-fjord",
                name: "Fjord",
                mrr: 412,
                revenue28d: 448,
                activeTrials: 14,
                activeSubscriptions: 74
            ),
            ProjectSnapshot(
                id: "demo-tallies",
                name: "Tallies",
                mrr: 188,
                revenue28d: 216,
                activeTrials: 8,
                activeSubscriptions: 41
            )
        ]

        // 30-day synthetic upward curve from $1,146 -> $1,284 (+12.0%).
        let sparkline: [Double] = [
            1146, 1152, 1149, 1158, 1164, 1160,
            1169, 1175, 1172, 1184, 1190, 1188,
            1196, 1204, 1201, 1212, 1218, 1215,
            1226, 1232, 1229, 1241, 1248, 1245,
            1256, 1264, 1260, 1271, 1278, 1284
        ]

        return WidgetSnapshot(
            schemaVersion: WidgetSnapshot.currentSchemaVersion,
            isConfigured: true,
            isDemoMode: true,
            appearanceMode: appearanceMode,
            currencyCode: "USD",
            currencySymbol: "$",
            totalMRR: 1284,
            totalRevenue28d: 1406,
            newCustomers: 37,
            activeTrials: 46,
            activeSubscriptions: 233,
            activeUsers: 1842,
            delta30dPercent: 12.04,
            delta30dAmount: 138,
            sparklineValues: sparkline,
            projects: projects,
            lastUpdated: referenceDate,
            lastError: nil,
            goalAmount: goalAmount
        )
    }
}
