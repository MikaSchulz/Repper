import Foundation

/// Numbers for the screen, in the reader's own notation.
///
/// `String(format:)` always writes a decimal point, so a German phone showed "1.5 / 2.0"
/// where it writes "1,5 / 2,0". The units stay outside: "s", "cm" and "Hz" read the same
/// in every language the app speaks.
extension Double {

    /// Fixed decimals, no thousands separator: "1.5" in English, "1,5" in German.
    func fixed(_ digits: Int) -> String {
        formatted(.number.precision(.fractionLength(digits)).grouping(.never))
    }

    /// Like `fixed`, with the sign written out even when it is a plus: a shift of marks
    /// along the time axis has a direction, and "0.12 s" alone does not say which.
    func signed(_ digits: Int) -> String {
        formatted(.number.precision(.fractionLength(digits)).grouping(.never)
            .sign(strategy: .always()))
    }

    /// A fraction as a whole percentage: "12%" in English, "12 %" in German.
    var percent: String {
        formatted(.percent.precision(.fractionLength(0)))
    }
}
