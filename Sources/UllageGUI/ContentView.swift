import SwiftUI
import Combine
import UllageCore

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    private let refreshTimer = Timer.publish(every: 15, on: .main, in: .common).autoconnect()

    var body: some View {
        NavigationSplitView {
            SidebarView()
        } detail: {
            if let game = model.selectedGame {
                GameDetailView(game: game)
            } else {
                EmptyStateView()
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    model.refresh()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .disabled(model.isRefreshing)

                Button {
                    model.openSteam()
                } label: {
                    Label("Open Steam", systemImage: "gamecontroller")
                }
            }
        }
        .sheet(isPresented: $model.showingSetup) {
            SetupSheet()
                .environmentObject(model)
        }
        .sheet(isPresented: $model.showingSettings) {
            SettingsView()
                .environmentObject(model)
        }
        .onReceive(refreshTimer) { _ in
            model.refresh()
        }
    }
}

private struct SidebarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        List(selection: Binding(
            get: { model.selectedGameID },
            set: { model.selectedGameID = $0 }
        )) {
            Section {
                SteamStatusCard(status: model.steamStatus) {
                    model.refresh()
                }
            }

            Section("Library") {
                Label("All games (\(model.games.count))", systemImage: "square.grid.2x2")
                    .foregroundStyle(.secondary)

                if !model.needsSetup.isEmpty {
                    Button {
                        model.showSetup()
                    } label: {
                        Label("Needs setup (\(model.needsSetup.count))", systemImage: "exclamationmark.circle")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.orange)
                }

                ForEach(model.games) { game in
                    GameRow(game: game)
                        .tag(game.appID)
                }
            }

            Section {
                Button {
                    model.showingSettings = true
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
                .buttonStyle(.plain)
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Ullage")
    }
}

private struct GameRow: View {
    let game: InstalledGame

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: iconName)
                .foregroundStyle(iconColor)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(game.name)
                    .lineLimit(1)
                Text("\(game.appID) · \(game.mappingLabel)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var iconName: String {
        switch game.mapping {
        case .ready: return "checkmark.circle.fill"
        case .needsSetup: return "circle.dashed"
        case .stale, .broken, .foreign, .unavailable: return "exclamationmark.triangle.fill"
        case .native: return "macwindow"
        }
    }

    private var iconColor: Color {
        switch game.mapping {
        case .ready: return .green
        case .needsSetup: return .orange
        case .native: return .secondary
        default: return .red
        }
    }
}

private struct SteamStatusCard: View {
    let status: SteamStatus
    let refresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Circle()
                    .fill(status.process == .running ? .green : .gray)
                    .frame(width: 9, height: 9)
                Text(status.process == .running ? "Steam running" : "Steam stopped")
                    .font(.headline)
                Spacer()
            }

            Label(depotLabel, systemImage: depotIcon)
                .font(.subheadline)
                .foregroundStyle(depotColor)

            Text(status.detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if status.process == .running && status.activeDepotMode != .windows {
                Button("Recheck after restarting Steam", action: refresh)
                    .buttonStyle(.link)
                    .font(.caption)
            }
        }
        .padding(12)
        .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))
    }

    private var depotLabel: String {
        switch status.activeDepotMode {
        case .windows: return "Windows depot mode verified"
        case .native: return "Native depot mode"
        case .unknown:
            return status.windowsDepotConfigured ? "Windows mode configured" : "Windows mode not configured"
        }
    }

    private var depotIcon: String {
        status.activeDepotMode == .windows ? "checkmark.shield.fill" : "questionmark.diamond"
    }

    private var depotColor: Color {
        status.activeDepotMode == .windows ? .green : .orange
    }
}

private struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "gamecontroller.fill")
                .font(.system(size: 42))
                .foregroundStyle(.secondary)
            Text("Select a game")
                .font(.title2)
            Text("Ullage keeps Steam in control. Choose a game to inspect its setup and runtime profile.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private extension InstalledGame {
    var mappingLabel: String {
        switch mapping {
        case .ready: return "Ready"
        case .needsSetup: return "Needs setup"
        case .stale: return "Needs repair"
        case .foreign: return "Changed outside Ullage"
        case .broken: return "Broken mapping"
        case .unavailable: return "Unavailable"
        case .native: return "Native Mac"
        }
    }
}
