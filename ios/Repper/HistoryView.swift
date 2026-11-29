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
    /// The figure while it is being corrected and not yet confirmed. nil shows what is
    /// stored: the confirmed count, or the counted one.
    @State private var draft: Int?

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
                // The figure on the left, one control on the right: - and + correct the
                // figure, the circle confirms it. The figure is the actual count once
                // one is set, the counted one until then.
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("\(shown)")
                            .font(.title2.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(colorForCount)
                        if shown != record.count {
                            Text("\(record.count) counted")
                                .font(.caption2).foregroundStyle(.secondary)
                        } else {
                            Text("counted").font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 8)
                    countControl
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var shown: Int { draft ?? record.trueReps ?? record.count }
    private var confirmed: Bool { record.trueReps != nil && draft == nil }

    /// One control in the shape of a stepper: - and + correct the figure, the check at
    /// the end confirms it, like a radio button. A correction switches the circle off
    /// again and takes back what was confirmed, so a figure is only ever stored as the
    /// true count once it has been confirmed as it stands. A correct count takes one
    /// tap on the circle, a count one off a tap on - or + and one on the circle.
    private var countControl: some View {
        HStack(spacing: 0) {
            segment(Image(systemName: "minus"), label: Text("One fewer")) { correct(by: -1) }
                .disabled(shown <= 0)
            Divider().frame(height: 18)
            segment(Image(systemName: "plus"), label: Text("One more")) { correct(by: 1) }
            Divider().frame(height: 18)
            // A check in both states, so it reads as "confirm" before it is pressed:
            // an outline in the tap colour while open, filled green once confirmed. An
            // empty grey circle said nothing to anyone who had not been told.
            segment(Image(systemName: confirmed ? "checkmark.circle.fill" : "checkmark.circle"),
                    label: confirmed ? Text("Confirmed") : Text("Confirm")) { toggleConfirmed() }
                .foregroundStyle(confirmed ? Color.green : Color.accentColor)
        }
        .background(Color(.tertiarySystemFill), in: Capsule())
    }

    private func segment(_ image: Image, label: Text,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            image
                .font(.body.weight(.medium))
                .frame(width: 46, height: 34)
                .contentShape(Rectangle())
        }
        // A button style of its own, or the list row takes the tap for itself.
        .buttonStyle(.borderless)
        .tint(.primary)
        .accessibilityLabel(label)
    }

    private func correct(by step: Int) {
        draft = max(0, shown + step)
        if record.trueReps != nil { store.setTrueReps(nil, for: record) }
    }

    private func toggleConfirmed() {
        if confirmed {
            draft = shown                       // the figure stays, the confirmation goes
            store.setTrueReps(nil, for: record)
        } else {
            store.setTrueReps(shown, for: record)
            draft = nil
        }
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

    /// Green once a confirmed count matches the counted one, orange when it does not,
    /// plain while nothing is confirmed.
    private var colorForCount: Color {
        guard confirmed, let truth = record.trueReps else { return .primary }
        return record.count == truth ? .green : .orange
    }
}
