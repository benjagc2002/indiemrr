import Foundation
import WidgetKit

struct IndieMRRTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct IndieMRRTimelineProvider: TimelineProvider {
    private let snapshotStore = SnapshotStore()

    func placeholder(in context: Context) -> IndieMRRTimelineEntry {
        IndieMRRTimelineEntry(date: Date(), snapshot: DemoData.snapshot())
    }

    func getSnapshot(in context: Context, completion: @escaping (IndieMRRTimelineEntry) -> Void) {
        let now = Date()
        let stored = snapshotStore.load()
        if context.isPreview, stored == nil || stored?.isConfigured == false {
            completion(IndieMRRTimelineEntry(date: now, snapshot: DemoData.snapshot(referenceDate: now)))
            return
        }
        completion(IndieMRRTimelineEntry(date: now, snapshot: stored ?? .unconfigured()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<IndieMRRTimelineEntry>) -> Void) {
        let now = Date()
        let snapshot = snapshotStore.load() ?? .unconfigured()

        var entries = [IndieMRRTimelineEntry(date: now, snapshot: snapshot)]

        // Schedule an automatic transition entry right when the snapshot crosses the 2-hour staleness mark.
        if snapshot.isConfigured,
           !snapshot.isDemoMode,
           let lastUpdated = snapshot.lastUpdated,
           !snapshot.isStale(at: now)
        {
            let staleAt = lastUpdated.addingTimeInterval(StalenessEvaluator.defaultThreshold + 5)
            if staleAt > now {
                entries.append(IndieMRRTimelineEntry(date: staleAt, snapshot: snapshot))
            }
        }

        let nextRefresh = now.addingTimeInterval(30 * 60)
        completion(Timeline(entries: entries, policy: .after(nextRefresh)))
    }
}
