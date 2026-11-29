import SwiftUI

/// The last ten sets: what each algorithm counted, what actually happened, and the raw
/// signal to export. The hand-typed count is the reference the thresholds get tuned to.
struct HistoryView: View {
    @ObservedObject var store: SetStore
    /// Sharing is for handing recordings to the Mac, like the export in Settings, and
    /// shows only where that does.
    var devMode = false
    @Environment(\.dismiss) private var dismiss
    /// The set whose curve is open. Navigation goes by value from a button of its own:
    /// with the whole row as a `NavigationLink`, every tap that missed the note field,
    /// the stepper or the share button opened the editor, and the share button never
    /// received its tap at all.
    @State private var opened: SetRecord.ID?

    var body: some View {
        NavigationStack {
            Group {
                if store.records.isEmpty {
                    ContentUnavailableView("No sets yet",
                                           systemImage: "clock.arrow.circlepath",
                                           description: Text("""
                                               Recorded sets land here on their own — \
                                               even if you press Reset afterwards.
                                               """))
                } else {
                    List {
                        ForEach(store.records) { record in
                            // A wrist recording carries gravity-free acceleration and
                            // attitude; the stack pipeline would draw nonsense for it, so
                            // it gets no curve.
                            SetRow(record: record, store: store, devMode: devMode,
                                   open: record.isWrist ? nil : { opened = record.id })
                        }
                        .onDelete { indexSet in
                            indexSet.map { store.records[$0] }.forEach(store.delete)
                        }
                    }
                    .navigationDestination(item: $opened) { id in
                        if let record = store.records.first(where: { $0.id == id }) {
                            SetDetailView(record: record, store: store)
                        }
                    }
                }
            }
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
                if devMode, !store.records.isEmpty {
                    ToolbarItem(placement: .topBarLeading) {
                        ShareLink(items: store.records.flatMap { store.exportURLs(for: $0) }) {
                            Label("Export all", systemImage: "square.and.arrow.up")
                        }
                    }
                }
            }
        }
    }
}

private struct SetRow: View {
    let record: SetRecord
    @ObservedObject var store: SetStore
    let devMode: Bool
    /// Opens the set's curve; nil for a recording that has none.
    let open: (() -> Void)?
    @State private var note: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Date, chips and figures used to share one line, and on a phone none of
            // them fitted: the date broke in two, "Measurement" broke mid-word and the
            // figures ran to three lines. Now the date and the figures share the first
            // line and the chips get the second.
            HStack(alignment: .firstTextBaseline) {
                Text(record.shortDate).font(.subheadline.weight(.semibold))
                Spacer(minLength: 8)
                Text("""
                    \(record.duration.fixed(0)) s · \(record.sampleCount) samples · \
                    \(record.measuredRate.fixed(0)) Hz
                    """)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            if hasChips {
                // One line if they fit, one under the other if they do not: four
                // chips side by side are wider than a small phone.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { chips }
                    VStack(alignment: .leading, spacing: 4) { chips }
                }
            }

            // Carried over from the series label when the set was recorded, editable
            // afterwards: a mislabelled recording is worse than an unlabelled one.
            TextField(record.isMeasurement ? "How did you move? (e.g. phone flat, arm at 90°)"
                                           : "Which exercise? (e.g. Lat Pulldown 60 kg)",
                      text: $note, axis: .vertical)
                .font(.subheadline)
                .lineLimit(1...3)
                .textFieldStyle(.plain)
                .onAppear { note = record.note ?? "" }
                .onChange(of: record.note) { _, new in
                    if new ?? "" != note { note = new ?? "" }
                }
                // Saved on every keystroke, not on submit: tapping away from the field
                // is the normal way to leave it, and that must not drop the text.
                .onChange(of: note) { _, new in store.setNote(new, for: record) }
                .submitLabel(.done)

            if record.isWrist {
                Text("Raw recording with orientation — analysed on the computer, not counted here.")
                    .font(.caption2).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 8) {
                    Text("counted").font(.footnote).foregroundStyle(.secondary)
                    Text("\(record.count)")
                        .font(.title3.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(colorForCount)
                    Spacer()
                    if let open {
                        // Borderless, or the list row would take the tap for itself.
                        Button(action: open) {
                            HStack(spacing: 4) {
                                Text("Curve")
                                Image(systemName: "chevron.right")
                            }
                            .font(.subheadline)
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }

            HStack(spacing: 10) {
                Text("Actual").font(.footnote)

                // The value has to live outside the Stepper: labelsHidden() would hide it.
                Text(record.trueReps.map(String.init) ?? "—")
                    .font(.headline)
                    .monospacedDigit()
                    .frame(minWidth: 26, alignment: .leading)
                    .foregroundStyle(record.trueReps == nil ? .secondary : .primary)

                Stepper("Actual", value: Binding(
                    get: { record.trueReps ?? record.count },
                    set: { store.setTrueReps($0, for: record) }
                ), in: 0...100)
                .labelsHidden()

                Spacer()

                if devMode {
                    ShareLink(items: store.exportURLs(for: record)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var hasChips: Bool {
        record.isWrist || record.isMeasurement || !record.manualMarks.isEmpty
            || record.travelSummary != nil
    }

    @ViewBuilder
    private var chips: some View {
        if record.isWrist {
            chip(Text(record.machine.map(WristRecordingFile.displayName)
                      ?? String(localized: "Wrist")), .blue)
        }
        if record.isMeasurement {
            chip(Text("Measurement"), .orange)
        }
        if !record.manualMarks.isEmpty {
            chip(Text("\(record.manualMarks.count)× tapped"), .blue)
        }
        if let travel = record.travelSummary {
            // The distance is an estimate, so it sits here as a figure to compare
            // sets by rather than anywhere it would read as measured.
            chip(Text(verbatim: "\((travel.median * 100).fixed(0)) cm ±\(travel.spread.percent)"),
                 .green)
        }
    }

    /// At its own width: fitted to the row, "Measurement" broke mid-word.
    private func chip(_ text: Text, _ tint: Color) -> some View {
        text.font(.caption)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.25), in: Capsule())
    }

    /// Green once the count matches what was tapped in, orange when it does not.
    private var colorForCount: Color {
        guard let truth = record.trueReps else { return .primary }
        return record.count == truth ? .green : .orange
    }
}
