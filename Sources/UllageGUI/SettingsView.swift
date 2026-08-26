import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("Steam") {
                LabeledContent("Steam root") {
                    Text(model.steamRoot.path)
                        .textSelection(.enabled)
                        .foregroundStyle(.secondary)
                }
                LabeledContent("Depot mode") {
                    Text(model.steamStatus.windowsDepotConfigured ? "Windows configured" : "Not configured")
                        .foregroundStyle(model.steamStatus.windowsDepotConfigured ? .green : .orange)
                }
                Text("Windows depot selection is global to the Steam session. Ullage does not offer a per-game depot switch.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Ullage") {
                LabeledContent("State root") {
                    Text(model.stateRoot.path)
                        .textSelection(.enabled)
                        .foregroundStyle(.secondary)
                }
                LabeledContent("Runner profile", value: "Ullage Default")
                LabeledContent("Steam transport", value: "Preserved by default")
                LabeledContent("Cloud", value: "Native Steam Cloud mapping")
            }

            Section {
                Text("Runner profiles and raw launch overrides belong here as advanced configuration. Ordinary users should only need to prepare a game and press Play in Steam.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding()
        .frame(width: 540, height: 360)
        .navigationTitle("Settings")
    }
}
