import AppKit
import Combine
import Foundation
import UllageCore

@MainActor
final class AppModel: ObservableObject {
    @Published var systemStatus: UllageSystemStatusResponse?
    @Published var libraryResponse: UllageLibraryResponse?
    @Published var games: [UllageGame]
    @Published var notInstalledGames: [UllageGame]
    @Published var selectedGameID: Int?
    @Published var inspectedGame: UllageGame?
    @Published var activePlan: UllagePlan?
    @Published var showingSettings = false
    @Published var isRefreshing = false
    @Published var isLoadingPlan = false
    @Published var isPerformingAction = false
    @Published var lastAction: String?
    @Published var lastError: UllageCommandError?

    let steamRoot: URL
    let stateRoot: URL
    let cliExecutable: URL

    private let client: any UllageCommanding

    init(
        steamRoot: URL = ProcessUllageCommandClient.defaultSteamRoot,
        stateRoot: URL = ProcessUllageCommandClient.defaultStateRoot,
        cliExecutable: URL? = nil,
        client: (any UllageCommanding)? = nil
    ) {
        self.steamRoot = steamRoot
        self.stateRoot = stateRoot
        self.cliExecutable = cliExecutable ?? ProcessUllageCommandClient.defaultExecutable()
        self.client = client ?? ProcessUllageCommandClient(
            cliExecutable: self.cliExecutable,
            steamRoot: steamRoot,
            stateRoot: stateRoot
        )
        self.systemStatus = nil
        self.libraryResponse = nil
        self.games = []
        self.notInstalledGames = []
    }

    var steamStatus: UllageSteamStatus? { systemStatus?.steam }

    var needsSetup: [UllageGame] {
        games.filter(\.needsSetup)
    }

    var runtimes: [UllageRuntimeProfile] {
        if let profiles = systemStatus?.runtime.profiles, !profiles.isEmpty {
            return profiles
        }
        return libraryResponse?.runtimes ?? []
    }

    var selectedGame: UllageGame? {
        guard let selectedGameID else { return nil }
        return games.first { $0.appID == selectedGameID }
    }

    var isCLIAvailable: Bool {
        FileManager.default.isExecutableFile(atPath: cliExecutable.path)
    }

    var canMutate: Bool {
        systemStatus?.canMutate ?? false
    }

    func refresh() {
        guard !isRefreshing else { return }
        isRefreshing = true
        lastError = nil
        let commandClient = client

        Task { [weak self, commandClient] in
            do {
                // Keep startup refresh serial. AppKit-launched Process instances
                // can inherit GUI/runtime state; a serialized pair is reliable
                // while remaining off the main actor.
                let newStatus = try await commandClient.doctor()
                let newLibrary = try await commandClient.library()
                guard let self else { return }
                self.systemStatus = newStatus
                self.libraryResponse = newLibrary
                self.games = newLibrary.games
                self.notInstalledGames = newLibrary.notInstalled
                self.keepSelectionValid()
                self.isRefreshing = false
            } catch {
                guard let self else { return }
                self.lastError = UllageCommandError.wrapping(error)
                self.isRefreshing = false
            }
        }
    }

    func select(_ game: UllageGame) {
        selectedGameID = game.appID
        inspectedGame = nil
        activePlan = nil
    }

    func inspect(_ appID: Int) {
        let commandClient = client
        Task { [weak self, commandClient] in
            do {
                let response = try await commandClient.inspect(appID: appID)
                guard let self else { return }
                self.inspectedGame = response.game
            } catch {
                guard let self else { return }
                self.lastError = UllageCommandError.wrapping(error)
            }
        }
    }

    func previewPlan(appID: Int, runtimeID: String?) {
        activePlan = nil
        isLoadingPlan = true
        lastError = nil
        let commandClient = client
        Task { [weak self, commandClient] in
            do {
                let response = try await commandClient.plan(
                    appID: appID,
                    runtimeID: runtimeID,
                    cloudNative: true
                )
                guard let self else { return }
                self.activePlan = response.plan
                self.isLoadingPlan = false
            } catch {
                guard let self else { return }
                self.lastError = UllageCommandError.wrapping(error)
                self.isLoadingPlan = false
            }
        }
    }

    func install(
        appID: Int,
        runtimeID: String?,
        launchParameters: UllageLaunchParameters = .defaults
    ) {
        install(appIDs: [appID], runtimeID: runtimeID, launchParameters: launchParameters)
    }

    func install(
        appIDs: [Int],
        runtimeID: String?,
        launchParameters: UllageLaunchParameters = .defaults
    ) {
        guard !appIDs.isEmpty, !isPerformingAction else { return }
        isPerformingAction = true
        lastError = nil
        lastAction = "Preparing \(appIDs.count) game\(appIDs.count == 1 ? "" : "s")…"
        let commandClient = client

        Task { [weak self, commandClient] in
            do {
                var steamReady = false
                for appID in appIDs {
                    let response = try await commandClient.install(
                        UllageInstallRequest(
                            appID: appID,
                            runtimeID: runtimeID,
                            cloudNative: true,
                            preserveSteamTransport: launchParameters.preserveSteamTransport,
                            launchParameters: launchParameters,
                            restartSteam: true
                        )
                    )
                    steamReady = steamReady || response.steamSession?.isReady == true
                }
                guard let self else { return }
                self.isPerformingAction = false
                self.lastAction = steamReady
                    ? "Prepared \(appIDs.count) game\(appIDs.count == 1 ? "" : "s"); Steam is ready."
                    : "Prepared \(appIDs.count) game\(appIDs.count == 1 ? "" : "s")."
                self.refresh()
            } catch {
                guard let self else { return }
                self.isPerformingAction = false
                self.lastError = UllageCommandError.wrapping(error)
                self.lastAction = nil
            }
        }
    }

    func repair(appID: Int) {
        guard !isPerformingAction else { return }
        isPerformingAction = true
        lastError = nil
        lastAction = "Repairing mapping…"
        let commandClient = client

        Task { [weak self, commandClient] in
            do {
                let response = try await commandClient.repair(appID: appID, restartSteam: true)
                guard let self else { return }
                self.isPerformingAction = false
                self.lastAction = response.steamSession?.isReady == true
                    ? "Mapping repaired; Steam is ready."
                    : "Mapping repaired."
                self.refresh()
            } catch {
                guard let self else { return }
                self.isPerformingAction = false
                self.lastError = UllageCommandError.wrapping(error)
                self.lastAction = nil
            }
        }
    }

    func remove(appID: Int) {
        guard !isPerformingAction else { return }
        isPerformingAction = true
        lastError = nil
        lastAction = "Removing mapping…"
        let commandClient = client

        Task { [weak self, commandClient] in
            do {
                _ = try await commandClient.remove(appID: appID)
                guard let self else { return }
                self.isPerformingAction = false
                self.lastAction = "Mapping removed."
                self.refresh()
            } catch {
                guard let self else { return }
                self.isPerformingAction = false
                self.lastError = UllageCommandError.wrapping(error)
                self.lastAction = nil
            }
        }
    }

    func setSteamDepotMode(_ mode: SteamDepotMode) {
        guard !isPerformingAction else { return }
        isPerformingAction = true
        lastError = nil
        lastAction = mode == .windows ? "Enabling Windows depot mode…" : "Using native depot mode…"
        let commandClient = client

        Task { [weak self, commandClient] in
            do {
                _ = try await commandClient.setSteamDepotMode(mode)
                guard let self else { return }
                self.isPerformingAction = false
                self.lastAction = mode == .windows ? "Windows depot mode enabled." : "Native depot mode enabled."
                self.refresh()
            } catch {
                guard let self else { return }
                self.isPerformingAction = false
                self.lastError = UllageCommandError.wrapping(error)
                self.lastAction = nil
            }
        }
    }

    func openSteam() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Steam.app"))
    }

    private func keepSelectionValid() {
        if let selectedGameID, games.contains(where: { $0.appID == selectedGameID }) {
            return
        }
        selectedGameID = games.first?.appID
    }
}
