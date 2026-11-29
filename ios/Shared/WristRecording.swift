import Foundation

/// One sample of what the watch can actually report about its own motion.
///
/// The attitude is the part the phone recording does not have: without the orientation of
/// the device there is no way to rotate the acceleration into a fixed frame, and without
/// that the direction of a movement at the wrist cannot be recovered.
struct WristSample {
    var t: Double                       // seconds since the start of the recording
    var acc: (x: Double, y: Double, z: Double)      // userAcceleration, gravity removed [m/s^2]
    var quat: (w: Double, x: Double, y: Double, z: Double)   // attitude, device -> reference
    var rot: (x: Double, y: Double, z: Double)      // rotationRate [rad/s]
}

enum WristRecordingFile {

    static let header = "t,ax,ay,az,qw,qx,qy,qz,rx,ry,rz"

    /// Metadata keys travelling with the file to the phone.
    enum Key {
        static let kind = "kind"            // "wrist"
        static let trueReps = "trueReps"
        static let machine = "machine"
        static let duration = "duration"
        static let sampleCount = "sampleCount"
        /// Times, in recording seconds, of the taps made while the set ran: the top of
        /// each repetition and the bottom. A total alone says how many; these say when,
        /// which is what a per-repetition check needs.
        static let marks = "marks"
        static let bottoms = "bottoms"
    }

    static func csv(_ samples: [WristSample]) -> String {
        var text = header + "\n"
        text.reserveCapacity(samples.count * 80)
        for s in samples {
            text += String(format: "%.4f,%.5f,%.5f,%.5f,%.6f,%.6f,%.6f,%.6f,%.4f,%.4f,%.4f\n",
                           s.t, s.acc.x, s.acc.y, s.acc.z,
                           s.quat.w, s.quat.x, s.quat.y, s.quat.z,
                           s.rot.x, s.rot.y, s.rot.z)
        }
        return text
    }

    /// Machines to pick from after a recording — short enough to tap through on a watch.
    /// Stored in the recording by these English names, whatever language the watch is
    /// set to, so the files and the scripts reading them see one name per machine.
    /// Recordings made before this carry "Rudern" and "Sonstige" and keep them.
    static let machines = ["Chest Press", "Lat Pulldown", "Leg Press", "Leg Curl",
                           "Leg Extension", "Seated Row", "Butterfly", "Curl", "Other"]

    /// A stored machine name in the reader's language. Looked up at run time, since the
    /// name comes out of a file; the catalog carries these entries by hand.
    static func displayName(_ machine: String) -> String {
        Bundle.main.localizedString(forKey: machine, value: machine, table: nil)
    }
}
