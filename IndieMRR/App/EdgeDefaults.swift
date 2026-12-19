import Foundation

/// IndieMRR's persisted EdgeKit setup: key prefix, the old on/off key, and the first-run defaults.
extension EdgeConfiguration {
    static let indieMRRPrefix = "indiemrr.edge."
    static let indieMRRLegacyEnabledKey = "indiemrr.showEdgeTab"

    /// First run lands in the bottom-left corner at size M. An existing choice, or the old on/off
    /// switch, is kept: the old value becomes `enabled` and the old key is removed.
    static func seedIndieMRRDefaults(in defaults: UserDefaults) {
        let hadStored = defaults.data(forKey: storageKey(prefix: indieMRRPrefix)) != nil
        var config = load(from: defaults, prefix: indieMRRPrefix, legacyEnabledKey: indieMRRLegacyEnabledKey)
        guard !hadStored else { return }
        config.placement = .bottomLeft
        config.size = .medium
        config.save(to: defaults, prefix: indieMRRPrefix)
        // The old nub's side and position no longer mean anything.
        defaults.removeObject(forKey: "indiemrr.edgeSide")
        defaults.removeObject(forKey: "indiemrr.edgeTabPosition")
    }
}
