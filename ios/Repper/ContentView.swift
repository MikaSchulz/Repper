import SwiftUI

struct ContentView: View {
    @StateObject private var session = RepSession()
    @State private var showHistory = false
    @State private var showSettings = false
    @State private var showLabelEditor = false
    @State private var labelDraft = ""
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { geo in
            // Landscape is not the same screen turned sideways: a portrait stack has
            // 390 points of height there and everything in it collapses. The counter
            // and the controls go to a narrow column on the left, leaving the full
            // height to the plot and the tap zones, which are what a set is read from.
            Group {
                if geo.size.width > geo.size.height {
                    landscapeLayout
                } else {
                    portraitLayout
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showHistory) { HistoryView(store: session.store) }
        .sheet(isPresented: $showSettings) { SettingsView(session: session) }
        .alert(session.isMeasuring ? Text("Test series") : Text("Exercise"),
               isPresented: $showLabelEditor) {
            TextField(session.isMeasuring ? "e.g. phone flat on the stack, slow"
                                          : "e.g. Lat Pulldown 60 kg",
                      text: $labelDraft)
            Button("Save") { session.activeLabel = labelDraft }
            Button("Clear", role: .destructive) { session.activeLabel = "" }
            Button("Cancel", role: .cancel) { }
        } message: {
            // One literal per message, not pieces joined with `+`: a concatenation is a
            // plain String, and Text shows a String as it is, untranslated.
            session.isMeasuring
                ? Text("""
                    Stamped onto every set until you change it. Describe how the phone \
                    lies and how you move.
                    """)
                : Text("""
                    Stamped onto every set until you change it. The exercise and the \
                    weight are enough to place the set in your training later.
                    """)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { session.refreshWatchLink() }
        }
    }


    // MARK: - Layouts

    private var portraitLayout: some View {
        VStack(spacing: 10) {
            // Only in developer mode. Measurement mode is for marking repetitions by
            // hand to check the counter; a switch nobody can interpret is one that gets
            // hit by accident mid-set.
            if session.devMode { modePicker }

            // Measurement mode only: the upper zone marks the top of a repetition, the
            // lower one the bottom where the load is lowest and the next begins. Two taps
            // bracket a repetition, which is what makes the count checkable at all.
            // Training mode drops both -- with the phone on the stack they cannot be
            // reached anyway, and the plot gets the room.
            VStack(spacing: 10) {
                counter
                plotWithZones
            }

            if let message = session.message {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            statsRow(compact: false)
            seriesStrip
            secondaryControls
            startButton
        }
    }

    private var landscapeLayout: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 8) {
                if session.devMode { modePicker }
                counterView(size: 62)
                statsRow(compact: true)
                // Both modes carry a label -- the exercise in training, the series in
                // measurement -- and landscape was still hiding it in training.
                seriesStrip
                Spacer(minLength: 0)
                secondaryControlsStacked
                startButton(titleSize: 26, padding: 18)
            }
            .frame(width: 208)

            plotWithZones
        }
    }

    /// The curve across the whole area, with the two tap zones as its halves.
    ///
    /// They used to be stacked: the curve lived in the upper view and the lower one was
    /// an empty orange strip. Half the height showed nothing, and the half that did was
    /// the half a repetition only spends going up.
    private var plotWithZones: some View {
        VelocityPlot(values: session.velocity, peaks: session.peaks,
                     manualMarks: session.manualMarkIndices,
                     manualBottoms: session.manualBottomIndices)
            .frame(maxHeight: .infinity)
            .overlay(alignment: .topTrailing) { markBadge }
            .overlay {
                if session.isMeasuring {
                    VStack(spacing: 0) {
                        tapZone("TOP", "arrow.up.to.line", .blue, .bottom) {
                            session.mark(.top)
                        }
                        tapZone("BOTTOM", "arrow.down.to.line", .orange, .top) {
                            session.mark(.bottom)
                        }
                    }
                }
            }
    }

    private func tapZone(_ title: LocalizedStringKey, _ symbol: String, _ tint: Color,
                         _ edge: Alignment, _ action: @escaping () -> Void) -> some View {
        Rectangle()
            .fill(tint.opacity(session.isRunning ? 0.10 : 0.04))
            .overlay(alignment: edge) {
                zoneLabel(title, symbol, tint).padding(.vertical, 6)
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
    }

    // MARK: - Count

    private var counter: some View { counterView(size: 96) }

    private func counterView(size: CGFloat) -> some View {
        VStack(spacing: 0) {
            if let seconds = session.countdown {
                Text("\(seconds)")
                    .font(.system(size: size, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.orange)
                Text("STARTING IN").font(.caption2).tracking(2).foregroundStyle(.secondary)
            } else {
                // No live phase label under the count: whether this moment is the way
                // up or the way down is something the lifter knows better than the
                // phone does. What is worth knowing about the phases is how long each
                // one took, and that is in the stats row as con / ecc.
                Text("\(session.count)")
                    .font(.system(size: size, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }
        }
    }

    /// Names the upper tap zone. The boundary between the two has to be readable at a
    /// glance mid-set, without looking properly.
    private var zoneHint: some View {
        zoneLabel("TOP", "arrow.up.to.line", .blue)
            .padding(.bottom, 6)
    }

    private func zoneLabel(_ title: LocalizedStringKey, _ symbol: String,
                           _ tint: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
            Text(title).tracking(3)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(session.isRunning ? tint : Color.secondary.opacity(0.45))
    }

    /// Shows how many taps went in, and takes the last one back after a mis-tap.
    @ViewBuilder
    private var markBadge: some View {
        // Measurement only. Without the tap zones there is nothing that could produce a
        // mark, so in training this was two counters stuck at zero for the whole set.
        if session.isMeasuring,
           session.isRunning || !session.manualMarks.isEmpty
            || !session.manualBottoms.isEmpty {
            HStack(spacing: 6) {
                if !session.manualMarks.isEmpty || !session.manualBottoms.isEmpty {
                    Button {
                        session.undoMark()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.caption)
                            .padding(6)
                            .background(Color.white.opacity(0.12))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                Text("\(session.manualMarks.count) top")
                    .font(.caption2).monospacedDigit()
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Color.blue.opacity(0.25))
                    .clipShape(Capsule())
                Text("\(session.manualBottoms.count) bottom")
                    .font(.caption2).monospacedDigit()
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Color.orange.opacity(0.25))
                    .clipShape(Capsule())
            }
            .padding(8)
        }
    }

    // MARK: - Variant picker

    // MARK: - Stats

    /// Four figures. In the 208 pt landscape column they do not fit on one line --
    /// 49 points each leaves no room for a number with a word under it -- so there they
    /// go two by two.
    private func statsRow(compact: Bool) -> some View {
        Group {
            if !session.isMeasuring {
                // Training shows what a set is: how long it took and how far the load
                // moved. The sampling rate and the phase durations exist to judge the
                // detector, so they appear with the mode that exists for judging it.
                HStack(spacing: 12) { durationItem; travelItem }
            } else if compact {
                VStack(spacing: 4) {
                    HStack(spacing: 12) { rateItem; durationItem }
                    HStack(spacing: 12) { travelItem; phaseItem }
                }
            } else {
                HStack(spacing: 12) { rateItem; durationItem; travelItem; phaseItem }
            }
        }
        .font(.caption2)
    }

    private var rateItem: some View {
        statItem(session.measuredRate > 0
                 ? "\(session.measuredRate.fixed(0)) Hz" : "—", String(localized: "Rate"))
    }

    private var durationItem: some View {
        statItem("\(session.duration.fixed(0)) s", String(localized: "Duration"))
    }

    private var travelItem: some View { statItem(travelText, travelLabel) }

    private var phaseItem: some View { statItem(phaseText, String(localized: "con / ecc")) }

    private var travelText: String {
        guard let m = session.medianTravel else { return "—" }
        return "\((m * 100).fixed(0)) cm"
    }

    /// The spread rides on the label line rather than taking a column of its own: on
    /// its own a percentage says nothing, next to the distance it says whether the set
    /// held its range or shortened as it went.
    private var travelLabel: String {
        guard let spread = session.travelSpread else { return String(localized: "Travel") }
        return String(localized: "Travel ±\(spread.percent)")
    }

    /// Both arguments arrive translated and formatted, so they are shown as they are.
    private func statItem(_ value: String, _ label: String) -> some View {
        VStack(spacing: 1) {
            Text(value).monospacedDigit().foregroundStyle(.primary)
            Text(label).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var phaseText: String {
        guard let c = session.medianCon, let e = session.medianEcc else { return "—" }
        return "\(c.fixed(1)) / \(e.fixed(1))"
    }

    // MARK: - Controls

    private var secondaryControls: some View {
        HStack(spacing: 6) { timerButton; historyButton; resetButton; moreButton }
    }

    /// Two rows in the narrow landscape column: four across 200 points leaves 46 each,
    /// which is not enough for a word and a number under it.
    private var secondaryControlsStacked: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) { timerButton; historyButton }
            HStack(spacing: 6) { resetButton; moreButton }
        }
    }

    private var timerButton: some View {
        smallButton("Timer", session.startDelay == 0
                    ? String(localized: "off", comment: "Start timer: no delay")
                    : "\(session.startDelay)s") {
            session.startDelay = nextDelay(after: session.startDelay)
        }
    }
    private var historyButton: some View {
        smallButton("History", "\(session.store.records.count)") { showHistory = true }
    }
    private var resetButton: some View { smallButton("Reset", nil) { session.reset() } }
    private var moreButton: some View { smallButton("More", nil) { showSettings = true } }

    /// Training counts and nothing else. Measurement adds the tap zones and marks the
    /// set as reference data in the history. Both modes carry a label.
    private var modePicker: some View {
        Picker("Mode", selection: $session.isMeasuring) {
            Text("Training").tag(false)
            Text("Measurement").tag(true)
        }
        .pickerStyle(.segmented)
        .disabled(session.isRunning || session.countdown != nil)
    }

    /// What gets stamped onto the next recorded set. Sits above the Start button so it
    /// is read right before a set, which is the moment a stale label would do damage.
    ///
    /// In training it names the exercise, in measurement the series: in both cases it is
    /// the one thing that lets a stored set be placed afterwards, and a set of squats is
    /// no easier to recognise from its raw signal than a test run is.
    private var seriesStrip: some View {
        Button {
            labelDraft = session.activeLabel
            showLabelEditor = true
        } label: {
            HStack(spacing: 6) {
                Image(systemName: session.activeLabel.isEmpty
                      ? "tag" : "tag.fill")
                    .font(.caption2)
                Text(session.activeLabel.isEmpty
                     ? (session.isMeasuring ? String(localized: "Name the test series")
                                            : String(localized: "Name the exercise"))
                     : session.activeLabel)
                    .font(.caption)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "pencil").font(.caption2)
            }
            .foregroundStyle(session.activeLabel.isEmpty ? Color.secondary : Color.orange)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(Color.white.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private func nextDelay(after value: Int) -> Int {
        let steps = [0, 3, 5, 10, 15]
        let i = steps.firstIndex(of: value) ?? 0
        return steps[(i + 1) % steps.count]
    }

    private func smallButton(_ title: LocalizedStringKey, _ detail: String?,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) { controlLabel(title, detail) }.buttonStyle(.plain)
    }

    private func controlLabel(_ title: LocalizedStringKey, _ detail: String?) -> some View {
        VStack(spacing: 1) {
            Text(title).font(.caption2)
            if let detail { Text(detail).font(.caption2).foregroundStyle(.secondary) }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    /// The one control that has to be hit while lying on a bench: full width, thumb-sized.
    private var startButton: some View { startButton(titleSize: 30, padding: 26) }

    private func startButton(titleSize: CGFloat, padding: CGFloat) -> some View {
        Button {
            if session.isRunning || session.countdown != nil {
                session.stop()
            } else {
                session.start()
            }
        } label: {
            Text(startTitle)
                .font(.system(size: titleSize, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity)
                .padding(.vertical, padding)
                .background(startColor)
                .foregroundStyle(session.isRunning || session.countdown != nil
                                 ? Color.white : Color.black)
                .clipShape(RoundedRectangle(cornerRadius: 20))
        }
        .buttonStyle(.plain)
    }

    private var startTitle: String {
        if session.countdown != nil { return String(localized: "Cancel") }
        if session.isRunning { return String(localized: "Stop") }
        return session.startDelay > 0 ? String(localized: "Start · \(session.startDelay)s")
                                      : String(localized: "Start")
    }

    private var startColor: Color {
        if session.countdown != nil { return .orange }
        return session.isRunning ? Color.red.opacity(0.85) : .green
    }
}

/// Live velocity trace of the selected algorithm, with the repetitions it counted marked.
struct VelocityPlot: View {
    let values: [Double]
    let peaks: [Int]
    var manualMarks: [Int] = []
    var manualBottoms: [Int] = []

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            // Scaled symmetrically about zero, so the middle of the plot is standing
            // still and the two halves mean up and down -- which is what the two tap
            // zones over it mean. Scaling to min...max instead let the zero line sit
            // wherever the data put it, and move as the set went on.
            let peak = max(values.map(abs).max() ?? 1, 0.0001)
            let x = { (i: Int) in Double(i) / Double(max(values.count - 1, 1)) * w }
            let y = { (v: Double) in h / 2 - v / peak * (h / 2 - 6) }

            ZStack {
                RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.04))

                if values.count > 1 {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: y(0)))
                        p.addLine(to: CGPoint(x: w, y: y(0)))
                    }
                    .stroke(Color.white.opacity(0.15), lineWidth: 1)

                    Path { p in
                        p.move(to: CGPoint(x: x(0), y: y(values[0])))
                        for i in 1..<values.count {
                            p.addLine(to: CGPoint(x: x(i), y: y(values[i])))
                        }
                    }
                    .stroke(Color.green, lineWidth: 2)

                    ForEach(peaks.filter { $0 < values.count }, id: \.self) { i in
                        Circle().fill(Color.red).frame(width: 7, height: 7)
                            .position(x: x(i), y: y(values[i]))
                    }

                    // taps, on their own lines: tops just under the curve's own peaks,
                    // bottoms along the lower edge — the same order as the movement
                    ForEach(manualMarks.filter { $0 < values.count }, id: \.self) { i in
                        Rectangle().fill(Color.blue)
                            .frame(width: 2, height: 14)
                            .position(x: x(i), y: 10)
                    }
                    ForEach(manualBottoms.filter { $0 < values.count }, id: \.self) { i in
                        Rectangle().fill(Color.orange)
                            .frame(width: 2, height: 14)
                            .position(x: x(i), y: h - 8)
                    }
                }
            }
        }
    }
}

#Preview {
    ContentView()
}
