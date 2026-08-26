import Foundation
import AppKit
import Combine
import UllageCore

@MainActor
final class AppModel: ObservableObject {
    @Published var steamStatus: SteamStatus
    @Published var games: [InstalledGame]
    @Published var selectedGameID: Int?
    @Published var showingSetup = false
    @Published var showingSettings = false
    @Published var isRefreshing = false
    @Published var lastAction: String?

    let steamRoot: URL
    let stateRoot: URL

    private let statusDetector: SteamStatusDetector
    private let scanner: SteamLibraryScanner

    init(
        steamRoot: URL = AppModel.defaultSteamRoot,
        stateRoot: URL = AppModel.defaultStateRoot,
        statusDetector: SteamStatusDetector? = nil,
        scanner: SteamLibraryScanner = .init()
    ) {
        self.steamRoot = steamRoot
        self.stateRoot = stateRoot
        self.statusDetector = statusDetector ?? SteamStatusDetector(steamRoot: steamRoot)
        self.scanner = scanner
        self.steamStatus = SteamStatus(
            process: .stopped,
            windowsDepotConfigured: false,
            activeDepotMode: .unknown,
            detail: "Checking Steam…"
        )
        self.games = []
        refresh()
    }

    static var defaultSteamRoot: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Steam", isDirectory: true)
    }

    static var defaultStateRoot: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".ullage", isDirectory: true)
    }

    var needsSetup: [InstalledGame] {
        games.filter { $0.mapping == .needsSetup || $0.mapping == .stale || $0.mapping == .broken }
    }

    var selectedGame: InstalledGame? {
        guard let selectedGameID else { return nil }
        return games.first { $0.appID == selectedGameID }
    }

    func refresh() {
        isRefreshing = true
        steamStatus = statusDetector.status()
        games = scanner.scan(steamRoot: steamRoot, stateRoot: stateRoot)
        isRefreshing = false
        if selectedGameID == nil { selectedGameID = games.first?.appID }
    }

    func select(_ game: InstalledGame) {
        selectedGameID = game.appID
    }

    func openSteam() {
        NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Steam.app"))
    }

    func showSetup() {
        showingSetup = true
    }
}
