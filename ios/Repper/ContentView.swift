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
            .padding(.horizontal, 16)
            .padding(.bottom, 6)
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showHistory) {
            HistoryView(store: session.store, devMode: session.devMode)
        }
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
        VStack(spacing: 12) {
            topBar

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

            statsRow(compact: false)
            seriesStrip
            startRow(height: 84, titleSize: 30)
        }
    }

    private var landscapeLayout: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 6) {
                if session.devMode { modePicker }
                // Every point of this column's 370 is spoken for in measurement mode,
                // so the count shares its row with the three buttons instead of each
                // taking one of their own.
                HStack(spacing: 8) {
                    counterView(size: 62)
                    Spacer(minLength: 0)
                    historyButton
                    resetButton
                    settingsButton
                }
                statsRow(compact: true)
                // Both modes carry a label -- the exercise in training, the series in
                // measurement -- and landscape was still hiding it in training.
                seriesStrip
                Spacer(minLength: 0)
                startRow(height: 56, titleSize: 24)
            }
            .frame(width: 236)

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
            .overlay { emptyHint }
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
            // Over the tap zones, not under them: a later overlay lies on top, and with
            // the badge first the undo button was drawn under the upper zone, which
            // took its taps -- undo added a top mark instead of taking one back.
            .overlay(alignment: .topTrailing) { markBadge }
            .overlay(alignment: .bottom) { messageBanner }
    }

    /// Before the first set the plot was a black rectangle over half the screen, with
    /// nothing to say what goes in it or what to do. Training only: in measurement the
    /// tap zones' labels already sit there.
    @ViewBuilder
    private var emptyHint: some View {
        if session.velocity.isEmpty, !session.isMeasuring, session.countdown == nil {
            VStack(spacing: 12) {
                Image(systemName: "iphone.gen3").font(.system(size: 34))
                Text("Put the phone on the weight stack, then press Start.")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(.secondary)
            .padding(32)
        }
    }

    /// Inside the plot rather than a line of its own above the figures: that line came
    /// and went with the message and moved everything under it, and landscape had no
    /// room for it at all and dropped messages without a word. Taps go through it to
    /// the lower zone.
    @ViewBuilder
    private var messageBanner: some View {
        if let message = session.message {
            Text(message)
                .font(.footnote)
                .foregroundStyle(.orange)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.black.opacity(0.75),
                            in: RoundedRectangle(cornerRadius: Style.radius))
                .padding(10)
                .allowsHitTesting(false)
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

    /// The figure the whole screen exists for, read from a bench a metre away: half as
    /// large again as it was, with the room taken from the plot.
    private var counter: some View { counterView(size: 140) }

    /// One text for both the countdown and the count, so the plot below does not jump
    /// when one turns into the other: the countdown's caption used to be a second line
    /// that came and went. Digits roll rather than swap, which is what makes a change
    /// visible from the corner of an eye.
    ///
    /// No live phase label under the count: whether this moment is the way up or the
    /// way down is something the lifter knows better than the phone does.
    private func counterView(size: CGFloat) -> some View {
        let value = session.countdown ?? session.count
        return Text("\(value)")
            .font(.system(size: size, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(session.countdown == nil ? Color.primary : Color.orange)
            .contentTransition(.numericText(countsDown: session.countdown != nil))
            .animation(.snappy, value: value)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            // Above the digits, in the room the font leaves there, so it reads "starting
            // in 4"; fixed size, or it wraps at the width of a single digit.
            .overlay(alignment: .top) {
                if session.countdown != nil {
                    Text("STARTING IN").font(.caption).tracking(2)
                        .foregroundStyle(.secondary)
                        .fixedSize()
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
                    // A mis-tap is taken back mid-set, between two repetitions: the
                    // button gets a full touch target, not the 24 points it had.
                    Button {
                        session.undoMark()
                    } label: {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.body.weight(.semibold))
                            .frame(width: Style.button, height: Style.button)
                            .background(Color.white.opacity(0.14), in: Circle())
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                Text("\(session.manualMarks.count) top")
                    .font(.caption).monospacedDigit()
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Color.blue.opacity(0.25))
                    .clipShape(Capsule())
                Text("\(session.manualBottoms.count) bottom")
                    .font(.caption).monospacedDigit()
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Color.orange.opacity(0.25))
                    .clipShape(Capsule())
            }
            .padding(8)
        }
    }

    // MARK: - Variant picker

    // MARK: - Stats

    /// Four figures. In the 236 pt landscape column they do not fit on one line --
    /// 53 points each leaves no room for a number with a word under it -- so there they
    /// go two by two.
    private func statsRow(compact: Bool) -> some View {
        Group {
            if !session.isMeasuring {
                // Training shows what a set is: how long it took and how far the load
                // moved. The sampling rate and the phase durations exist to judge the
                // detector, so they appear with the mode that exists for judging it.
                HStack(spacing: 8) { durationItem; travelItem }
            } else if compact {
                VStack(spacing: 8) {
                    HStack(spacing: 8) { rateItem; durationItem }
                    HStack(spacing: 8) { travelItem; phaseItem }
                }
            } else {
                HStack(spacing: 8) { rateItem; durationItem; travelItem; phaseItem }
            }
        }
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
    ///
    /// A tile each, the figure large and the name small under it. They were one
    /// 11-point line each, the figure no larger than its name, floating between the
    /// plot and the label strip with nothing to say where one ended.
    private func statItem(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .monospacedDigit()
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(Style.fill, in: RoundedRectangle(cornerRadius: Style.radius))
    }

    private var phaseText: String {
        guard let c = session.medianCon, let e = session.medianEcc else { return "—" }
        return "\(c.fixed(1)) / \(e.fixed(1))"
    }

    // MARK: - Controls

    /// History on the left, Reset and Settings on the right: what a set does not need
    /// while it runs goes to the top corners, where every iOS screen keeps it. These were
    /// a row of four over Start, in 11-point type and in two heights, because two of
    /// them carried a second line and two did not.
    ///
    /// History no longer shows how many sets it holds: that number is read in the
    /// history, and without it the three buttons are one shape and one size.
    private var topBar: some View {
        HStack(spacing: 8) {
            historyButton
            Spacer()
            resetButton
            settingsButton
        }
    }

    private var historyButton: some View {
        iconButton("list.bullet", "History") { showHistory = true }
    }

    private var resetButton: some View {
        iconButton("arrow.counterclockwise", "Reset") { session.reset() }
    }

    private var settingsButton: some View {
        iconButton("gearshape", "Settings") { showSettings = true }
    }

    private func iconButton(_ symbol: String, _ title: LocalizedStringKey,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: Style.button, height: Style.button)
                .background(Style.fill, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
    }

    /// The timer sits beside Start, at Start's height: it is set in the moment before a
    /// set, with the same hand, and as a small chip four controls away it was the one
    /// that was hardest to hit. Orange while armed, like the countdown it starts.
    private func startRow(height: CGFloat, titleSize: CGFloat) -> some View {
        HStack(spacing: 8) {
            timerButton(height: height)
            startButton(titleSize: titleSize, height: height)
        }
    }

    private func timerButton(height: CGFloat) -> some View {
        let armed = session.startDelay > 0
        return Button {
            session.startDelay = nextDelay(after: session.startDelay)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: "timer").font(.title2)
                Text(armed ? "\(session.startDelay) s"
                           : String(localized: "off", comment: "Start timer: no delay"))
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
            }
            .foregroundStyle(armed ? Color.orange : Color.primary)
            .frame(width: height * 1.1, height: height)
            .background(armed ? Color.orange.opacity(0.18) : Style.fill,
                        in: RoundedRectangle(cornerRadius: Style.radius))
            .contentShape(RoundedRectangle(cornerRadius: Style.radius))
        }
        .buttonStyle(.plain)
        .disabled(session.isRunning || session.countdown != nil)
        .accessibilityLabel(Text("Timer"))
    }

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
                Text(session.activeLabel.isEmpty
                     ? (session.isMeasuring ? String(localized: "Name the test series")
                                            : String(localized: "Name the exercise"))
                     : session.activeLabel)
                    .lineLimit(1)
                Spacer(minLength: 0)
                Image(systemName: "pencil")
            }
            .font(.subheadline)
            .foregroundStyle(session.activeLabel.isEmpty ? Color.secondary : Color.orange)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: Style.button)
            .background(Style.fill, in: RoundedRectangle(cornerRadius: Style.radius))
            .contentShape(RoundedRectangle(cornerRadius: Style.radius))
        }
        .buttonStyle(.plain)
    }

    private func nextDelay(after value: Int) -> Int {
        let steps = [0, 3, 5, 10, 15]
        let i = steps.firstIndex(of: value) ?? 0
        return steps[(i + 1) % steps.count]
    }

    /// The one control that has to be hit while lying on a bench: the widest on the
    /// screen, thumb-sized.
    private func startButton(titleSize: CGFloat, height: CGFloat) -> some View {
        Button {
            if session.isRunning || session.countdown != nil {
                session.stop()
            } else {
                session.start()
            }
        } label: {
            Text(startTitle)
                .font(.system(size: titleSize, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity, minHeight: height)
                .background(startColor, in: RoundedRectangle(cornerRadius: Style.radius))
                .foregroundStyle(session.isRunning || session.countdown != nil
                                 ? Color.white : Color.black)
                .contentShape(RoundedRectangle(cornerRadius: Style.radius))
        }
        .buttonStyle(.plain)
    }

    /// No delay in the title any more: the timer beside it shows it.
    private var startTitle: String {
        if session.countdown != nil { return String(localized: "Cancel") }
        if session.isRunning { return String(localized: "Stop") }
        return String(localized: "Start")
    }

    private var startColor: Color {
        if session.countdown != nil { return .orange }
        return session.isRunning ? Color.red.opacity(0.85) : .green
    }
}

/// One look for every control on the main screen. Each used to pick its own fill, its
/// own corners and its own size, and side by side that showed.
private enum Style {
    static let fill = Color.white.opacity(0.08)
    static let radius: CGFloat = 14
    /// The smallest a control gets: Apple's minimum touch target.
    static let button: CGFloat = 44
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

                    // White, not red: red on this screen is Stop, and a counted
                    // repetition is the opposite of something gone wrong.
                    ForEach(peaks.filter { $0 < values.count }, id: \.self) { i in
                        Circle().fill(Color.white).frame(width: 8, height: 8)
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
