import SwiftUI
import UllageCore

struct SetupSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedIDs: Set<Int> = []
    @State private var showingRestartExplanation = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Prepare Windows games")
                        .font(.title.bold())
                    Text("Ullage will make one stopped-Steam transaction for the selected games.")
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Cancel") { dismiss() }
            }

            if model.needsSetup.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 34))
                        .foregroundStyle(.green)
                    Text("Everything is set up")
                        .font(.headline)
                    Text("No installed Windows games need a mapping right now.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(model.needsSetup) { game in
                        Button {
                            toggle(game.appID)
                        } label: {
                            HStack {
                                Image(systemName: selectedIDs.contains(game.appID) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(selectedIDs.contains(game.appID) ? .blue : .secondary)
                                VStack(alignment: .leading) {
                                    Text(game.name)
                                    Text(game.mapping.rawValue.capitalized)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text("Restart required")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(minHeight: 180)

                HStack {
                    Button("Select all") { selectedIDs = Set(model.needsSetup.map(\.appID)) }
                        .buttonStyle(.link)
                    Spacer()
                    Button {
                        showingRestartExplanation = true
                    } label: {
                        Label("Prepare selected (\(selectedIDs.count))", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(selectedIDs.isEmpty)
                }
            }
        }
        .padding(24)
        .frame(width: 620, height: 430)
        .alert("Steam restart required", isPresented: $showingRestartExplanation) {
            Button("Continue") {
                model.lastAction = "Setup queued for the next safe Steam restart."
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Ullage will ask Steam to quit gracefully, apply the mappings while it is stopped, relaunch it in Windows depot mode, and verify the session. It will not force-kill Steam.")
        }
        .onAppear {
            selectedIDs = Set(model.needsSetup.map(\.appID))
        }
    }

    private func toggle(_ appID: Int) {
        if selectedIDs.contains(appID) { selectedIDs.remove(appID) }
        else { selectedIDs.insert(appID) }
    }
}
