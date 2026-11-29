import SwiftUI

/// The last ten sets: what each algorithm counted, what actually happened, and the raw
/// signal to export. The hand-typed count is the reference the thresholds get tuned to.
struct HistoryView: View {
    @ObservedObject var store: SetStore
    @Environment(\.dismiss) private var dismiss
    /// The set open in the editor. Navigation goes by value from a button of its own:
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
                            SetRow(record: record, store: store,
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
                if !store.records.isEmpty {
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
    /// Opens the set in the editor; nil for a recording that has none.
    let open: (() -> Void)?
    @State private var note: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // What the set was comes first, because that is what tells sets apart, with
            // the two actions at the top right where they line up from row to row.
            HStack(alignment: .firstTextBaseline, spacing: 14) {
                // Carried over from the series label when the set was recorded, editable
                // afterwards: a mislabelled recording is worse than an unlabelled one.
                TextField(record.isMeasurement ? "How did you move? (e.g. phone flat, arm at 90°)"
                                               : "Which exercise? (e.g. Lat Pulldown 60 kg)",
                          text: $note, axis: .vertical)
                    .font(.headline)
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
                // Every control in a row carries a button style of its own: without one
                // the list row takes the tap for itself. Borderless, so no grey frames.
                if let open {
                    Button(action: open) {
                        Image(systemName: "pencil")
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text("Edit"))
                }
                ShareLink(items: store.exportURLs(for: record)) {
                    Image(systemName: "square.and.arrow.up")
                }
                .buttonStyle(.borderless)
            }
            .font(.body)

            Text(verbatim: "\(record.shortDate) · \(record.duration.fixed(0)) s")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(1)

            if hasChips {
                // One line if they fit, one under the other if they do not: four
                // chips side by side are wider than a small phone.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { chips }
                    VStack(alignment: .leading, spacing: 4) { chips }
                }
            }

            if record.isWrist {
                Text("Raw recording with orientation — analysed on the computer, not counted here.")
                    .font(.caption2).foregroundStyle(.secondary)
            } else {
                // The figure and the two corrections on the left, the verdict alone on
                // the right. The figure is the actual count once one is set, and the
                // counted one until then.
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("\(record.trueReps ?? record.count)")
                            .font(.title2.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(colorForCount)
                        if let truth = record.trueReps, truth != record.count {
                            Text("\(record.count) counted")
                                .font(.caption2).foregroundStyle(.secondary)
                        } else {
                            Text("counted").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    // One width for every row, so the corrections line up down the list.
                    .frame(minWidth: 76, alignment: .leading)
                    adjustButtons
                    Spacer(minLength: 8)
                    confirmToggle
                }
            }
        }
        .padding(.vertical, 4)
    }

    /// Whether the count is settled. One tap confirms the counted number; tapping the
    /// green "Confirmed" takes it back to unknown. A correction with the buttons on the
    /// left is a confirmation too, since it says what the count really was.
    ///
    /// Blue asks, green answers: a filled green button for the question looked as if it
    /// had already been pressed.
    @ViewBuilder
    private var confirmToggle: some View {
        if record.trueReps == nil {
            Button {
                store.setTrueReps(record.count, for: record)
            } label: {
                iconText("checkmark", Text("Confirm")).fontWeight(.semibold)
            }
            .buttonStyle(.borderless)
        } else {
            Button {
                store.setTrueReps(nil, for: record)
            } label: {
                iconText("checkmark.circle.fill", Text("Confirmed"))
                    .foregroundStyle(.green)
            }
            .buttonStyle(.borderless)
        }
    }

    /// One repetition fewer or more, starting from the counted number, so the first press
    /// already stores a correction. Two plain symbols rather than a `Stepper`, whose grey
    /// block crowded everything beside it.
    private var adjustButtons: some View {
        HStack(spacing: 14) {
            Button { adjust(by: -1) } label: { Image(systemName: "minus.circle") }
                .buttonStyle(.borderless)
                .disabled((record.trueReps ?? record.count) <= 0)
                .accessibilityLabel(Text("One fewer"))
            Button { adjust(by: 1) } label: { Image(systemName: "plus.circle") }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text("One more"))
        }
        .font(.title3)
    }

    private func adjust(by step: Int) {
        store.setTrueReps(max(0, (record.trueReps ?? record.count) + step), for: record)
    }

    /// A symbol and a word kept close and on one line. `Label` in a bordered button set
    /// them a wide gap apart and let the word break.
    private func iconText(_ symbol: String, _ text: Text) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
            text
        }
        .lineLimit(1)
        .fixedSize()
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
