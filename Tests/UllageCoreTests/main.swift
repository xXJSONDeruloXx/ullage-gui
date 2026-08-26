import Foundation
import UllageCore

@main
struct UllageCoreTests {
    static func main() async {
        do {
            try testWindowsDirectiveParsing()
            try testDetectorSeparatesConfiguredFromActiveSession()
            try testProcessFlagVerifiesWindowsMode()
            try testLibraryScanner()
            try testAdditionalLibraryScanner()
            try testUllageStateReader()
            try await testSetupCoordinator()
            print("UllageCoreTests: all tests passed")
        } catch {
            fputs("UllageCoreTests: FAILED: \(error)\n", stderr)
            exit(1)
        }
    }

    private static func testWindowsDirectiveParsing() throws {
        try expect(
            SteamConfigurationReader.windowsDepotConfigured(in: "# local\n@sSteamCmdForcePlatformType windows\n"),
            "exact Windows depot directive should be recognized"
        )
        try expect(
            !SteamConfigurationReader.windowsDepotConfigured(in: "@sSteamCmdForcePlatformType linux\n@sSteamCmdForcePlatformType windows-extra\n"),
            "similar directives should not be recognized"
        )
    }

    private static func testDetectorSeparatesConfiguredFromActiveSession() throws {
        let root = try FixtureDirectory()
        defer { root.cleanup() }
        try "@sSteamCmdForcePlatformType windows\n".write(
            to: root.url.appendingPathComponent("steam_dev.cfg"),
            atomically: true,
            encoding: .utf8
        )
        let provider = FixtureProcessProvider(processes: [SteamProcess(executable: "steam_osx")])
        let status = SteamStatusDetector(steamRoot: root.url, processProvider: provider).status()
        try expect(status.process == .running, "Steam process should be detected")
        try expect(status.windowsDepotConfigured, "config should be reported separately")
        try expect(status.activeDepotMode == .unknown, "config alone must not claim active Windows mode")
        try expect(!status.isReadyForWindowsGames, "unverified active mode must not be ready")
    }

    private static func testProcessFlagVerifiesWindowsMode() throws {
        let provider = FixtureProcessProvider(processes: [
            SteamProcess(executable: "steam_osx", commandLine: "steam_osx @sSteamCmdForcePlatformType windows")
        ])
        let status = SteamStatusDetector(
            steamRoot: URL(fileURLWithPath: "/does-not-exist"),
            processProvider: provider
        ).status()
        try expect(status.activeDepotMode == .windows, "Windows launch flag should verify active mode")
        try expect(status.isReadyForWindowsGames, "verified Windows mode should be ready")
    }

    private static func testLibraryScanner() throws {
        let root = try FixtureDirectory()
        defer { root.cleanup() }
        let steamApps = root.url.appendingPathComponent("steamapps", isDirectory: true)
        try FileManager.default.createDirectory(at: steamApps, withIntermediateDirectories: true)
        try manifest(appID: 12345, name: "Example Windows Game", installDir: "Example Game", stateFlags: 4)
            .write(to: steamApps.appendingPathComponent("appmanifest_12345.acf"), atomically: true, encoding: .utf8)
        try manifest(appID: 54321, name: "Not Installed", installDir: "Not Installed", stateFlags: 0)
            .write(to: steamApps.appendingPathComponent("appmanifest_54321.acf"), atomically: true, encoding: .utf8)

        let games = SteamLibraryScanner().scan(steamRoot: root.url)
        try expect(games.count == 1, "only fully installed manifests should be returned")
        try expect(games.first?.appID == 12345, "installed AppID should be parsed")
        try expect(games.first?.installDirectory?.lastPathComponent == "Example Game", "install directory should be derived")
    }

    private static func testAdditionalLibraryScanner() throws {
        let root = try FixtureDirectory()
        let second = try FixtureDirectory()
        defer {
            root.cleanup()
            second.cleanup()
        }
        let steamApps = root.url.appendingPathComponent("steamapps", isDirectory: true)
        let secondSteamApps = second.url.appendingPathComponent("steamapps", isDirectory: true)
        try FileManager.default.createDirectory(at: steamApps, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: secondSteamApps, withIntermediateDirectories: true)
        try """
        \"libraryfolders\"
        {
            \"1\"
            {
                \"path\" \"\(second.url.path)\"
            }
        }
        """.write(to: steamApps.appendingPathComponent("libraryfolders.vdf"), atomically: true, encoding: .utf8)
        try manifest(appID: 222, name: "Second Library Game", installDir: "Second Game", stateFlags: 4)
            .write(to: secondSteamApps.appendingPathComponent("appmanifest_222.acf"), atomically: true, encoding: .utf8)

        try expect(SteamLibraryScanner().scan(steamRoot: root.url).map(\.appID) == [222], "additional library path should be scanned")
    }

    private static func testUllageStateReader() throws {
        let root = try FixtureDirectory()
        defer { root.cleanup() }
        let configDirectory = root.url.appendingPathComponent("config/games", isDirectory: true)
        let launcherDirectory = root.url.appendingPathComponent("launchers", isDirectory: true)
        try FileManager.default.createDirectory(at: configDirectory, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: launcherDirectory, withIntermediateDirectories: true)
        try "appid=1\n".write(to: configDirectory.appendingPathComponent("1.conf"), atomically: true, encoding: .utf8)
        let launcher = launcherDirectory.appendingPathComponent("1.sh")
        try "#!/bin/sh\n".write(to: launcher, atomically: true, encoding: .utf8)
        try "{\"appid\": 1, \"entry\": \"0\"}".write(
            to: configDirectory.appendingPathComponent("1.launch.json"),
            atomically: true,
            encoding: .utf8
        )

        try expect(UllageStateReader().mappingStatus(appID: 1, stateRoot: root.url) == .ready, "complete generated state should be ready")
        try FileManager.default.removeItem(at: launcher)
        try expect(UllageStateReader().mappingStatus(appID: 1, stateRoot: root.url) == .broken, "missing launcher should be broken")
    }

    private static func testSetupCoordinator() async throws {
        let recorder = Recorder()
        let coordinator = SetupCoordinator(
            ullage: RecordingUllageClient(recorder: recorder),
            steam: RecordingSteamController(recorder: recorder)
        )
        try await coordinator.apply(
            plan: SetupPlan(games: [InstalledGame(appID: 1, name: "One"), InstalledGame(appID: 2, name: "Two")]),
            configurations: [:],
            steamRoot: URL(fileURLWithPath: "/steam"),
            stateRoot: URL(fileURLWithPath: "/state")
        )
        let finalStep = await coordinator.step
        try expect(finalStep == .complete, "coordinator should complete")
        try expect(recorder.events == ["quit", "wait", "prepare:1", "prepare:2", "launch"], "games should be applied in one stop/apply/launch sequence")

        let blockedRecorder = Recorder()
        let blocked = SetupCoordinator(
            ullage: RecordingUllageClient(recorder: blockedRecorder),
            steam: RecordingSteamController(recorder: blockedRecorder, stops: false)
        )
        do {
            try await blocked.apply(
                plan: SetupPlan(games: [InstalledGame(appID: 3, name: "Three")]),
                configurations: [:],
                steamRoot: URL(fileURLWithPath: "/steam"),
                stateRoot: URL(fileURLWithPath: "/state")
            )
            throw TestFailure(message: "a running Steam session should block apply")
        } catch SetupError.steamStillRunning {
            try expect(blockedRecorder.events == ["quit", "wait"], "blocked setup must not apply mappings")
        }
    }

    private static func manifest(appID: Int, name: String, installDir: String, stateFlags: Int) -> String {
        """
        \"AppState\"
        {
            \"appid\" \"\(appID)\"
            \"name\" \"\(name)\"
            \"StateFlags\" \"\(stateFlags)\"
            \"installdir\" \"\(installDir)\"
        }
        """
    }

    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        guard condition() else { throw TestFailure(message: message) }
    }
}

private struct TestFailure: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
}

private struct FixtureProcessProvider: SteamProcessSnapshotProviding {
    let processes: [SteamProcess]
    func snapshot() -> [SteamProcess] { processes }
}

private final class Recorder: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String] = []

    var events: [String] {
        lock.lock()
        defer { lock.unlock() }
        return values
    }

    func append(_ value: String) {
        lock.lock()
        values.append(value)
        lock.unlock()
    }
}

private struct RecordingUllageClient: UllageClient {
    let recorder: Recorder

    func status(appID: Int, steamRoot: URL, stateRoot: URL) async throws -> MappingStatus { .needsSetup }
    func prepare(game: InstalledGame, configuration: GameConfiguration, steamRoot: URL, stateRoot: URL) async throws {
        recorder.append("prepare:\(game.appID)")
    }
    func repair(appID: Int, steamRoot: URL, stateRoot: URL) async throws {}
    func remove(appID: Int, steamRoot: URL, stateRoot: URL) async throws {}
}

private struct RecordingSteamController: SteamLifecycleControlling {
    let recorder: Recorder
    let stops: Bool

    init(recorder: Recorder, stops: Bool = true) {
        self.recorder = recorder
        self.stops = stops
    }

    func requestQuit() async throws { recorder.append("quit") }
    func waitUntilStopped(timeout: Duration) async -> Bool {
        recorder.append("wait")
        return stops
    }
    func launchWindowsMode() async throws { recorder.append("launch") }
}

private struct FixtureDirectory {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ullage-gui-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func cleanup() {
        try? FileManager.default.removeItem(at: url)
    }
}
