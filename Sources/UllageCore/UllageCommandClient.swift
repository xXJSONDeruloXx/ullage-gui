import Darwin
import Dispatch
import Foundation

public struct UllageInstallRequest: Sendable {
    public let appID: Int
    public let runtimeID: String?
    public let target: String?
    public let installDirectory: String?
    public let prefix: String?
    public let wineRoot: String?
    public let gptkRoot: String?
    public let bridgeRoot: String?
    public let cloudNative: Bool
    public let preserveSteamTransport: Bool
    public let launchParameters: UllageLaunchParameters
    public let restartSteam: Bool

    public init(
        appID: Int,
        runtimeID: String? = nil,
        target: String? = nil,
        installDirectory: String? = nil,
        prefix: String? = nil,
        wineRoot: String? = nil,
        gptkRoot: String? = nil,
        bridgeRoot: String? = nil,
        cloudNative: Bool = true,
        preserveSteamTransport: Bool = true,
        launchParameters: UllageLaunchParameters = .defaults,
        restartSteam: Bool = true
    ) {
        self.appID = appID
        self.runtimeID = runtimeID
        self.target = target
        self.installDirectory = installDirectory
        self.prefix = prefix
        self.wineRoot = wineRoot
        self.gptkRoot = gptkRoot
        self.bridgeRoot = bridgeRoot
        self.cloudNative = cloudNative
        self.preserveSteamTransport = preserveSteamTransport
        self.launchParameters = launchParameters
        self.restartSteam = restartSteam
    }
}

public enum UllageCommandError: Error, Equatable, Sendable, LocalizedError {
    case executableNotFound(path: String)
    case processFailed(message: String)
    case invalidResponse(message: String)
    case apiVersionMismatch(expected: Int, actual: Int)
    case remote(UllageCLIError)

    public var code: String {
        switch self {
        case .executableNotFound: return "cli_not_found"
        case .processFailed: return "cli_failed"
        case .invalidResponse: return "invalid_response"
        case .apiVersionMismatch: return "unsupported_api_version"
        case let .remote(error): return error.code
        }
    }

    public var isRecoverable: Bool {
        switch self {
        case .remote(let error): return error.recoverable
        case .executableNotFound, .apiVersionMismatch: return false
        case .processFailed, .invalidResponse: return true
        }
    }

    public var errorDescription: String? {
        switch self {
        case let .executableNotFound(path):
            return "Ullage CLI was not found or is not executable: \(path)"
        case let .processFailed(message), let .invalidResponse(message):
            return message
        case let .apiVersionMismatch(expected, actual):
            return "Ullage CLI API version \(actual) is not supported; expected \(expected)."
        case let .remote(error):
            return error.message
        }
    }

    public static func wrapping(_ error: Error) -> Self {
        if let error = error as? Self { return error }
        return .processFailed(message: error.localizedDescription)
    }
}

public protocol UllageCommanding: Sendable {
    func doctor() async throws -> UllageSystemStatusResponse
    func library() async throws -> UllageLibraryResponse
    func runtimeList() async throws -> UllageRuntimeListResponse
    func inspect(appID: Int) async throws -> UllageInspectResponse
    func plan(appID: Int, runtimeID: String?, cloudNative: Bool) async throws -> UllagePlanResponse
    func install(_ request: UllageInstallRequest) async throws -> UllageMutationResponse
    func repair(appID: Int, restartSteam: Bool) async throws -> UllageMutationResponse
    func remove(appID: Int) async throws -> UllageMutationResponse
    func setSteamDepotMode(_ mode: SteamDepotMode) async throws -> UllageMutationResponse
}

public struct ProcessUllageCommandClient: UllageCommanding {
    public let cliExecutable: URL
    public let steamRoot: URL
    public let stateRoot: URL
    public let commandTimeout: TimeInterval

    public init(
        cliExecutable: URL,
        steamRoot: URL = Self.defaultSteamRoot,
        stateRoot: URL = Self.defaultStateRoot,
        commandTimeout: TimeInterval = 30
    ) {
        self.cliExecutable = cliExecutable
        self.steamRoot = steamRoot
        self.stateRoot = stateRoot
        self.commandTimeout = commandTimeout
    }

    public init(
        repoRoot: URL,
        steamRoot: URL = Self.defaultSteamRoot,
        stateRoot: URL = Self.defaultStateRoot,
        commandTimeout: TimeInterval = 30
    ) {
        self.init(
            cliExecutable: repoRoot
                .appendingPathComponent("bin", isDirectory: true)
                .appendingPathComponent("ullagectl"),
            steamRoot: steamRoot,
            stateRoot: stateRoot,
            commandTimeout: commandTimeout
        )
    }

    public static var defaultSteamRoot: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Steam", isDirectory: true)
    }

    public static var defaultStateRoot: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".ullage", isDirectory: true)
    }

    public static func defaultExecutable() -> URL {
        let environment = ProcessInfo.processInfo.environment
        if let configured = environment["ULLAGE_CLI"], !configured.isEmpty {
            return URL(fileURLWithPath: configured).standardizedFileURL
        }

        let home = FileManager.default.homeDirectoryForCurrentUser
        let candidates = [
            Bundle.main.resourceURL?.appendingPathComponent("ullage/bin/ullagectl"),
            Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/ullage/bin/ullagectl"),
            home.appendingPathComponent("Developer/ullage/bin/ullagectl"),
            home.appendingPathComponent(".ullage/bin/ullagectl"),
            URL(fileURLWithPath: "/usr/local/bin/ullagectl"),
            URL(fileURLWithPath: "/opt/homebrew/bin/ullagectl")
        ].compactMap { $0 }

        return candidates.first(where: {
            FileManager.default.isExecutableFile(atPath: $0.path)
        }) ?? candidates[0]
    }

    public func doctor() async throws -> UllageSystemStatusResponse {
        try await decode(UllageSystemStatusResponse.self, arguments: ["doctor"] + contextArguments())
    }

    public func library() async throws -> UllageLibraryResponse {
        try await decode(UllageLibraryResponse.self, arguments: ["library"] + contextArguments())
    }

    public func runtimeList() async throws -> UllageRuntimeListResponse {
        try await decode(UllageRuntimeListResponse.self, arguments: ["runtime", "list"] + contextArguments())
    }

    public func inspect(appID: Int) async throws -> UllageInspectResponse {
        return try await decode(
            UllageInspectResponse.self,
            arguments: ["inspect", String(appID)] + contextArguments()
        )
    }

    public func plan(appID: Int, runtimeID: String? = nil, cloudNative: Bool = true) async throws -> UllagePlanResponse {
        var arguments = ["plan", String(appID)] + contextArguments()
        append("--runtime", value: runtimeID, to: &arguments)
        if cloudNative { arguments.append("--cloud-native") }
        return try await decode(UllagePlanResponse.self, arguments: arguments)
    }

    public func install(_ request: UllageInstallRequest) async throws -> UllageMutationResponse {
        var arguments = ["install", String(request.appID)] + contextArguments()
        append("--runtime", value: request.runtimeID, to: &arguments)
        append("--target", value: request.target, to: &arguments)
        append("--install-dir", value: request.installDirectory, to: &arguments)
        append("--prefix", value: request.prefix, to: &arguments)
        append("--wine-root", value: request.wineRoot, to: &arguments)
        append("--gptk-root", value: request.gptkRoot, to: &arguments)
        append("--bridge-root", value: request.bridgeRoot, to: &arguments)
        append("--game-dir", value: request.launchParameters.gameDir, to: &arguments)
        append("--launch-entry", value: request.launchParameters.launchEntry, to: &arguments)
        append("--arch", value: request.launchParameters.arch, to: &arguments)
        append("--wine-dllpath", value: request.launchParameters.wineDLLPath, to: &arguments)
        append("--wine-dll-overrides", value: request.launchParameters.wineDLLOVerrides, to: &arguments)
        append("--wine-prefix-base", value: request.launchParameters.winePrefixBase, to: &arguments)
        append("--wine-arch", value: request.launchParameters.wineArch, to: &arguments)
        append("--sandboxfs-manifest", value: request.launchParameters.sandboxfsManifest, to: &arguments)
        append("--sandboxfs-lib", value: request.launchParameters.sandboxfsLib, to: &arguments)
        append("--steamclient64-forwarder", value: request.launchParameters.steamclient64Forwarder, to: &arguments)
        append("--steam-client-root", value: request.launchParameters.steamClientRoot, to: &arguments)
        append("--log", value: request.launchParameters.log, to: &arguments)
        append("--wine-debug", value: request.launchParameters.wineDebug, to: &arguments)
        append("--winemsync", value: request.launchParameters.winemsync, to: &arguments)
        append("--cloud-wine-user", value: request.launchParameters.cloudWineUser, to: &arguments)
        append("--cloud-steam3-account-id", value: request.launchParameters.cloudSteam3AccountID, to: &arguments)
        append("--cloud-native-platform", value: request.launchParameters.cloudNativePlatform, to: &arguments)
        append("--cloud-native-base", value: request.launchParameters.cloudNativeBase, to: &arguments)
        append("--cloud-native-addpath-root", value: request.launchParameters.cloudNativeAddpathRoot, to: &arguments)
        append("--cloud-steam-account-name", value: request.launchParameters.cloudSteamAccountName, to: &arguments)
        if request.cloudNative && request.launchParameters.cloudNative { arguments.append("--cloud-native") }
        if request.launchParameters.legacySteam { arguments.append("--legacy-steam") }
        let preserveTransport = request.preserveSteamTransport && request.launchParameters.preserveSteamTransport
        arguments.append(preserveTransport ? "--preserve-steam-transport" : "--clean-steam-transport")
        if request.restartSteam { arguments.append("--restart-steam") }
        return try await decode(UllageMutationResponse.self, arguments: arguments)
    }

    public func repair(appID: Int, restartSteam: Bool = true) async throws -> UllageMutationResponse {
        var arguments = ["repair", String(appID)] + contextArguments()
        if restartSteam { arguments.append("--restart-steam") }
        return try await decode(
            UllageMutationResponse.self,
            arguments: arguments
        )
    }

    public func remove(appID: Int) async throws -> UllageMutationResponse {
        try await decode(
            UllageMutationResponse.self,
            arguments: ["remove", String(appID)] + contextArguments()
        )
    }

    public func setSteamDepotMode(_ mode: SteamDepotMode) async throws -> UllageMutationResponse {
        guard mode != .unknown else {
            throw UllageCommandError.processFailed(message: "Steam depot mode must be Windows or native.")
        }
        return try await decode(
            UllageMutationResponse.self,
            arguments: ["steam", "set-depot-mode", mode.rawValue] + contextArguments()
        )
    }

    private func contextArguments() -> [String] {
        [
            "--steam-root", steamRoot.path,
            "--state-dir", stateRoot.path,
            "--json"
        ]
    }

    private func append(_ option: String, value: String?, to arguments: inout [String]) {
        guard let value, !value.isEmpty else { return }
        arguments += [option, value]
    }

    private func decode<T: Decodable>(_ type: T.Type, arguments: [String]) async throws -> T {
        let data = try await execute(arguments: arguments)
        do {
            return try Self.decoder().decode(type, from: data)
        } catch {
            throw UllageCommandError.invalidResponse(message: error.localizedDescription)
        }
    }

    private func execute(arguments: [String]) async throws -> Data {
        guard FileManager.default.isExecutableFile(atPath: cliExecutable.path) else {
            throw UllageCommandError.executableNotFound(path: cliExecutable.path)
        }

        let result = try await Self.runProcess(
            executablePath: cliExecutable.path,
            arguments: arguments,
            timeout: commandTimeout
        )
        if result.timedOut {
            throw UllageCommandError.processFailed(
                message: "Ullage CLI timed out after " + String(Int(commandTimeout)) + " seconds."
            )
        }
        guard let data = result.stdout.data(using: .utf8), !data.isEmpty else {
            let message = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw UllageCommandError.processFailed(
                message: message.isEmpty ? "Ullage CLI returned no JSON response." : message
            )
        }

        let header: ResponseHeader
        do {
            header = try Self.decoder().decode(ResponseHeader.self, from: data)
        } catch {
            let detail = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw UllageCommandError.invalidResponse(
                message: detail.isEmpty ? error.localizedDescription : detail
            )
        }

        guard header.apiVersion == 1 else {
            throw UllageCommandError.apiVersionMismatch(expected: 1, actual: header.apiVersion)
        }
        guard header.ok else {
            throw UllageCommandError.remote(
                header.error ?? UllageCLIError(
                    code: "command_failed",
                    message: "Ullage CLI rejected the command.",
                    recoverable: false
                )
            )
        }
        guard result.status == 0 else {
            let message = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            throw UllageCommandError.processFailed(
                message: message.isEmpty ? "Ullage CLI exited with status \(result.status)." : message
            )
        }
        return data
    }

    private struct ResponseHeader: Decodable {
        let apiVersion: Int
        let ok: Bool
        let error: UllageCLIError?
    }

    private struct ProcessResult: Sendable {
        let status: Int32
        let stdout: String
        let stderr: String
        let timedOut: Bool
    }

    private static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }

    private static func cliEnvironment() -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        environment.removeValue(forKey: "__PYVENV_LAUNCHER__")

        let existingPath = environment["PATH"]?.split(separator: ":").map(String.init) ?? []
        let preferredPaths = ["/opt/homebrew/bin", "/usr/local/bin"]
        environment["PATH"] = (preferredPaths + existingPath).reduce(into: [String]()) { paths, path in
            if !paths.contains(path) {
                paths.append(path)
            }
        }.joined(separator: ":")
        return environment
    }

    private static func runProcess(
        executablePath: String,
        arguments: [String],
        timeout: TimeInterval
    ) async throws -> ProcessResult {
        try await Task.detached(priority: .userInitiated) {
            let outputDirectory = FileManager.default.temporaryDirectory
                .appendingPathComponent("ullage-cli-\(UUID().uuidString)", isDirectory: true)
            try FileManager.default.createDirectory(at: outputDirectory, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: outputDirectory) }

            let stdoutURL = outputDirectory.appendingPathComponent("stdout")
            let stderrURL = outputDirectory.appendingPathComponent("stderr")
            FileManager.default.createFile(atPath: stdoutURL.path, contents: nil)
            FileManager.default.createFile(atPath: stderrURL.path, contents: nil)
            let stdout = try FileHandle(forWritingTo: stdoutURL)
            let stderr = try FileHandle(forWritingTo: stderrURL)
            defer {
                try? stdout.close()
                try? stderr.close()
            }

            let process = Process()
            process.executableURL = URL(fileURLWithPath: executablePath)
            process.arguments = arguments
            process.environment = Self.cliEnvironment()
            process.standardOutput = stdout
            process.standardError = stderr
            let termination = DispatchSemaphore(value: 0)
            process.terminationHandler = { _ in
                termination.signal()
            }
            do {
                try process.run()
            } catch {
                throw UllageCommandError.processFailed(message: error.localizedDescription)
            }

            var timedOut = false
            let timeoutInterval = DispatchTimeInterval.milliseconds(max(0, Int(timeout * 1_000)))
            if !Self.wait(for: termination, until: .now() + timeoutInterval) {
                timedOut = true
                process.terminate()
                if !Self.wait(for: termination, until: .now() + .seconds(1)) {
                    kill(process.processIdentifier, SIGKILL)
                    _ = Self.wait(for: termination, until: .now() + .seconds(1))
                }
            }
            process.waitUntilExit()
            try? stdout.close()
            try? stderr.close()
            if timedOut {
                return ProcessResult(status: -1, stdout: "", stderr: "", timedOut: true)
            }
            return ProcessResult(
                status: process.terminationStatus,
                stdout: String(data: try Data(contentsOf: stdoutURL), encoding: .utf8) ?? "",
                stderr: String(data: try Data(contentsOf: stderrURL), encoding: .utf8) ?? "",
                timedOut: false
            )
        }.value
    }

    private static func wait(for semaphore: DispatchSemaphore, until deadline: DispatchTime) -> Bool {
        semaphore.wait(timeout: deadline) == .success
    }
}
