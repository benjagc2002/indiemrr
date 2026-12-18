import Foundation

enum MetricsAggregator {
    static func aggregate(
        projects: [ProjectMetrics],
        history: MRRHistoryData,
        appearanceMode: AppearanceMode,
        asOf now: Date = Date(),
        lastError: String? = nil
    ) -> WidgetSnapshot {
        // Deduplicate projects by ID if multiple keys have overlapping project access.
        var byID: [String: ProjectMetrics] = [:]
        for project in projects {
            if let existing = byID[project.projectID] {
                if let lhs = project.lastUpdatedAt, let rhs = existing.lastUpdatedAt, lhs >= rhs {
                    byID[project.projectID] = project
                } else if existing.lastUpdatedAt == nil {
                    byID[project.projectID] = project
                }
            } else {
                byID[project.projectID] = project
            }
        }

        let sorted = byID.values.sorted { lhs, rhs in
            if lhs.mrr != rhs.mrr {
                return lhs.mrr > rhs.mrr
            }
            let nameOrder = lhs.projectName.localizedCaseInsensitiveCompare(rhs.projectName)
            if nameOrder != .orderedSame {
                return nameOrder == .orderedAscending
            }
            return lhs.projectID < rhs.projectID
        }

        let totalMRR = sorted.reduce(0.0) { $0 + $1.mrr }
        let totalRevenue28d = sorted.reduce(0.0) { $0 + $1.revenue28d }
        let newCustomers = sorted.reduce(0) { $0 + $1.newCustomers }
        let activeTrials = sorted.reduce(0) { $0 + $1.activeTrials }
        let activeSubscriptions = sorted.reduce(0) { $0 + $1.activeSubscriptions }
        let activeUsers = sorted.reduce(0) { $0 + $1.activeUsers }

        let currencyCode = sorted.first?.currencyCode ?? "USD"
        let currencySymbol = sorted.first?.currencySymbol ?? "$"

        let delta = MRRHistoryStore.delta30Days(
            history: history,
            currentMRR: totalMRR,
            asOf: now
        )
        let sparkline = MRRHistoryStore.sparklineSeries(
            history: history,
            days: 30,
            asOf: now,
            currentMRR: totalMRR
        )

        let projectSnapshots = sorted.map { project in
            ProjectSnapshot(
                id: project.projectID,
                name: project.projectName,
                mrr: project.mrr,
                revenue28d: project.revenue28d,
                activeTrials: project.activeTrials,
                activeSubscriptions: project.activeSubscriptions
            )
        }

        return WidgetSnapshot(
            schemaVersion: WidgetSnapshot.currentSchemaVersion,
            isConfigured: true,
            isDemoMode: false,
            appearanceMode: appearanceMode,
            currencyCode: currencyCode,
            currencySymbol: currencySymbol,
            totalMRR: totalMRR,
            totalRevenue28d: totalRevenue28d,
            newCustomers: newCustomers,
            activeTrials: activeTrials,
            activeSubscriptions: activeSubscriptions,
            activeUsers: activeUsers,
            delta30dPercent: delta?.percentChange,
            delta30dAmount: delta?.amountChange,
            sparklineValues: sparkline,
            projects: projectSnapshots,
            lastUpdated: now,
            lastError: lastError
        )
    }
}
