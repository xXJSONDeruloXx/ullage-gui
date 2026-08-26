import Foundation

public enum SteamProcessState: String, Codable, Equatable, Sendable {
    case stopped
    case running
}

public enum SteamDepotMode: String, Codable, Equatable, Sendable {
    case windows
    case native
    case unknown
}

public struct SteamStatus: Codable, Equatable, Sendable {
    public let process: SteamProcessState
    public let windowsDepotConfigured: Bool
    public let activeDepotMode: SteamDepotMode
    public let detail: String

    public init(
        process: SteamProcessState,
        windowsDepotConfigured: Bool,
        activeDepotMode: SteamDepotMode,
        detail: String
    ) {
        self.process = process
        self.windowsDepotConfigured = windowsDepotConfigured
        self.activeDepotMode = activeDepotMode
        self.detail = detail
    }

    public var isReadyForWindowsGames: Bool {
        process == .running && activeDepotMode == .windows
    }

    public var canApplyStoppedSteamChanges: Bool {
        process == .stopped
    }
}

public enum MappingStatus: String, Codable, Equatable, Sendable {
    case ready = "healthy"
    case needsSetup = "missing"
    case stale
    case foreign
    case broken
    case unavailable
    case native
}

public enum CompatibilityConfidence: String, Codable, Equatable, Sendable {
    case untested
    case configured
    case knownIssue
    case works
}

public struct InstalledGame: Identifiable, Codable, Equatable, Sendable {
    public let appID: Int
    public var name: String
    public var installDirectory: URL?
    public var mapping: MappingStatus
    public var compatibility: CompatibilityConfidence
    public var runnerProfile: String
    public var prefix: URL?

    public var id: Int { appID }

    public init(
        appID: Int,
        name: String,
        installDirectory: URL? = nil,
        mapping: MappingStatus = .needsSetup,
        compatibility: CompatibilityConfidence = .untested,
        runnerProfile: String = "Ullage Default",
        prefix: URL? = nil
    ) {
        self.appID = appID
        self.name = name
        self.installDirectory = installDirectory
        self.mapping = mapping
        self.compatibility = compatibility
        self.runnerProfile = runnerProfile
        self.prefix = prefix
    }
}

public struct LaunchOption: Identifiable, Codable, Equatable, Sendable {
    public let key: String
    public var title: String
    public var executable: String
    public var arguments: String
    public var workingDirectory: String
    public var available: Bool

    public var id: String { key }

    public init(
        key: String,
        title: String,
        executable: String,
        arguments: String = "",
        workingDirectory: String = "",
        available: Bool = true
    ) {
        self.key = key
        self.title = title
        self.executable = executable
        self.arguments = arguments
        self.workingDirectory = workingDirectory
        self.available = available
    }
}

public struct GameConfiguration: Codable, Equatable, Sendable {
    public var runnerProfile: String
    public var runtimeProfile: RuntimeProfile?
    public var prefix: URL?
    public var launchOptions: [LaunchOption]
    public var wineDLLOverrides: String
    public var preservesSteamTransport: Bool
    public var cloudNative: Bool

    public init(
        runnerProfile: String = "Ullage Default",
        runtimeProfile: RuntimeProfile? = nil,
        prefix: URL? = nil,
        launchOptions: [LaunchOption] = [],
        wineDLLOverrides: String = "lsteamclient=b",
        preservesSteamTransport: Bool = true,
        cloudNative: Bool = true
    ) {
        self.runnerProfile = runnerProfile
        self.runtimeProfile = runtimeProfile
        self.prefix = prefix
        self.launchOptions = launchOptions
        self.wineDLLOverrides = wineDLLOverrides
        self.preservesSteamTransport = preservesSteamTransport
        self.cloudNative = cloudNative
    }
}

public struct RuntimeProfile: Codable, Equatable, Sendable {
    public var name: String
    public var wineRoot: URL
    public var gptkRoot: URL
    public var bridgeRoot: URL

    public init(name: String, wineRoot: URL, gptkRoot: URL, bridgeRoot: URL) {
        self.name = name
        self.wineRoot = wineRoot
        self.gptkRoot = gptkRoot
        self.bridgeRoot = bridgeRoot
    }
}

public struct SetupPlan: Equatable, Sendable {
    public let games: [InstalledGame]
    public let requiresSteamRestart: Bool
    public let summary: String

    public init(games: [InstalledGame], requiresSteamRestart: Bool = true) {
        self.games = games
        self.requiresSteamRestart = requiresSteamRestart
        self.summary = Self.makeSummary(games)
    }

    private static func makeSummary(_ games: [InstalledGame]) -> String {
        switch games.count {
        case 0: return "No games need setup."
        case 1: return "1 game is ready to prepare."
        default: return "\(games.count) games are ready to prepare in one transaction."
        }
    }
}

public enum SetupStep: String, Equatable, Sendable {
    case inspect
    case stopSteam
    case applyMappings
    case launchSteam
    case verify
    case complete
}

public enum SetupError: Error, Equatable, Sendable {
    case steamStillRunning
    case commandFailed(String)
    case verificationFailed(String)
}
