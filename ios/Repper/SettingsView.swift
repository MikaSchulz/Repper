import SwiftUI

/// Everything that is not needed while a set is running. Keeping it off the main screen
/// leaves the counter and the plot, which are the only things worth looking at mid-set.
/// Handing data over, clearing it and the demo only matter when checking the counter,
/// so they appear with developer mode, under its switch.
struct SettingsView: View {
    @ObservedObject var session: RepSession
    /// The sheet stays open while "delete all" empties the history, and `RepSession`
    /// does not republish its store's changes — so the store is observed in its own
    /// right, or the counts here would keep showing what was deleted a moment ago.
    @ObservedObject var store: SetStore
    @Environment(\.dismiss) private var dismiss

    init(session: RepSession) {
        _session = ObservedObject(wrappedValue: session)
        _store = ObservedObject(wrappedValue: session.store)
    }

    /// Built when the sheet opens so the share button is a single tap rather than
    /// "prepare", then "share".
    @State private var archive: URL?
    @State private var building = true
    @State private var confirmingDelete = false

    var body: some View {
        NavigationStack {
            List {
                feedbackSection
                watchSection
                devSection
                if session.devMode {
                    exportSection
                    deleteSection
                    demoSection
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                archive = store.exportArchiveURL()
                building = false
            }
            // A sample holds the audio session, which ducks other apps' audio for as
            // long as it is held. The sheet closing is where that has to end.
            .onDisappear { session.endVoicePreview() }
        }
    }

    // MARK: - Feedback

    private var feedbackSection: some View {
        Section {
            Toggle("Vibration", isOn: $session.vibrateOnRep)
            Toggle("Announce count", isOn: $session.speakCount)
            if session.speakCount {
                Button("Play sample") { session.previewVoice() }
            }
        } header: {
            Text("Feedback per repetition")
        } footer: {
            Text(feedbackFooter)
        }
    }

    /// One literal, translated whole: a sentence assembled from pieces cannot be put
    /// into another language's word order.
    private var feedbackFooter: String {
        String(localized: """
            With the phone on the stack, nobody reads the counter. The announcement plays \
            even with the ringer switched off and mixes in with music that is playing. \
            Both report only once the counter has confirmed — about half a second after \
            the repetition.
            """)
    }

    // MARK: - Export

    @ViewBuilder
    private var exportSection: some View {
        Section {
            if store.records.isEmpty {
                Text("No recordings yet.").foregroundStyle(.secondary)
            } else if let archive {
                ShareLink(item: archive) {
                    Label("Share all recordings", systemImage: "square.and.arrow.up")
                }
            } else if building {
                HStack {
                    ProgressView()
                    Text("Packing the archive …").foregroundStyle(.secondary)
                }
            } else {
                Text("The archive could not be packed.").foregroundStyle(.orange)
            }
        } header: {
            Text("Export")
        } footer: {
            if store.records.isEmpty {
                Text("Recorded sets can be handed to the Mac here as a single file.")
            } else {
                // The number of sets is its own string so it can take the plural; one
                // string with two arguments can only vary by one of them.
                Text("""
                    \(setsText), \(sizeText) — a ZIP file with every raw signal and an \
                    index.json holding the count, description, taps and mode of each set. \
                    AirDrop it to the Mac.
                    """)
            }
        }
    }

    private var setsText: String {
        String(localized: "\(store.records.count) sets")
    }

    private var sizeText: String {
        ByteCountFormatter.string(fromByteCount: Int64(store.totalBytes),
                                  countStyle: .file)
    }

    // MARK: - Delete

    /// Sits under the export on purpose: the only safe order is share first, then clear.
    @ViewBuilder
    private var deleteSection: some View {
        if !store.records.isEmpty {
            Section {
                Button(role: .destructive) { confirmingDelete = true } label: {
                    Label {
                        Text("Delete all recordings")
                    } icon: {
                        // `.destructive` reddens the title but leaves the icon on the
                        // accent colour, which reads as a blue button with red text.
                        Image(systemName: "trash").foregroundStyle(.red)
                    }
                }
                .confirmationDialog("Delete all \(store.records.count) sets?",
                                    isPresented: $confirmingDelete,
                                    titleVisibility: .visible) {
                    Button("Delete permanently", role: .destructive) { deleteAll() }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("""
                        The raw signals are gone afterwards and cannot be restored. Share \
                        first, then delete.
                        """)
                }
            } header: {
                Text("Clean up")
            } footer: {
                Text("""
                    Deletes all \(store.records.count) sets and their raw signals from the \
                    device. After a test series that is one tap instead of fifty swipes in \
                    the history.
                    """)
            }
        }
    }

    /// The prepared archive points at files that are about to stop existing, so it goes
    /// with them rather than staying behind as a share button that hands over nothing.
    private func deleteAll() {
        store.deleteAll()
        archive = nil
        building = false
    }

    // MARK: - Watch

    private var watchSection: some View {
        Section {
            LabeledContent("Status", value: session.watchStatus)
            Button("Check connection") { session.refreshWatchLink() }
        } header: {
            Text("Apple Watch")
        }
    }

    // MARK: - Demo

    // MARK: - Developer mode

    private var devSection: some View {
        Section {
            Toggle("Developer mode", isOn: $session.devMode)
        } header: {
            Text("Developer mode")
        } footer: {
            Text("""
                Unlocks measurement mode: two tap areas for marking every repetition by \
                hand, plus the sampling rate and the phase durations under the counter. \
                Below, it also shows the export, deleting recordings and the demo. It is \
                there to check the counter — for training you need none of it.
                """)
        }
    }

    private var demoSection: some View {
        Section {
            Button("Play demo set") {
                dismiss()
                session.runDemo()
            }
        } header: {
            Text("Demo")
        } footer: {
            Text("""
                Plays back a recorded signal without the sensor. It deliberately starts with \
                the weight being picked up and ends on a half repetition — the published \
                method counts both.
                """)
        }
    }
}
