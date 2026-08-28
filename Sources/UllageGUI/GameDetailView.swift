import SwiftUI
import UllageCore

struct GameDetailView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedRuntimeID = ""
    @State private var showingRemoveConfirmation = false
    @State private var showingLaunchParameters = false
    @State private var launchParameters = UllageLaunchParameters.defaults

    let game: UllageGame

    private var detailGame: UllageGame {
        guard let inspected = model.inspectedGame, inspected.appID == game.appID else {
            return game
        }
        return inspected
    }

    private var selectedRuntime: UllageRuntimeProfile? {
        model.runtimes.first { $0.id == selectedRuntimeID }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            Divider()

            if detailGame.installed {
                statusRow
                runnerRow
                actionRow
                details
            } else {
                notInstalledView
            }

            if let error = model.lastError {
                Label(error.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(18)
        .frame(width: 520, height: 410, alignment: .topLeading)
        .task(id: game.appID) {
            selectedRuntimeID = game.runtime?.runtimeID ?? model.runtimes.first?.id ?? ""
            launchParameters = game.launchParameters
            if game.installed {
                model.inspect(game.appID)
            }
        }
        .confirmationDialog(
            "Remove Ullage mapping?",
            isPresented: $showingRemoveConfirmation,
            titleVisibility: .visible
        ) {
            Button("Remove mapping", role: .destructive) {
                model.remove(appID: detailGame.appID)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Steam must be fully stopped. The installed game files will be left alone.")
        }
        .sheet(isPresented: $showingLaunchParameters) {
            LaunchParametersView(
                parameters: $launchParameters,
                gameName: detailGame.name
            )
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(detailGame.name)
                    .font(.title3.bold())
                    .lineLimit(1)
                Text("Steam AppID \(detailGame.appID)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Close") { dismiss() }
                .buttonStyle(.borderless)
        }
    }

    private var statusRow: some View {
        HStack(spacing: 8) {
            Image(systemName: statusIcon)
                .foregroundStyle(statusColor)
            Text(detailGame.mappingLabel)
                .font(.headline)
            Spacer()
            if model.isLoadingPlan {
                ProgressView()
                    .controlSize(.small)
            } else if let plan = model.activePlan {
                Text(plan.ready ? "Plan ready" : "Plan needs attention")
                    .font(.caption)
                    .foregroundStyle(plan.ready ? .green : .orange)
            } else {
                Text(detailGame.hasUsableLaunch ? "Windows launch found" : "No usable launch")
                    .font(.caption)
                    .foregroundStyle(detailGame.hasUsableLaunch ? Color.secondary : Color.orange)
            }
        }
    }

    private var runnerRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Label("Runner", systemImage: "shippingbox")
                    .foregroundStyle(.secondary)
                if model.runtimes.isEmpty {
                    Text("No runtime discovered")
                        .foregroundStyle(.orange)
                } else {
                    Picker("Runner", selection: $selectedRuntimeID) {
                        Text("Auto select")
                            .tag("")
                        ForEach(model.runtimes) { runtime in
                            Text(runtime.name)
                                .tag(runtime.id)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity, alignment: .trailing)
                }
            }

            if let selectedRuntime, !selectedRuntime.isReady {
                Label("Selected runner is incomplete; open runtime details for the missing prerequisite.", systemImage: "exclamationmark.triangle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else if let runtimeID = detailGame.runtime?.runtimeID, selectedRuntimeID == runtimeID {
                Text("Current runner for this mapping")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Choose a runner for this game, then apply it below.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var actionRow: some View {
        HStack(spacing: 8) {
            if detailGame.state == .stale || detailGame.state == .broken {
                Button {
                    model.repair(appID: detailGame.appID)
                } label: {
                    Label("Repair and reconnect", systemImage: "arrow.triangle.2.circlepath")
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.isPerformingAction)
            } else if detailGame.hasUsableLaunch {
                Button {
                    model.install(
                        appID: detailGame.appID,
                        runtimeID: selectedRuntimeID.isEmpty ? nil : selectedRuntimeID,
                        launchParameters: launchParameters
                    )
                } label: {
                    if model.isPerformingAction {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Label(
                            detailGame.state == .ready ? "Apply runner" : "Prepare",
                            systemImage: detailGame.state == .ready ? "checkmark.circle" : "wrench.and.screwdriver"
                        )
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.isPerformingAction || selectedRuntimeID.isEmpty && model.runtimes.isEmpty)
            }

            if detailGame.hasUsableLaunch {
                Button {
                    showingLaunchParameters = true
                } label: {
                    Label("Launch options", systemImage: "slider.horizontal.3")
                }
                .buttonStyle(.bordered)
                .disabled(model.isPerformingAction)
            }

            Button {
                model.openSteam()
            } label: {
                Label("Open in Steam", systemImage: "arrow.up.right.square")
            }
            .buttonStyle(.bordered)

            Spacer()

            if detailGame.state == .ready {
                Button("Remove", role: .destructive) {
                    showingRemoveConfirmation = true
                }
                .buttonStyle(.borderless)
                .disabled(model.isPerformingAction)
            }
        }
    }

    private var notInstalledView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Not installed", systemImage: "arrow.down.circle")
                .font(.headline)
                .foregroundStyle(.orange)
            Text("This cached Steam game is not installed. Download it in Steam first; Ullage can prepare the Windows launch afterward.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !detailGame.launchOptions.isEmpty {
                Text("Windows launch: \(detailGame.launchOptions.map(\.executable).joined(separator: ", "))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Button("Open Steam") { model.openSteam() }
                .buttonStyle(.borderedProminent)
        }
    }

    private var details: some View {
        DisclosureGroup("Details") {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    KeyValueRow(key: "Mapping", value: detailGame.mappingStatus)
                    KeyValueRow(key: "Prefix", value: detailGame.runtime?.prefix ?? "Resolved by Ullage")
                    KeyValueRow(key: "Transport", value: detailGame.runtime?.transport ?? "Default")
                    if let installDirectory = detailGame.installDirectory {
                        KeyValueRow(key: "Install", value: installDirectory)
                    }
                    ForEach(detailGame.launchOptions) { option in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(option.title)
                                .font(.caption.bold())
                            Text(option.executable)
                                .font(.caption.monospaced())
                            if !option.available && !option.reason.isEmpty {
                                Text(option.reason)
                                    .font(.caption2)
                                    .foregroundStyle(.orange)
                            }
                        }
                    }
                    if let diagnostics = detailGame.diagnostics {
                        Divider()
                        KeyValueRow(key: "Bridge", value: diagnostics.steamworksBridge ?? "Unknown")
                        KeyValueRow(key: "Last stop", value: stopSummary(diagnostics.lastStop))
                        if !diagnostics.residualProcesses.isEmpty {
                            Text("Residual processes: \(diagnostics.residualProcesses.count)")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 150)
        }
        .font(.subheadline)
    }

    private var statusIcon: String {
        switch detailGame.state {
        case .ready: return "checkmark.circle.fill"
        case .available: return "circle.dashed"
        case .stale, .broken: return "exclamationmark.triangle.fill"
        case .unsupported: return "questionmark.circle"
        case .native: return "macwindow"
        case .notInstalled: return "arrow.down.circle"
        }
    }

    private var statusColor: Color {
        switch detailGame.state {
        case .ready: return .green
        case .available: return .orange
        case .stale, .broken: return .red
        case .unsupported, .native, .notInstalled: return .secondary
        }
    }

    private func stopSummary(_ stop: UllageStopSummary?) -> String {
        guard let stop else { return "No session receipt" }
        var values: [String] = []
        if let exit = stop.wineExit { values.append("exit \(exit)") }
        if let games = stop.reapedGameProcesses {
            values.append("reaped \(games) game process\(games == 1 ? "" : "es")")
        }
        if let helpers = stop.reapedHelpers {
            values.append("\(helpers) helper\(helpers == 1 ? "" : "s")")
        }
        if stop.prefixClean == true { values.append("prefix clean") }
        return values.isEmpty ? "Recorded" : values.joined(separator: ", ")
    }
}

private struct KeyValueRow: View {
    let key: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(key)
                .foregroundStyle(.secondary)
            Text(value)
                .textSelection(.enabled)
                .lineLimit(2)
            Spacer()
        }
        .font(.caption)
    }
}
