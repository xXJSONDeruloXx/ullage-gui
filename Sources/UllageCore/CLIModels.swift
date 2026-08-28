import Foundation

public enum SteamProcessState: String, Codable, Equatable, Sendable {
    case stopped
    case running
}

public enum SteamDepotMode: String, Codable, CaseIterable, Equatable, Sendable {
    case windows
    case native
    case unknown
}

public enum UllageGameState: String, Codable, CaseIterable, Sendable {
    case notInstalled = "not_installed"
    case ready
    case available
    case stale
    case broken
    case unsupported
    case native

    public init(from decoder: Decoder) throws {
        let rawValue = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: rawValue) ?? .unsupported
    }

    public var label: String {
        switch self {
        case .notInstalled: return "Not installed"
        case .ready: return "Ready"
        case .available: return "Needs setup"
        case .stale: return "Needs repair"
        case .broken: return "Broken mapping"
        case .unsupported: return "Unavailable"
        case .native: return "Native Mac"
        }
    }

    public var requiresSetup: Bool {
        switch self {
        case .available, .stale, .broken: return true
        case .notInstalled, .ready, .unsupported, .native: return false
        }
    }
}

public struct UllageCLIError: Codable, Equatable, Sendable {
    public let code: String
    public let message: String
    public let recoverable: Bool

    public init(code: String, message: String, recoverable: Bool) {
        self.code = code
        self.message = message
        self.recoverable = recoverable
    }
}

public struct UllageCheck: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let label: String
    public let status: String
    public let required: Bool
    public let path: String?
    public let remediation: String

    public init(
        id: String,
        label: String,
        status: String,
        required: Bool,
        path: String? = nil,
        remediation: String = ""
    ) {
        self.id = id
        self.label = label
        self.status = status
        self.required = required
        self.path = path
        self.remediation = remediation
    }
}

public struct UllageSteamStatus: Codable, Equatable, Sendable {
    public let process: SteamProcessState
    public let pids: [Int]
    public let windowsDepotConfigured: Bool
    public let activeDepotMode: SteamDepotMode
    public let configFile: String?
    public let executable: String?
    public let detail: String

    enum CodingKeys: String, CodingKey {
        case process, pids, windowsDepotConfigured, activeDepotMode
        case configFile, executable, detail
    }

    public init(
        process: SteamProcessState,
        pids: [Int] = [],
        windowsDepotConfigured: Bool,
        activeDepotMode: SteamDepotMode,
        configFile: String? = nil,
        executable: String? = nil,
        detail: String
    ) {
        self.process = process
        self.pids = pids
        self.windowsDepotConfigured = windowsDepotConfigured
        self.activeDepotMode = activeDepotMode
        self.configFile = configFile
        self.executable = executable
        self.detail = detail
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let processRaw = try container.decodeIfPresent(String.self, forKey: .process) ?? "stopped"
        let depotRaw = try container.decodeIfPresent(String.self, forKey: .activeDepotMode) ?? "unknown"
        self.init(
            process: SteamProcessState(rawValue: processRaw) ?? .stopped,
            pids: try container.decodeIfPresent([Int].self, forKey: .pids) ?? [],
            windowsDepotConfigured: try container.decodeIfPresent(Bool.self, forKey: .windowsDepotConfigured) ?? false,
            activeDepotMode: SteamDepotMode(rawValue: depotRaw) ?? .unknown,
            configFile: try container.decodeIfPresent(String.self, forKey: .configFile),
            executable: try container.decodeIfPresent(String.self, forKey: .executable),
            detail: try container.decodeIfPresent(String.self, forKey: .detail) ?? ""
        )
    }

    public var isWindowsModeVerified: Bool {
        activeDepotMode == .windows
    }
}

public struct UllageRuntimeProfile: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let name: String
    public let provider: String
    public let status: String
    public let wineRoot: String?
    public let gptkRoot: String?
    public let prefix: String?
    public let prefixBase: String?
    public let wineArch: String?
    public let sandboxfs: Bool
    public let sandboxfsManifest: String?
    public let sandboxfsLib: String?
    public let bridgeRoot: String?
    public let supports: [String]
    public let checks: [UllageCheck]

    enum CodingKeys: String, CodingKey {
        case id, name, provider, status, wineRoot, gptkRoot, prefix, prefixBase
        case wineArch, sandboxfs, sandboxfsManifest, sandboxfsLib, bridgeRoot
        case supports, checks
    }

    public init(
        id: String,
        name: String,
        provider: String,
        status: String,
        wineRoot: String? = nil,
        gptkRoot: String? = nil,
        prefix: String? = nil,
        prefixBase: String? = nil,
        wineArch: String? = nil,
        sandboxfs: Bool = false,
        sandboxfsManifest: String? = nil,
        sandboxfsLib: String? = nil,
        bridgeRoot: String? = nil,
        supports: [String] = [],
        checks: [UllageCheck] = []
    ) {
        self.id = id
        self.name = name
        self.provider = provider
        self.status = status
        self.wineRoot = wineRoot
        self.gptkRoot = gptkRoot
        self.prefix = prefix
        self.prefixBase = prefixBase
        self.wineArch = wineArch
        self.sandboxfs = sandboxfs
        self.sandboxfsManifest = sandboxfsManifest
        self.sandboxfsLib = sandboxfsLib
        self.bridgeRoot = bridgeRoot
        self.supports = supports
        self.checks = checks
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decode(String.self, forKey: .id),
            name: try container.decodeIfPresent(String.self, forKey: .name) ?? "Unnamed runtime",
            provider: try container.decodeIfPresent(String.self, forKey: .provider) ?? "unknown",
            status: try container.decodeIfPresent(String.self, forKey: .status) ?? "incomplete",
            wineRoot: try container.decodeIfPresent(String.self, forKey: .wineRoot),
            gptkRoot: try container.decodeIfPresent(String.self, forKey: .gptkRoot),
            prefix: try container.decodeIfPresent(String.self, forKey: .prefix),
            prefixBase: try container.decodeIfPresent(String.self, forKey: .prefixBase),
            wineArch: try container.decodeIfPresent(String.self, forKey: .wineArch),
            sandboxfs: try container.decodeIfPresent(Bool.self, forKey: .sandboxfs) ?? false,
            sandboxfsManifest: try container.decodeIfPresent(String.self, forKey: .sandboxfsManifest),
            sandboxfsLib: try container.decodeIfPresent(String.self, forKey: .sandboxfsLib),
            bridgeRoot: try container.decodeIfPresent(String.self, forKey: .bridgeRoot),
            supports: try container.decodeIfPresent([String].self, forKey: .supports) ?? [],
            checks: try container.decodeIfPresent([UllageCheck].self, forKey: .checks) ?? []
        )
    }

    public var isReady: Bool { status == "ready" }
}

public struct UllageRuntimeSummary: Codable, Equatable, Sendable {
    public let name: String?
    public let wineRoot: String?
    public let gptkRoot: String?
    public let bridgeRoot: String?
    public let prefix: String?
    public let architecture: String?
    public let transport: String?
    public let runtimeID: String?

    enum CodingKeys: String, CodingKey {
        case name, wineRoot, gptkRoot, bridgeRoot, prefix, architecture, transport
        case runtimeID = "runtimeId"
    }
}

public struct UllageLaunchParameters: Codable, Equatable, Sendable {
    public var gameDir: String?
    public var launchEntry: String?
    public var arch: String?
    public var wineDLLPath: String?
    public var wineDLLOVerrides: String?
    public var winePrefixBase: String?
    public var wineArch: String?
    public var sandboxfsManifest: String?
    public var sandboxfsLib: String?
    public var steamclient64Forwarder: String?
    public var steamClientRoot: String?
    public var log: String?
    public var wineDebug: String?
    public var winemsync: String?
    public var cloudWineUser: String?
    public var cloudSteam3AccountID: String?
    public var cloudNativePlatform: String?
    public var cloudNativeBase: String?
    public var cloudNativeAddpathRoot: String?
    public var cloudSteamAccountName: String?
    public var legacySteam: Bool
    public var preserveSteamTransport: Bool
    public var cloudNative: Bool

    public init(
        gameDir: String? = nil,
        launchEntry: String? = nil,
        arch: String? = nil,
        wineDLLPath: String? = nil,
        wineDLLOVerrides: String? = nil,
        winePrefixBase: String? = nil,
        wineArch: String? = nil,
        sandboxfsManifest: String? = nil,
        sandboxfsLib: String? = nil,
        steamclient64Forwarder: String? = nil,
        steamClientRoot: String? = nil,
        log: String? = nil,
        wineDebug: String? = nil,
        winemsync: String? = nil,
        cloudWineUser: String? = nil,
        cloudSteam3AccountID: String? = nil,
        cloudNativePlatform: String? = nil,
        cloudNativeBase: String? = nil,
        cloudNativeAddpathRoot: String? = nil,
        cloudSteamAccountName: String? = nil,
        legacySteam: Bool = false,
        preserveSteamTransport: Bool = true,
        cloudNative: Bool = true
    ) {
        self.gameDir = gameDir
        self.launchEntry = launchEntry
        self.arch = arch
        self.wineDLLPath = wineDLLPath
        self.wineDLLOVerrides = wineDLLOVerrides
        self.winePrefixBase = winePrefixBase
        self.wineArch = wineArch
        self.sandboxfsManifest = sandboxfsManifest
        self.sandboxfsLib = sandboxfsLib
        self.steamclient64Forwarder = steamclient64Forwarder
        self.steamClientRoot = steamClientRoot
        self.log = log
        self.wineDebug = wineDebug
        self.winemsync = winemsync
        self.cloudWineUser = cloudWineUser
        self.cloudSteam3AccountID = cloudSteam3AccountID
        self.cloudNativePlatform = cloudNativePlatform
        self.cloudNativeBase = cloudNativeBase
        self.cloudNativeAddpathRoot = cloudNativeAddpathRoot
        self.cloudSteamAccountName = cloudSteamAccountName
        self.legacySteam = legacySteam
        self.preserveSteamTransport = preserveSteamTransport
        self.cloudNative = cloudNative
    }

    public static let defaults = Self(
        arch: "auto",
        wineDLLOVerrides: "lsteamclient=b",
        wineDebug: "-all",
        winemsync: "1"
    )

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            gameDir: try container.decodeIfPresent(String.self, forKey: .gameDir),
            launchEntry: try container.decodeIfPresent(String.self, forKey: .launchEntry),
            arch: try container.decodeIfPresent(String.self, forKey: .arch),
            wineDLLPath: try container.decodeIfPresent(String.self, forKey: .wineDLLPath),
            wineDLLOVerrides: try container.decodeIfPresent(String.self, forKey: .wineDLLOVerrides),
            winePrefixBase: try container.decodeIfPresent(String.self, forKey: .winePrefixBase),
            wineArch: try container.decodeIfPresent(String.self, forKey: .wineArch),
            sandboxfsManifest: try container.decodeIfPresent(String.self, forKey: .sandboxfsManifest),
            sandboxfsLib: try container.decodeIfPresent(String.self, forKey: .sandboxfsLib),
            steamclient64Forwarder: try container.decodeIfPresent(String.self, forKey: .steamclient64Forwarder),
            steamClientRoot: try container.decodeIfPresent(String.self, forKey: .steamClientRoot),
            log: try container.decodeIfPresent(String.self, forKey: .log),
            wineDebug: try container.decodeIfPresent(String.self, forKey: .wineDebug),
            winemsync: try container.decodeIfPresent(String.self, forKey: .winemsync),
            cloudWineUser: try container.decodeIfPresent(String.self, forKey: .cloudWineUser),
            cloudSteam3AccountID: try container.decodeIfPresent(String.self, forKey: .cloudSteam3AccountID),
            cloudNativePlatform: try container.decodeIfPresent(String.self, forKey: .cloudNativePlatform),
            cloudNativeBase: try container.decodeIfPresent(String.self, forKey: .cloudNativeBase),
            cloudNativeAddpathRoot: try container.decodeIfPresent(String.self, forKey: .cloudNativeAddpathRoot),
            cloudSteamAccountName: try container.decodeIfPresent(String.self, forKey: .cloudSteamAccountName),
            legacySteam: try container.decodeIfPresent(Bool.self, forKey: .legacySteam) ?? false,
            preserveSteamTransport: try container.decodeIfPresent(Bool.self, forKey: .preserveSteamTransport) ?? true,
            cloudNative: try container.decodeIfPresent(Bool.self, forKey: .cloudNative) ?? true
        )
    }

    private enum CodingKeys: String, CodingKey {
        case gameDir, launchEntry, arch
        case wineDLLPath = "wineDllpath"
        case wineDLLOVerrides = "wineDllOverrides"
        case winePrefixBase, wineArch
        case sandboxfsManifest, sandboxfsLib, steamclient64Forwarder, steamClientRoot, log
        case wineDebug, winemsync, cloudWineUser
        case cloudSteam3AccountID = "cloudSteam3AccountId"
        case cloudNativePlatform
        case cloudNativeBase, cloudNativeAddpathRoot, cloudSteamAccountName
        case legacySteam, preserveSteamTransport, cloudNative
    }
}

public struct UllageLaunchOption: Codable, Equatable, Sendable, Identifiable {
    public let entry: String
    public let title: String
    public let executable: String
    public let currentExecutable: String?
    public let arguments: String
    public let workingDirectory: String
    public let path: String?
    public let arch: String?
    public let architecture: String?
    public let available: Bool
    public let usable: Bool
    public let reason: String

    enum CodingKeys: String, CodingKey {
        case entry, title, executable, currentExecutable, arguments, workingDirectory
        case path, arch, architecture, available, usable, reason
    }

    public var id: String { entry }

    public var displayArchitecture: String {
        architecture ?? arch ?? "unknown"
    }
}

public struct UllageMappingSummary: Codable, Equatable, Sendable {
    public let status: String?
    public let reason: String?
    public let stateFile: String?
    public let configFile: String?
    public let launcher: String?

    enum CodingKeys: String, CodingKey {
        case status, reason, stateFile, configFile, launcher
    }
}

public struct UllageCloudStatus: Codable, Equatable, Sendable {
    public let mode: String
    public let status: String
    public let supportedRoots: [String]
    public let unsupportedRoots: [String]
    public let stateFile: String?

    enum CodingKeys: String, CodingKey {
        case mode, status, supportedRoots, unsupportedRoots, stateFile
    }

    public var isHealthy: Bool { status == "healthy" }
}

public struct UllageProcess: Codable, Equatable, Sendable, Identifiable {
    public let pid: String
    public let executable: String
    public let command: String

    public var id: String { pid }
}

public struct UllageStopSummary: Codable, Equatable, Sendable {
    public let requested: Bool?
    public let wineExit: Int?
    public let signalReceived: Bool?
    public let reapedGameProcesses: Int?
    public let reapedHelpers: Int?
    public let prefixClean: Bool?
    public let log: String?

    enum CodingKeys: String, CodingKey {
        case requested, wineExit, signalReceived, reapedGameProcesses, reapedHelpers
        case prefixClean, log
    }
}

public struct UllageSessionReceipt: Codable, Equatable, Sendable {
    public let apiVersion: Int?
    public let appID: Int?
    public let entry: String?
    public let arch: String?
    public let runtime: String?
    public let started: String?
    public let ended: String?
    public let nativeStopObserved: Bool?
    public let wineExit: Int?
    public let signalReceived: Bool?
    public let reapedGameProcesses: Int?
    public let reapedHelpers: Int?
    public let prefixClean: Bool?
    public let lastStop: UllageStopSummary?

    enum CodingKeys: String, CodingKey {
        case apiVersion, entry, arch, runtime, started, ended
        case appID = "appid"
        case nativeStopObserved, wineExit, signalReceived, reapedGameProcesses
        case reapedHelpers, prefixClean, lastStop
    }
}

public struct UllageDiagnostics: Codable, Equatable, Sendable {
    public let mapping: String?
    public let steamworksBridge: String?
    public let steamTransport: String?
    public let steamCloud: String?
    public let lastStop: UllageStopSummary?
    public let receipt: String?
    public let residualProcesses: [UllageProcess]
    public let lastRun: UllageSessionReceipt?

    enum CodingKeys: String, CodingKey {
        case mapping, steamworksBridge, steamTransport, steamCloud, lastStop
        case receipt, residualProcesses, lastRun
    }
}

public struct UllageGame: Codable, Equatable, Sendable, Identifiable {
    public let appID: Int
    public let name: String
    public let installed: Bool
    public let installDirectory: String?
    public let state: UllageGameState
    public let mapping: UllageMappingSummary?
    public let mappingStatus: String
    public let mappingReason: String
    public let windowsDepotPresent: Bool
    public let windowsDepot: Bool
    public let launchOptions: [UllageLaunchOption]
    public let runtime: UllageRuntimeSummary?
    public let launchParameters: UllageLaunchParameters
    public let cloud: UllageCloudStatus?
    public let diagnostics: UllageDiagnostics?

    enum CodingKeys: String, CodingKey {
        case name, installed, state, mapping, mappingStatus, mappingReason
        case installDirectory = "installDir"
        case appID = "appid"
        case windowsDepotPresent, windowsDepot, launchOptions, runtime, launchParameters, cloud, diagnostics
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let installDirectory = try container.decodeIfPresent(String.self, forKey: .installDirectory)
        self.appID = try container.decode(Int.self, forKey: .appID)
        self.name = try container.decodeIfPresent(String.self, forKey: .name) ?? "AppID \(appID)"
        self.installed = try container.decodeIfPresent(Bool.self, forKey: .installed) ?? (installDirectory != nil)
        self.installDirectory = installDirectory
        self.state = try container.decodeIfPresent(UllageGameState.self, forKey: .state) ?? .unsupported
        self.mapping = try container.decodeIfPresent(UllageMappingSummary.self, forKey: .mapping)
        self.mappingStatus = try container.decodeIfPresent(String.self, forKey: .mappingStatus) ?? "unavailable"
        self.mappingReason = try container.decodeIfPresent(String.self, forKey: .mappingReason) ?? ""
        self.windowsDepotPresent = try container.decodeIfPresent(Bool.self, forKey: .windowsDepotPresent) ?? false
        self.windowsDepot = try container.decodeIfPresent(Bool.self, forKey: .windowsDepot) ?? self.windowsDepotPresent
        self.launchOptions = try container.decodeIfPresent([UllageLaunchOption].self, forKey: .launchOptions) ?? []
        self.runtime = try container.decodeIfPresent(UllageRuntimeSummary.self, forKey: .runtime)
        self.launchParameters = try container.decodeIfPresent(UllageLaunchParameters.self, forKey: .launchParameters) ?? .defaults
        self.cloud = try container.decodeIfPresent(UllageCloudStatus.self, forKey: .cloud)
        self.diagnostics = try container.decodeIfPresent(UllageDiagnostics.self, forKey: .diagnostics)
    }

    public var id: Int { appID }
    public var needsSetup: Bool { state.requiresSetup }
    public var hasUsableLaunch: Bool { launchOptions.contains(where: { $0.available }) }

    public var mappingLabel: String {
        switch mappingStatus {
        case "healthy": return "Ready"
        case "missing": return "Needs setup"
        case "stale": return "Needs repair"
        case "foreign": return "Changed outside Ullage"
        case "broken", "invalid": return "Broken mapping"
        default: return state.label
        }
    }
}

public struct UllageRuntimeStatus: Codable, Equatable, Sendable {
    public let selected: String?
    public let profiles: [UllageRuntimeProfile]
    public let name: String
    public let wineRoot: String?
    public let gptkRoot: String?
    public let bridgeRoot: String?
    public let prefix: String?
    public let checks: [UllageCheck]
    public let ready: Bool

    enum CodingKeys: String, CodingKey {
        case selected, profiles, name, wineRoot, gptkRoot, bridgeRoot, prefix, checks, ready
    }
}

public struct UllageSystemStatusResponse: Codable, Equatable, Sendable {
    public let status: String
    public let requiresSteamStopped: Bool
    public let canMutate: Bool
    public let steamRoot: String
    public let stateRoot: String
    public let steam: UllageSteamStatus
    public let runtime: UllageRuntimeStatus
    public let checks: [UllageCheck]

    enum CodingKeys: String, CodingKey {
        case status, requiresSteamStopped, canMutate, steamRoot, stateRoot, steam, runtime, checks
    }
}

public struct UllageLibraryResponse: Codable, Equatable, Sendable {
    public let steamRoot: String
    public let stateRoot: String
    public let games: [UllageGame]
    public let count: Int
    public let notInstalled: [UllageGame]
    public let runtimes: [UllageRuntimeProfile]
    public let selectedRuntime: String?

    enum CodingKeys: String, CodingKey {
        case steamRoot, stateRoot, games, count, notInstalled, runtimes, selectedRuntime
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.steamRoot = try container.decodeIfPresent(String.self, forKey: .steamRoot) ?? ""
        self.stateRoot = try container.decodeIfPresent(String.self, forKey: .stateRoot) ?? ""
        self.games = try container.decodeIfPresent([UllageGame].self, forKey: .games) ?? []
        self.count = try container.decodeIfPresent(Int.self, forKey: .count) ?? games.count
        self.notInstalled = try container.decodeIfPresent([UllageGame].self, forKey: .notInstalled) ?? []
        self.runtimes = try container.decodeIfPresent([UllageRuntimeProfile].self, forKey: .runtimes) ?? []
        self.selectedRuntime = try container.decodeIfPresent(String.self, forKey: .selectedRuntime)
    }
}

public struct UllageRuntimeListResponse: Codable, Equatable, Sendable {
    public let runtimes: [UllageRuntimeProfile]
    public let count: Int
}

public struct UllageInspectResponse: Codable, Equatable, Sendable {
    public let appID: Int
    public let game: UllageGame

    enum CodingKeys: String, CodingKey {
        case game
        case appID = "appid"
    }
}

public struct UllagePlanLaunch: Codable, Equatable, Sendable, Identifiable {
    public let entry: String
    public let action: String
    public let executable: String
    public let arguments: String
    public let workingDirectory: String
    public let arch: String?
    public let reason: String

    enum CodingKeys: String, CodingKey {
        case entry, action, executable, arguments, workingDirectory, arch, reason
    }

    public var id: String { entry }
}

public struct UllagePlanCloud: Codable, Equatable, Sendable {
    public let action: String
    public let roots: [String]
    public let status: String
}

public struct UllagePlanIssue: Codable, Equatable, Sendable, Identifiable {
    public let code: String
    public let message: String

    public var id: String { code }
}

public struct UllagePlan: Codable, Equatable, Sendable {
    public let operation: String
    public let appID: Int
    public let name: String
    public let installDirectory: String
    public let requiresSteamStopped: Bool
    public let steamProcess: String
    public let launches: [UllagePlanLaunch]
    public let cloud: UllagePlanCloud
    public let runtime: UllageRuntimeProfile?
    public let ready: Bool
    public let issues: [UllagePlanIssue]

    enum CodingKeys: String, CodingKey {
        case operation, name, requiresSteamStopped, steamProcess
        case installDirectory = "installDir"
        case appID = "appid"
        case launches, cloud, runtime, ready, issues
    }
}

public struct UllagePlanResponse: Codable, Equatable, Sendable {
    public let appID: Int
    public let plan: UllagePlan

    enum CodingKeys: String, CodingKey {
        case plan
        case appID = "appid"
    }
}

public struct UllageSteamSessionStart: Codable, Equatable, Sendable {
    public let ready: Bool
    public let started: Bool
    public let appinfoLoaded: Bool
    public let steamHelper: Bool
    public let pids: [Int]

    enum CodingKeys: String, CodingKey {
        case ready, started, appinfoLoaded, steamHelper, pids
    }
}

public struct UllageSteamSessionStop: Codable, Equatable, Sendable {
    public let wasRunning: Bool
    public let stopped: Bool

    enum CodingKeys: String, CodingKey {
        case wasRunning, stopped
    }
}

public struct UllageSteamSession: Codable, Equatable, Sendable {
    public let requested: Bool?
    public let stopped: UllageSteamSessionStop?
    public let started: UllageSteamSessionStart?

    enum CodingKeys: String, CodingKey {
        case requested, stopped, started
    }

    public var isReady: Bool { started?.ready == true }
}

public struct UllageMutationResponse: Codable, Equatable, Sendable {
    public let appID: Int?
    public let message: String?
    public let output: String?
    public let backup: String?
    public let stateRoot: String?
    public let game: UllageGame?
    public let runtime: UllageRuntimeProfile?
    public let mapping: UllageMappingSummary?
    public let steam: UllageSteamStatus?
    public let changed: Bool?
    public let restartRequired: Bool?
    public let requiresSteamStopped: Bool?
    public let steamSession: UllageSteamSession?

    enum CodingKeys: String, CodingKey {
        case message, output, backup, stateRoot, game, runtime, mapping, steam
        case changed, restartRequired, requiresSteamStopped, steamSession
        case appID = "appid"
    }
}

public struct UllageCapabilitiesResponse: Codable, Equatable, Sendable {
    public let capabilities: [String]
}
