import SwiftUI
import UllageCore

struct LaunchParametersView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var parameters: UllageLaunchParameters

    let gameName: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Launch options")
                        .font(.title3.bold())
                    Text(gameName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }

            Text("These advanced values are written to this AppID's Ullage compatibility profile when you apply the runner. Blank values use Ullage or the selected runtime defaults.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Form {
                Section("Launch selection") {
                    TextField("Game directory", text: textBinding(\.gameDir))
                    TextField("Launch entry (automatic if blank)", text: textBinding(\.launchEntry))
                    Picker("PE architecture", selection: choiceBinding(\.arch, defaultValue: "auto")) {
                        Text("Automatic").tag("auto")
                        Text("Windows 32-bit").tag("win32")
                        Text("Windows 64-bit").tag("win64")
                    }
                }

                Section("Wine environment") {
                    TextField("WINEDEBUG", text: textBinding(\.wineDebug))
                    TextField("WINEMSYNC", text: textBinding(\.winemsync))
                    TextField("WINEDLLPATH", text: textBinding(\.wineDLLPath))
                    TextField("WINEDLLOVERRIDES", text: textBinding(\.wineDLLOVerrides))
                    TextField("WINEPREFIX_BASE", text: textBinding(\.winePrefixBase))
                    Picker("WINEARCH", selection: choiceBinding(\.wineArch, defaultValue: "")) {
                        Text("Runtime default").tag("")
                        Text("win32").tag("win32")
                        Text("win64").tag("win64")
                    }
                }

                Section("Steam and compatibility") {
                    Toggle("Preserve Steam transport and overlay", isOn: $parameters.preserveSteamTransport)
                    Toggle("Use legacy 32-bit Steam DLLs", isOn: $parameters.legacySteam)
                    TextField("Steam client root", text: textBinding(\.steamClientRoot))
                    TextField("Steam client forwarder (path or stock)", text: textBinding(\.steamclient64Forwarder))
                    TextField("SandboxFS manifest", text: textBinding(\.sandboxfsManifest))
                    TextField("SandboxFS library", text: textBinding(\.sandboxfsLib))
                    TextField("Log file", text: textBinding(\.log))
                }

                Section("Native Cloud") {
                    Toggle("Use native Steam Cloud", isOn: $parameters.cloudNative)
                    TextField("Wine user (auto or name)", text: textBinding(\.cloudWineUser))
                    TextField("Steam3 account ID", text: textBinding(\.cloudSteam3AccountID))
                    TextField("Steam account name", text: textBinding(\.cloudSteamAccountName))
                    TextField("Platform", text: textBinding(\.cloudNativePlatform))
                    TextField("Native Cloud base", text: textBinding(\.cloudNativeBase))
                    TextField("Native Cloud addpath root", text: textBinding(\.cloudNativeAddpathRoot))
                }
            }
            .formStyle(.grouped)

            HStack {
                Button("Reset advanced values") {
                    parameters = .defaults
                }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                Spacer()
                Text("Applied on Prepare / Apply runner")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(16)
        .frame(width: 620, height: 650)
    }

    private func textBinding(_ keyPath: WritableKeyPath<UllageLaunchParameters, String?>) -> Binding<String> {
        Binding(
            get: { parameters[keyPath: keyPath] ?? "" },
            set: { parameters[keyPath: keyPath] = $0.isEmpty ? nil : $0 }
        )
    }

    private func choiceBinding(
        _ keyPath: WritableKeyPath<UllageLaunchParameters, String?>,
        defaultValue: String
    ) -> Binding<String> {
        Binding(
            get: { parameters[keyPath: keyPath] ?? defaultValue },
            set: { parameters[keyPath: keyPath] = $0.isEmpty ? nil : $0 }
        )
    }
}
