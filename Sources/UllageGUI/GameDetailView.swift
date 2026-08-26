import SwiftUI
import UllageCore

struct GameDetailView: View {
    @EnvironmentObject private var model: AppModel
    let game: InstalledGame

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                statusSection
                runtimeSection
                launchSection
                advancedSection
            }
            .padding(32)
            .frame(maxWidth: 760, alignment: .leading)
        }
        .navigationTitle(game.name)
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Text(game.name)
                    .font(.largeTitle.bold())
                Text("Steam AppID \(game.appID)")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                model.openSteam()
            } label: {
                Label("Open in Steam", systemImage: "arrow.up.right.square")
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var statusSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    StatusBadge(title: mappingTitle, color: mappingColor, icon: mappingIcon)
                    Spacer()
                    Text(compatibilityTitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Text(statusExplanation)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } label: {
            Label("Setup status", systemImage: "checkmark.shield")
        }
    }

    private var runtimeSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                KeyValueRow(key: "Runner profile", value: game.runnerProfile)
                KeyValueRow(key: "Prefix", value: game.prefix?.path ?? "Default per-AppID prefix")
                KeyValueRow(key: "Steam transport", value: "Preserved")
                KeyValueRow(key: "Cloud", value: "Steam native Cloud mapping")
            }
        } label: {
            Label("Runtime", systemImage: "shippingbox")
        }
    }

    private var launchSection: some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                KeyValueRow(key: "Steam launch chooser", value: "Preserved")
                KeyValueRow(key: "Default executable", value: "Detected from installed Windows depot")
                Text("Steam remains the place to choose launch options and edit ordinary game arguments. Ullage only supplies the external launch boundary.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        } label: {
            Label("Launch options", systemImage: "play.rectangle")
        }
    }

    private var advancedSection: some View {
        DisclosureGroup {
            VStack(alignment: .leading, spacing: 10) {
                KeyValueRow(key: "WINEDLLOVERRIDES", value: "lsteamclient=b")
                KeyValueRow(key: "Architecture", value: "Detected from PE executable")
                KeyValueRow(key: "Mapping state", value: mappingRawValue)
                Text("Advanced values are diagnostic and should not be needed for ordinary game setup.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 8)
        } label: {
            Label("Advanced details", systemImage: "wrench.and.screwdriver")
        }
    }

    private var mappingTitle: String {
        switch game.mapping {
        case .ready: return "Ready in Steam"
        case .needsSetup: return "Needs setup"
        case .stale: return "Needs repair"
        case .foreign: return "Changed outside Ullage"
        case .broken: return "Mapping incomplete"
        case .unavailable: return "Status unavailable"
        case .native: return "Native Mac entry"
        }
    }

    private var mappingColor: Color {
        switch game.mapping {
        case .ready: return .green
        case .needsSetup: return .orange
        case .native: return .secondary
        default: return .red
        }
    }

    private var mappingIcon: String {
        switch game.mapping {
        case .ready: return "checkmark.circle.fill"
        case .needsSetup: return "circle.dashed"
        case .native: return "macwindow"
        default: return "exclamationmark.triangle.fill"
        }
    }

    private var compatibilityTitle: String {
        switch game.compatibility {
        case .untested: return "Compatibility untested"
        case .configured: return "Runtime configured"
        case .knownIssue: return "Known compatibility issue"
        case .works: return "Previously launched"
        }
    }

    private var statusExplanation: String {
        switch game.mapping {
        case .ready: return "The Ullage mapping and generated launcher agree. This does not guarantee that the game renderer is compatible."
        case .needsSetup: return "Prepare this installed Windows game once. Ullage will preserve Steam's normal Play button and launch-option chooser."
        case .stale: return "Steam rewrote the local launch metadata. Repair requires Steam to be fully stopped."
        case .foreign: return "Another local change owns this launch entry. Review it before forcing a repair."
        case .broken: return "Generated runtime state is incomplete. Reinstall or restore the runtime configuration before playing."
        case .unavailable: return "The local Steam metadata or Ullage state could not be inspected."
        case .native: return "This native Mac entry is left untouched by Ullage."
        }
    }

    private var mappingRawValue: String { game.mapping.rawValue }
}

private struct StatusBadge: View {
    let title: String
    let color: Color
    let icon: String

    var body: some View {
        Label(title, systemImage: icon)
            .foregroundStyle(color)
            .font(.headline)
    }
}

private struct KeyValueRow: View {
    let key: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(key)
                .foregroundStyle(.secondary)
                .frame(width: 155, alignment: .leading)
            Text(value)
                .textSelection(.enabled)
            Spacer()
        }
    }
}
