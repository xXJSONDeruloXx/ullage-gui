import Combine
import SwiftUI
import UllageCore

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @State private var filter: LibraryFilter = .installed
    @State private var searchText = ""
    @State private var selectedGame: UllageGame?
    @State private var showingSteamPanel = false
    private let refreshTimer = Timer.publish(every: 15, on: .main, in: .common).autoconnect()

    private var visibleGames: [UllageGame] {
        let source: [UllageGame]
        switch filter {
        case .installed:
            source = model.games
        case .all:
            source = model.games + model.notInstalledGames
        case .ready:
            source = model.games.filter { $0.state == .ready }
        case .needsSetup:
            source = model.needsSetup
        case .notInstalled:
            source = model.notInstalledGames
        }
        guard !searchText.isEmpty else { return source }
        return source.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
                || String($0.appID).contains(searchText)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            libraryToolbar
            libraryList
            footer
        }
        .frame(minWidth: 560, idealWidth: 600, maxWidth: 700, minHeight: 400, idealHeight: 460, maxHeight: 600)
        .sheet(item: $selectedGame) { game in
            GameDetailView(game: game)
                .environmentObject(model)
        }
        .sheet(isPresented: $showingSteamPanel) {
            SteamPanelView()
                .environmentObject(model)
        }
        .sheet(isPresented: $model.showingSettings) {
            SettingsView()
                .environmentObject(model)
        }
        .onReceive(refreshTimer) { _ in
            model.refresh()
        }
        .task {
            model.refresh()
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Ullage")
                    .font(.title2.bold())
                Text("Windows Steam games on macOS")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                showingSteamPanel.toggle()
            } label: {
                SteamStatusPill(status: model.steamStatus)
            }
            .buttonStyle(.plain)

            Button {
                model.showingSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
            .help("Runtime and diagnostic details")

            Button {
                model.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.borderless)
            .disabled(model.isRefreshing || model.isPerformingAction)
            .help("Refresh Steam library")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private var libraryToolbar: some View {
        HStack(spacing: 8) {
            Picker("Show", selection: $filter) {
                ForEach(LibraryFilter.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)

            TextField("Search games", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 240)

            Spacer()

            if model.isRefreshing {
                ProgressView()
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var libraryList: some View {
        if visibleGames.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: searchText.isEmpty ? "gamecontroller" : "magnifyingglass")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                Text(searchText.isEmpty ? "No games in this view" : "No matching games")
                    .font(.headline)
                if model.games.isEmpty && model.notInstalledGames.isEmpty && model.lastError == nil {
                    Text("Refresh after Steam has signed in.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 220)
        } else {
            List(visibleGames) { game in
                Button {
                    model.select(game)
                    selectedGame = game
                } label: {
                    GameRow(game: game)
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets(top: 5, leading: 14, bottom: 5, trailing: 14))
            }
            .listStyle(.plain)
        }
    }

    private var footer: some View {
        VStack(spacing: 4) {
            if let error = model.lastError {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(error.localizedDescription)
                        .lineLimit(1)
                    Spacer()
                }
                .font(.caption)
                .foregroundStyle(.orange)
            } else if let action = model.lastAction {
                HStack {
                    Text(action)
                    Spacer()
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            HStack {
                Text("\(model.games.count) installed")
                Text("·")
                Text("\(model.notInstalledGames.count) not installed")
                Spacer()
                if let status = model.systemStatus {
                    Text(status.status.replacingOccurrences(of: "_", with: " ").capitalized)
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
    }
}

private enum LibraryFilter: String, CaseIterable, Identifiable {
    case installed
    case all
    case ready
    case needsSetup
    case notInstalled

    var id: String { rawValue }

    var title: String {
        switch self {
        case .installed: return "Installed"
        case .all: return "All games"
        case .ready: return "Ready"
        case .needsSetup: return "Needs setup"
        case .notInstalled: return "Not installed"
        }
    }
}

private struct GameRow: View {
    let game: UllageGame

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: iconName)
                .foregroundStyle(iconColor)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 2) {
                Text(game.name)
                    .lineLimit(1)
                Text("\(game.appID) · \(game.state.label)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if game.installed, let runtime = game.runtime?.name {
                Text(runtime)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Image(systemName: "chevron.right")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }

    private var iconName: String {
        switch game.state {
        case .notInstalled: return "arrow.down.circle"
        case .ready: return "checkmark.circle.fill"
        case .available: return "circle.dashed"
        case .native: return "macwindow"
        case .stale, .broken: return "exclamationmark.triangle.fill"
        case .unsupported: return "questionmark.circle"
        }
    }

    private var iconColor: Color {
        switch game.state {
        case .ready: return .green
        case .available, .notInstalled: return .orange
        case .native, .unsupported: return .secondary
        case .stale, .broken: return .red
        }
    }
}

private struct SteamStatusPill: View {
    let status: UllageSteamStatus?

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(status?.process == .running ? .green : .gray)
                .frame(width: 7, height: 7)
            Text(status?.process == .running ? "Steam running" : "Steam stopped")
            if let status {
                Text(status.windowsDepotConfigured ? "· Windows" : "· Native")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(.quaternary.opacity(0.55), in: Capsule())
    }
}

struct SteamPanelView: View {
    @EnvironmentObject private var model: AppModel
    @State private var pendingWindowsMode: Bool?

    private var status: UllageSteamStatus? { model.steamStatus }
    private var configuredWindowsMode: Bool {
        pendingWindowsMode ?? status?.windowsDepotConfigured ?? false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Steam", systemImage: "gamecontroller")
                    .font(.headline)
                Spacer()
                Text(status?.process == .running ? "Running" : "Stopped")
                    .foregroundStyle(status?.process == .running ? .orange : .green)
            }

            if let status {
                Text(status.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                Divider()

                Toggle("Windows depot mode", isOn: Binding(
                    get: { configuredWindowsMode },
                    set: { value in
                        pendingWindowsMode = value
                        model.setSteamDepotMode(value ? .windows : .native)
                    }
                ))
                .disabled(status.process == .running || model.isPerformingAction)

                Text(depotExplanation(for: status))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if status.process == .running {
                    Label("Quit Steam before changing this setting.", systemImage: "pause.circle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                if let config = status.configFile {
                    Text(config)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.tertiary)
                        .lineLimit(2)
                        .textSelection(.enabled)
                }
            } else {
                Text("Waiting for the Ullage command interface.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Button("Open Steam") { model.openSteam() }
                Spacer()
                Button("Refresh") { model.refresh() }
                    .disabled(model.isRefreshing || model.isPerformingAction)
            }
            .buttonStyle(.bordered)
        }
        .padding(16)
        .frame(width: 330)
    }

    private func depotExplanation(for status: UllageSteamStatus) -> String {
        if status.isWindowsModeVerified {
            return "Windows depots are active for the running Steam session."
        }
        if status.windowsDepotConfigured {
            return "Windows depot mode is saved and will be picked up the next time Steam starts."
        }
        return "Native depots are selected. Enable this before downloading a Windows game."
    }
}
