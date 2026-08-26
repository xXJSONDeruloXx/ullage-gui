import Foundation

public protocol SteamLifecycleControlling: Sendable {
    func requestQuit() async throws
    func waitUntilStopped(timeout: Duration) async -> Bool
    func launchWindowsMode() async throws
}

public struct NoopSteamLifecycleController: SteamLifecycleControlling {
    public init() {}
    public func requestQuit() async throws {}
    public func waitUntilStopped(timeout: Duration) async -> Bool { true }
    public func launchWindowsMode() async throws {}
}

public actor SetupCoordinator {
    public private(set) var step: SetupStep = .inspect

    private let ullage: any UllageClient
    private let steam: any SteamLifecycleControlling

    public init(
        ullage: any UllageClient = NoopUllageClient(),
        steam: any SteamLifecycleControlling = NoopSteamLifecycleController()
    ) {
        self.ullage = ullage
        self.steam = steam
    }

    public func apply(
        plan: SetupPlan,
        configurations: [Int: GameConfiguration],
        steamRoot: URL,
        stateRoot: URL
    ) async throws {
        step = .stopSteam
        try await steam.requestQuit()
        guard await steam.waitUntilStopped(timeout: .seconds(20)) else {
            throw SetupError.steamStillRunning
        }

        step = .applyMappings
        for game in plan.games {
            try await ullage.prepare(
                game: game,
                configuration: configurations[game.appID] ?? GameConfiguration(),
                steamRoot: steamRoot,
                stateRoot: stateRoot
            )
        }

        step = .launchSteam
        try await steam.launchWindowsMode()
        step = .verify
        step = .complete
    }
}
