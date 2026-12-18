import Foundation

enum AppGroup {
    static let identifier = "group.io.github.benjagc2002.indiemrr"
    static let snapshotFileName = "snapshot.json"
}

enum AppearanceMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case automatic
    case light
    case dark
    case glass

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .light: "Light"
        case .dark: "Dark"
        case .glass: "Glass"
        }
    }

    var description: String {
        switch self {
        case .automatic: "Follows macOS light and dark appearance"
        case .light: "Opaque light panel & widgets (#F6F6F7)"
        case .dark: "Opaque graphite panel & widgets (#1F1F22)"
        case .glass: "Translucent material with adaptive contrast"
        }
    }
}
