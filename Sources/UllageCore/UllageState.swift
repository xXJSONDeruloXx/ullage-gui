import Foundation

public struct UllageStateReader: Sendable {
    public init() {}

    public func mappingStatus(appID: Int, stateRoot: URL) -> MappingStatus {
        let configDirectory = stateRoot.appendingPathComponent("config/games", isDirectory: true)
        let stateFile = configDirectory.appendingPathComponent("\(appID).launch.json")
        let configFile = configDirectory.appendingPathComponent("\(appID).conf")

        guard let data = try? Data(contentsOf: stateFile),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let recordedAppID = object["appid"] as? Int,
              recordedAppID == appID else {
            return .needsSetup
        }

        guard FileManager.default.fileExists(atPath: configFile.path) else {
            return .broken
        }

        let launcherPaths = launchers(from: object, appID: appID, stateRoot: stateRoot)
        guard !launcherPaths.isEmpty else { return .broken }
        guard launcherPaths.allSatisfy(isUsableLauncher) else { return .broken }
        return .ready
    }

    private func launchers(from object: [String: Any], appID: Int, stateRoot: URL) -> [URL] {
        if let entries = object["entries"] as? [[String: Any]] {
            return entries.compactMap { entry in
                guard let rawPath = entry["launcher"] as? String else { return nil }
                return URL(fileURLWithPath: rawPath).standardizedFileURL
            }
        }

        let defaultPath = stateRoot
            .appendingPathComponent("launchers", isDirectory: true)
            .appendingPathComponent("\(appID).sh")
        return [defaultPath]
    }

    private func isUsableLauncher(_ url: URL) -> Bool {
        guard let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]) else {
            return false
        }
        return values.isRegularFile == true && values.isSymbolicLink != true
    }
}
