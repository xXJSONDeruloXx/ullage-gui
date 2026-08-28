import SwiftUI
import UllageCore

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Ullage details", systemImage: "gearshape")
                .font(.headline)

            if let status = model.systemStatus {
                HStack {
                    Text("Core")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(status.status.replacingOccurrences(of: "_", with: " ").capitalized)
                        .foregroundStyle(status.status == "ready" ? .green : .orange)
                }
                .font(.caption)
                HStack {
                    Text("Mutations")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(status.runtime.ready ? "Ullage can manage Steam safely" : "Blocked until prerequisites are ready")
                        .foregroundStyle(status.runtime.ready ? .green : .orange)
                        .multilineTextAlignment(.trailing)
                }
                .font(.caption)
            }

            Divider()

            Text("Runner profiles")
                .font(.subheadline.bold())
            if model.runtimes.isEmpty {
                Text("No GameHub Wine/GPTK profiles were discovered.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else {
                ForEach(model.runtimes) { runtime in
                    RuntimeRow(runtime: runtime)
                }
            }

            Divider()

            PathValueRow(label: "CLI", value: model.cliExecutable.path)
            PathValueRow(label: "State", value: model.systemStatus?.stateRoot ?? model.stateRoot.path)
            PathValueRow(label: "Steam", value: model.systemStatus?.steamRoot ?? model.steamRoot.path)
            HStack {
                Text("CLI")
                    .foregroundStyle(.secondary)
                Spacer()
                Text(model.isCLIAvailable ? "Available" : "Not found")
                    .foregroundStyle(model.isCLIAvailable ? .green : .orange)
            }
            .font(.caption)
        }
        .padding(16)
        .frame(width: 370)
    }
}

private struct RuntimeRow: View {
    let runtime: UllageRuntimeProfile

    private var missingCheck: UllageCheck? {
        runtime.checks.first { $0.required && $0.status != "ready" }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: runtime.isReady ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(runtime.isReady ? .green : .orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(runtime.name)
                    .lineLimit(1)
                Text(runtime.id)
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                if let missingCheck {
                    Text(missingCheck.remediation.isEmpty ? missingCheck.label : missingCheck.remediation)
                        .font(.caption2)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                }
            }
            Spacer()
            Text(runtime.status.capitalized)
                .font(.caption)
                .foregroundStyle(runtime.isReady ? .green : .orange)
        }
    }
}

private struct PathValueRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .textSelection(.enabled)
                .lineLimit(2)
                .multilineTextAlignment(.trailing)
        }
        .font(.caption2)
    }
}
