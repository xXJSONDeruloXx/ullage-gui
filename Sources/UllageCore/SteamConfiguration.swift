import Foundation

public struct SteamConfigurationReader: Sendable {
    public static let windowsDepotDirective = "@sSteamCmdForcePlatformType windows"

    public init() {}

    public func windowsDepotConfigured(at steamRoot: URL) -> Bool {
        let configURL = steamRoot.appendingPathComponent("steam_dev.cfg")
        guard let contents = try? String(contentsOf: configURL, encoding: .utf8) else {
            return false
        }

        return Self.windowsDepotConfigured(in: contents)
    }

    public static func windowsDepotConfigured(in contents: String) -> Bool {
        contents
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .contains { line in
                line == windowsDepotDirective || line == "\"\(windowsDepotDirective)\""
            }
    }
}

public protocol SteamProcessSnapshotProviding: Sendable {
    func snapshot() -> [SteamProcess]
}

public struct SteamProcess: Equatable, Sendable {
    public let executable: String
    public let commandLine: String

    public init(executable: String, commandLine: String = "") {
        self.executable = executable
        self.commandLine = commandLine
    }
}

public struct SystemSteamProcessSnapshot: SteamProcessSnapshotProviding {
    public init() {}

    public func snapshot() -> [SteamProcess] {
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        process.arguments = ["-axo", "comm=,args="]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
            process.waitUntilExit()
            let data = output.fileHandleForReading.readDataToEndOfFile()
            guard let text = String(data: data, encoding: .utf8) else { return [] }
            return text.split(whereSeparator: \.isNewline).compactMap { line in
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty else { return nil }
                let parts = trimmed.split(maxSplits: 1, whereSeparator: { $0 == " " || $0 == "\t" })
                guard let executable = parts.first else { return nil }
                return SteamProcess(
                    executable: String(executable),
                    commandLine: parts.count > 1 ? String(parts[1]) : String(executable)
                )
            }
        } catch {
            return []
        }
    }
}

public struct SteamStatusDetector: Sendable {
    private let steamRoot: URL
    private let configuration: SteamConfigurationReader
    private let processProvider: any SteamProcessSnapshotProviding

    public init(
        steamRoot: URL,
        configuration: SteamConfigurationReader = .init(),
        processProvider: any SteamProcessSnapshotProviding = SystemSteamProcessSnapshot()
    ) {
        self.steamRoot = steamRoot
        self.configuration = configuration
        self.processProvider = processProvider
    }

    public func status() -> SteamStatus {
        let configured = configuration.windowsDepotConfigured(at: steamRoot)
        let processes = processProvider.snapshot()
        let steamProcesses = processes.filter(Self.isSteamProcess)

        guard !steamProcesses.isEmpty else {
            let detail = configured
                ? "Steam is stopped; Windows depot mode is configured."
                : "Steam is stopped; Windows depot mode is not configured."
            return SteamStatus(
                process: .stopped,
                windowsDepotConfigured: configured,
                activeDepotMode: .unknown,
                detail: detail
            )
        }

        let commandLineContainsWindowsFlag = steamProcesses.contains {
            $0.commandLine.contains(SteamConfigurationReader.windowsDepotDirective)
        }

        if commandLineContainsWindowsFlag {
            return SteamStatus(
                process: .running,
                windowsDepotConfigured: configured,
                activeDepotMode: .windows,
                detail: "Steam is running with the Windows depot flag."
            )
        }

        return SteamStatus(
            process: .running,
            windowsDepotConfigured: configured,
            activeDepotMode: .unknown,
            detail: configured
                ? "Steam is running; the config is present but the active depot mode is not verified."
                : "Steam is running without a verified Windows depot mode."
        )
    }

    private static func isSteamProcess(_ process: SteamProcess) -> Bool {
        let candidates = [process.executable, process.commandLine]
            .map { URL(fileURLWithPath: $0).lastPathComponent.lowercased() }

        return candidates.contains { name in
            name == "steam_osx" || name == "steam" || name == "steam.app"
        }
    }
}
