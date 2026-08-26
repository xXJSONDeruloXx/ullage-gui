import Foundation

public protocol UllageClient: Sendable {
    func status(appID: Int, steamRoot: URL, stateRoot: URL) async throws -> MappingStatus
    func prepare(game: InstalledGame, configuration: GameConfiguration, steamRoot: URL, stateRoot: URL) async throws
    func repair(appID: Int, steamRoot: URL, stateRoot: URL) async throws
    func remove(appID: Int, steamRoot: URL, stateRoot: URL) async throws
}

public struct NoopUllageClient: UllageClient {
    public init() {}

    public func status(appID: Int, steamRoot: URL, stateRoot: URL) async throws -> MappingStatus {
        .needsSetup
    }

    public func prepare(game: InstalledGame, configuration: GameConfiguration, steamRoot: URL, stateRoot: URL) async throws {}
    public func repair(appID: Int, steamRoot: URL, stateRoot: URL) async throws {}
    public func remove(appID: Int, steamRoot: URL, stateRoot: URL) async throws {}
}

public struct ProcessUllageClient: UllageClient {
    public let installExecutable: URL
    public let mappingExecutable: URL
    public let removeExecutable: URL

    public init(executable: URL) {
        self.installExecutable = executable
        let binDirectory = executable.deletingLastPathComponent()
        self.mappingExecutable = binDirectory.appendingPathComponent("ullage-mapping.py")
        self.removeExecutable = binDirectory.appendingPathComponent("ullage-remove")
    }

    public init(repoRoot: URL) {
        let binDirectory = repoRoot.appendingPathComponent("bin", isDirectory: true)
        self.init(executable: binDirectory.appendingPathComponent("ullage-install"))
    }

    public func status(appID: Int, steamRoot: URL, stateRoot: URL) async throws -> MappingStatus {
        let mappingTool = mappingExecutable
        let result = try await run(
            executable: URL(fileURLWithPath: "/usr/bin/env"),
            arguments: ["python3", mappingTool.path, "status", "--appid", String(appID), "--steam-root", steamRoot.path, "--state-dir", stateRoot.path, "--json"],
            allowNonZero: true
        )
        guard let data = result.stdout.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawStatus = object["status"] as? String else {
            throw SetupError.commandFailed(result.stderr)
        }
        return MappingStatus(rawValue: rawStatus) ?? .unavailable
    }

    public func prepare(game: InstalledGame, configuration: GameConfiguration, steamRoot: URL, stateRoot: URL) async throws {
        guard let installDirectory = game.installDirectory else {
            throw SetupError.commandFailed("The game has no discovered install directory.")
        }
        guard let target = findWindowsExecutable(in: installDirectory) else {
            throw SetupError.commandFailed("No Windows executable was found in the installed game directory.")
        }

        guard let runtime = configuration.runtimeProfile else {
            throw SetupError.commandFailed("The selected runner profile has no runtime paths configured.")
        }

        var arguments = [
            "--appid", String(game.appID),
            "--target", target.path,
            "--install-dir", installDirectory.path,
            "--steam-root", steamRoot.path,
            "--state-dir", stateRoot.path,
            "--prefix", (configuration.prefix ?? stateRoot.appendingPathComponent("compatdata/\(game.appID)/pfx")).path,
            "--wine-root", runtime.wineRoot.path,
            "--gptk-root", runtime.gptkRoot.path,
            "--bridge-root", runtime.bridgeRoot.path
        ]
        if !configuration.wineDLLOverrides.isEmpty {
            arguments += ["--wine-dll-overrides", configuration.wineDLLOverrides]
        }
        if configuration.cloudNative { arguments.append("--cloud-native") }
        if configuration.preservesSteamTransport { arguments.append("--preserve-steam-transport") }
        else { arguments.append("--clean-steam-transport") }
        _ = try await run(executable: installExecutable, arguments: arguments)
    }

    public func repair(appID: Int, steamRoot: URL, stateRoot: URL) async throws {
        _ = try await run(executable: mappingExecutable, arguments: ["repair", "--appid", String(appID), "--steam-root", steamRoot.path, "--state-dir", stateRoot.path])
    }

    public func remove(appID: Int, steamRoot: URL, stateRoot: URL) async throws {
        _ = try await run(executable: removeExecutable, arguments: ["--appid", String(appID), "--steam-root", steamRoot.path, "--state-dir", stateRoot.path])
    }

    private func findWindowsExecutable(in directory: URL) -> URL? {
        guard let enumerator = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: [.isRegularFileKey]) else { return nil }
        return enumerator.compactMap { $0 as? URL }.first { url in
            url.pathExtension.lowercased() == "exe" && (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
        }
    }

    private struct CommandResult: Sendable {
        let stdout: String
        let stderr: String
    }

    private func run(executable: URL, arguments: [String], allowNonZero: Bool = false) async throws -> CommandResult {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            let stdout = Pipe()
            let stderr = Pipe()
            process.executableURL = executable
            process.arguments = arguments
            process.standardOutput = stdout
            process.standardError = stderr
            try process.run()
            process.waitUntilExit()
            let out = String(data: stdout.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            let err = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            guard allowNonZero || process.terminationStatus == 0 else {
                throw SetupError.commandFailed(err.isEmpty ? out : err)
            }
            return CommandResult(stdout: out, stderr: err)
        }.value
    }
}
