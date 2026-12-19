import AppKit
import SwiftUI

struct SettingsView: View {
    @Bindable var store: MetricsStore

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    @State private var keyLabel: String = ""
    @State private var secretKey: String = ""
    @State private var isTestingKey: Bool = false
    @State private var statusBanner: StatusFeedback?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if store.isDemoMode {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(.secondary)
                    Text("Demo Mode is active. Network calls and Keychain access are disabled.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Color.primary.opacity(0.05))

                Divider()
            }

            Form {
                Section {
                    if store.keys.isEmpty {
                        Text("No RevenueCat API keys saved yet.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.keys) { entry in
                            HStack(spacing: 8) {
                                Image(systemName: "key.fill")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(entry.displayLabel)
                                        .font(.system(size: 12.5, weight: .medium))
                                    Text(entry.maskedKey)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Button {
                                    removeKey(entry)
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .disabled(store.isDemoMode)
                                .help("Remove API key from Keychain")
                            }
                        }
                    }

                    TextField("Label (optional)", text: $keyLabel, prompt: Text("Personal or Studio"))
                        .textFieldStyle(.roundedBorder)
                        .disabled(store.isDemoMode)

                    SecureField("Secret API Key (v2)", text: $secretKey, prompt: Text("sk_..."))
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))
                        .disabled(store.isDemoMode)

                    if let statusBanner {
                        HStack(alignment: .top, spacing: 6) {
                            Image(systemName: statusBanner.isError ? "xmark.circle.fill" : "checkmark.circle.fill")
                                .foregroundStyle(statusBanner.isError ? .red : .green)
                                .padding(.top, 1)
                            Text(statusBanner.message)
                                .font(.system(size: 12))
                                .foregroundStyle(statusBanner.isError ? .red : .secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.top, 2)
                    }

                    HStack(spacing: 8) {
                        Button {
                            Task { await runKeyTest() }
                        } label: {
                            if isTestingKey {
                                HStack(spacing: 6) {
                                    ProgressView()
                                        .controlSize(.small)
                                    Text("Testing…")
                                }
                            } else {
                                Text("Test Key")
                            }
                        }
                        .disabled(store.isDemoMode || isTestingKey || !isDraftValid)

                        Spacer()

                        Button("Add Key") {
                            saveDraftKey()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(store.isDemoMode || !isDraftValid)
                    }
                    .padding(.top, 4)
                } header: {
                    Text("RevenueCat API Keys (v2)")
                } footer: {
                    Text("Stored exclusively in the host app's macOS Keychain — never written to the App Group or widget container. Create a read-only API v2 key with `charts_metrics:overview:read` permission.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Section {
                    Picker("Panel & Widget Appearance", selection: $store.appearanceMode) {
                        ForEach(AppearanceMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(appearanceFooterText)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Appearance")
                }

                Section {
                    Toggle("Show edge tab", isOn: $store.showEdgeTab)

                    HStack {
                        Text("MRR goal")
                        Spacer()
                        Text(store.snapshot.currencySymbol)
                            .foregroundStyle(.secondary)
                        TextField("Goal", value: goalBinding, format: .number.precision(.fractionLength(0)))
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 96)
                    }

                    Picker("Edge", selection: $store.edgeSide) {
                        ForEach(EdgeSide.allCases) { side in
                            Text(side.title).tag(side)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(!store.showEdgeTab)
                } header: {
                    Text("Edge Tab")
                } footer: {
                    Text("A black tab pinned to the screen edge with MRR, per-day revenue and trial rings. Hover for the full breakdown; click to open the menu bar panel. The MRR ring fills toward your goal.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Section {
                    Text("IndieMRR refreshes every 30 minutes and when your Mac wakes from sleep, then updates the desktop widgets (MRR, Today, and Apps). Add them via Desktop → Edit Widgets.")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                } header: {
                    Text("Refresh & Widgets")
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 480, height: store.isDemoMode ? 690 : 650)
    }

    private var goalBinding: Binding<Double> {
        Binding(
            get: { store.goalAmount },
            set: { store.goalAmount = GoalProgress.sanitizedGoal($0) }
        )
    }

    private var isDraftValid: Bool {
        RevenueCatKeyEntry(label: keyLabel, secretKey: secretKey).isValidFormat
    }

    private var appearanceFooterText: String {
        if store.appearanceMode == .glass && reduceTransparency {
            return "Reduce Transparency is enabled in System Settings — falling back to Dark."
        }
        return store.appearanceMode.description
    }

    private func runKeyTest() async {
        isTestingKey = true
        statusBanner = nil
        defer { isTestingKey = false }

        do {
            let projects = try await store.testKey(secretKey)
            let noun = projects.count == 1 ? "project" : "projects"
            let names = projects.prefix(3).map(\.name).joined(separator: ", ")
            let detail = names.isEmpty ? "" : " (\(names))"
            statusBanner = StatusFeedback(
                message: "Connected — \(projects.count) \(noun) accessible\(detail).",
                isError: false
            )
        } catch {
            statusBanner = StatusFeedback(
                message: error.localizedDescription,
                isError: true
            )
        }
    }

    private func saveDraftKey() {
        do {
            try store.addKey(label: keyLabel, secretKey: secretKey)
            keyLabel = ""
            secretKey = ""
            statusBanner = StatusFeedback(
                message: "Saved to Keychain and refreshing RevenueCat overview.",
                isError: false
            )
        } catch {
            statusBanner = StatusFeedback(
                message: error.localizedDescription,
                isError: true
            )
        }
    }

    private func removeKey(_ entry: RevenueCatKeyEntry) {
        do {
            try store.removeKey(id: entry.id)
            statusBanner = StatusFeedback(
                message: "Removed \(entry.displayLabel) from Keychain.",
                isError: false
            )
        } catch {
            statusBanner = StatusFeedback(
                message: error.localizedDescription,
                isError: true
            )
        }
    }
}

private struct StatusFeedback {
    let message: String
    let isError: Bool
}
