import Foundation

public struct SteamLibraryScanner: Sendable {
    public init() {}

    public func scan(steamRoot: URL, stateRoot: URL? = nil) -> [InstalledGame] {
        let libraryRoots = libraryRoots(steamRoot: steamRoot)
        let stateReader = UllageStateReader()
        var gamesByID: [Int: InstalledGame] = [:]

        for libraryRoot in libraryRoots {
            let steamApps = libraryRoot.appendingPathComponent("steamapps", isDirectory: true)
            guard let entries = try? FileManager.default.contentsOfDirectory(
                at: steamApps,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }

            for manifest in entries where manifest.lastPathComponent.hasPrefix("appmanifest_") && manifest.pathExtension == "acf" {
                guard var game = parseManifest(manifest, libraryRoot: libraryRoot) else { continue }
                if let stateRoot {
                    game.mapping = stateReader.mappingStatus(appID: game.appID, stateRoot: stateRoot)
                }
                gamesByID[game.appID] = game
            }
        }

        return gamesByID.values.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    public func parseManifest(_ url: URL, libraryRoot: URL? = nil) -> InstalledGame? {
        guard let contents = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        guard
            let appID = Int(Self.value(for: "appid", in: contents) ?? ""),
            appID > 0,
            let name = Self.value(for: "name", in: contents),
            let installDirName = Self.value(for: "installdir", in: contents)
        else {
            return nil
        }

        let stateFlags = Int(Self.value(for: "StateFlags", in: contents) ?? "0") ?? 0
        guard stateFlags & 4 == 4 else { return nil }

        let root = libraryRoot ?? url.deletingLastPathComponent().deletingLastPathComponent()
        let installDirectory = root
            .appendingPathComponent("steamapps", isDirectory: true)
            .appendingPathComponent("common", isDirectory: true)
            .appendingPathComponent(installDirName, isDirectory: true)

        return InstalledGame(
            appID: appID,
            name: name,
            installDirectory: installDirectory
        )
    }

    public static func value(for key: String, in contents: String) -> String? {
        let escapedKey = NSRegularExpression.escapedPattern(for: key)
        let pattern = "\\\"\(escapedKey)\\\"\\s+\\\"((?:\\\\.|[^\\\"])*)\\\""
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(contents.startIndex..<contents.endIndex, in: contents)
        guard let match = regex.firstMatch(in: contents, range: range), match.numberOfRanges > 1,
              let valueRange = Range(match.range(at: 1), in: contents) else {
            return nil
        }
        return String(contents[valueRange])
    }

    private func libraryRoots(steamRoot: URL) -> [URL] {
        var roots = [steamRoot]
        let libraryFile = steamRoot
            .appendingPathComponent("steamapps", isDirectory: true)
            .appendingPathComponent("libraryfolders.vdf")

        if let contents = try? String(contentsOf: libraryFile, encoding: .utf8) {
            let pathPattern = "\\\"path\\\"\\s+\\\"((?:\\\\.|[^\\\"])*)\\\""
            if let regex = try? NSRegularExpression(pattern: pathPattern) {
                let range = NSRange(contents.startIndex..<contents.endIndex, in: contents)
                for match in regex.matches(in: contents, range: range) {
                    guard let valueRange = Range(match.range(at: 1), in: contents) else { continue }
                    let path = String(contents[valueRange]).replacingOccurrences(of: "\\\\", with: "\\")
                    roots.append(URL(fileURLWithPath: path))
                }
            }
        }

        var seen = Set<String>()
        return roots.filter { seen.insert($0.standardizedFileURL.path).inserted }
    }
}
