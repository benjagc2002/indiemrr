import Foundation

/// Headless setup: `IndieMRR -importKeys <file.json>` reads
/// `[{"label": "My App", "secretKey": "sk_..."}]`, stores the keys in the
/// Keychain (owned by this app, so no access prompt later), deletes the file
/// and exits. Useful for scripted installs.
enum KeysImporter {
    private struct Input: Decodable {
        let label: String?
        let secretKey: String
    }

    static func runIfRequested(arguments: [String] = CommandLine.arguments) {
        guard let index = arguments.firstIndex(of: "-importKeys"),
              index + 1 < arguments.count else { return }
        let url = URL(fileURLWithPath: arguments[index + 1])
        do {
            let data = try Data(contentsOf: url)
            let inputs = try JSONDecoder().decode([Input].self, from: data)
            let entries = inputs
                .map { RevenueCatKeyEntry(label: $0.label ?? "", secretKey: $0.secretKey) }
                .filter { !$0.secretKey.isEmpty }
            try KeychainStore().save(entries)
            try? FileManager.default.removeItem(at: url)
            print("Saved \(entries.count) RevenueCat key(s).")
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("Import failed: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }
}
