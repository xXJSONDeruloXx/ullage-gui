import Foundation
import UllageCore

@main
struct UllageCoreTests {
    static func main() async {
        do {
            try testCLIModelDecoding()
            try await testCommandClient()
            try await testCommandTimeout()
            if let liveCLI = ProcessInfo.processInfo.environment["ULLAGE_LIVE_CLI"] {
                try await testLiveCommandClient(cli: URL(fileURLWithPath: liveCLI))
            }
            print("UllageCoreTests: all tests passed")
        } catch {
            fputs("UllageCoreTests: FAILED: \(error)\n", stderr)
            exit(1)
        }
    }

    private static func testCLIModelDecoding() throws {
        let data = Data(#"""
        {
          "api_version": 1,
          "appid": 3480,
          "command": "inspect",
          "ok": true,
          "game": {
            "appid": 3480,
            "name": "Peggle Deluxe",
            "install_dir": "/steam/steamapps/common/Peggle Deluxe",
            "state": "ready",
            "mapping": { "status": "healthy", "reason": "appinfo and generated state agree" },
            "mapping_status": "healthy",
            "mapping_reason": "appinfo and generated state agree",
            "windows_depot_present": true,
            "windows_depot": true,
            "launch_options": [{
              "entry": "0",
              "title": "Entry 0",
              "executable": "peggle.exe",
              "current_executable": "peggle.exe",
              "arguments": "",
              "working_directory": "",
              "path": "/steam/peggle.exe",
              "arch": "win32",
              "architecture": "win32",
              "available": true,
              "usable": true,
              "reason": ""
            }],
            "runtime": {
              "name": "GameHub Wine",
              "runtime_id": "gamehub-container-1",
              "transport": "preserved"
            },
            "launch_parameters": {
              "wine_dll_overrides": "lsteamclient=b",
              "wine_debug": "-all",
              "winemsync": "1",
              "preserve_steam_transport": true,
              "cloud_native": true
            },
            "cloud": {
              "mode": "native",
              "status": "healthy",
              "supported_roots": [],
              "unsupported_roots": [],
              "state_file": null
            }
          }
        }
        """#.utf8)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let response = try decoder.decode(UllageInspectResponse.self, from: data)
        try expect(response.appID == 3480, "CLI AppID should decode from appid")
        try expect(response.game.state == .ready, "CLI game state should decode")
        try expect(response.game.runtime?.runtimeID == "gamehub-container-1", "runtime ID should decode from runtime_id")
        try expect(response.game.launchOptions.first?.displayArchitecture == "win32", "launch architecture should decode")
        try expect(response.game.launchParameters.wineDLLOVerrides == "lsteamclient=b", "launch parameters should decode")

        let libraryData = Data(#"""
        {
          "api_version": 1,
          "command": "library",
          "ok": true,
          "games": [],
          "count": 0,
          "not_installed": [{
            "appid": 77,
            "name": "Example Game",
            "installed": false,
            "install_dir": null,
            "state": "not_installed"
          }]
        }
        """#.utf8)
        let library = try decoder.decode(UllageLibraryResponse.self, from: libraryData)
        try expect(library.notInstalled.first?.state == .notInstalled, "not-installed catalog entries should decode")
    }

    private static func testCommandClient() async throws {
        let root = try FixtureDirectory()
        defer { root.cleanup() }
        let executable = root.url.appendingPathComponent("ullagectl")
        try """
        #!/bin/sh
        case "$1" in
          library)
            printf '%s\\n' '{"api_version":1,"command":"library","ok":true,"steam_root":"/steam","state_root":"/state","games":[],"count":0,"runtimes":[],"selected_runtime":null}'
            ;;
          runtime)
            printf '%s\\n' '{"api_version":1,"command":"runtime list","ok":true,"runtimes":[],"count":0}'
            ;;
          install)
            case " $* " in
              *" --restart-steam "*) ;;
              *) exit 2 ;;
            esac
            case " $* " in
              *" --wine-dll-overrides lsteamclient=b "*) ;;
              *) exit 2 ;;
            esac
            printf '%s\\n' '{"api_version":1,"command":"install","ok":true,"appid":42,"message":"mapping installed","changed":true,"restart_required":false,"steam_session":{"started":{"ready":true,"started":true,"appinfo_loaded":true,"steam_helper":true,"pids":[101]}}}'
            ;;
          repair)
            case " $* " in
              *" --restart-steam "*) ;;
              *) exit 2 ;;
            esac
            printf '%s\\n' '{"api_version":1,"command":"repair","ok":true,"appid":42,"message":"mapping repaired","changed":true,"restart_required":false,"steam_session":{"started":{"ready":true,"started":true,"appinfo_loaded":true,"steam_helper":true,"pids":[101]}}}'
            ;;
          steam)
            printf '%s\\n' '{"api_version":1,"command":"steam set-depot-mode","ok":true,"mode":"windows","steam":{"process":"stopped","pids":[],"windows_depot_configured":true,"active_depot_mode":"unknown","detail":"configured"}}'
            ;;
          inspect)
            printf '%s\\n' '{"api_version":1,"command":"inspect","ok":false,"appid":42,"error":{"code":"steam_running","message":"Steam is running","recoverable":true}}'
            exit 1
            ;;
          *)
            printf '%s\\n' '{"api_version":1,"command":"unknown","ok":false,"error":{"code":"invalid_command","message":"unexpected test command","recoverable":false}}'
            exit 1
            ;;
        esac
        """.write(to: executable, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: NSNumber(value: 0o755)],
            ofItemAtPath: executable.path
        )

        let client = ProcessUllageCommandClient(
            cliExecutable: executable,
            steamRoot: URL(fileURLWithPath: "/steam"),
            stateRoot: URL(fileURLWithPath: "/state")
        )
        let library = try await client.library()
        try expect(library.count == 0, "command client should decode a library response")
        let runtimes = try await client.runtimeList()
        try expect(runtimes.count == 0, "command client should decode a runtime response")
        let mutation = try await client.install(
            UllageInstallRequest(
                appID: 42,
                runtimeID: "runtime-1",
                launchParameters: UllageLaunchParameters(wineDLLOVerrides: "lsteamclient=b"),
                restartSteam: true
            )
        )
        try expect(mutation.appID == 42, "command client should decode a mutation response")
        try expect(mutation.restartRequired == false, "managed install should decode restart state")
        try expect(mutation.steamSession?.isReady == true, "managed install should decode Steam readiness")
        let repair = try await client.repair(appID: 42)
        try expect(repair.steamSession?.isReady == true, "managed repair should request a Steam session")
        let depot = try await client.setSteamDepotMode(.windows)
        try expect(depot.steam?.windowsDepotConfigured == true, "command client should decode depot mode response")

        do {
            _ = try await client.inspect(appID: 42)
            throw TestFailure(message: "structured CLI failure should throw")
        } catch let error as UllageCommandError {
            try expect(error.code == "steam_running", "structured CLI error code should be preserved")
            try expect(error.isRecoverable, "structured CLI recoverability should be preserved")
        }
    }

    private static func testLiveCommandClient(cli: URL) async throws {
        let client = ProcessUllageCommandClient(cliExecutable: cli)
        async let statusTask = client.doctor()
        async let libraryTask = client.library()
        let (status, library) = try await (statusTask, libraryTask)
        try expect(status.runtime.ready, "live CLI runtime should decode as ready")
        try expect(library.count == library.games.count, "live CLI library count should match games")

        if let rawAppID = ProcessInfo.processInfo.environment["ULLAGE_LIVE_APPID"],
           let appID = Int(rawAppID) {
            let plan = try await client.plan(appID: appID, runtimeID: nil, cloudNative: true)
            try expect(plan.plan.appID == appID, "live CLI plan AppID should round-trip")
        }
        print("UllageCoreTests: live ullagectl contract passed (\(library.count) games)")
    }

    private static func testCommandTimeout() async throws {
        let root = try FixtureDirectory()
        defer { root.cleanup() }
        let executable = root.url.appendingPathComponent("ullagectl")
        try "#!/bin/sh\nexec sleep 5\n".write(to: executable, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes(
            [.posixPermissions: NSNumber(value: 0o755)],
            ofItemAtPath: executable.path
        )

        let client = ProcessUllageCommandClient(
            cliExecutable: executable,
            commandTimeout: 0.1
        )
        do {
            _ = try await client.library()
            throw TestFailure(message: "a hung CLI should time out")
        } catch let error as UllageCommandError {
            try expect(error.code == "cli_failed", "CLI timeout should use the process error code")
            try expect(error.isRecoverable, "CLI timeout should be recoverable")
            try expect(error.localizedDescription.contains("timed out"), "CLI timeout should explain the cause")
        }
    }

    private static func expect(_ condition: @autoclosure () -> Bool, _ message: String) throws {
        guard condition() else { throw TestFailure(message: message) }
    }
}

private struct TestFailure: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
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
