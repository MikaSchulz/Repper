import Foundation
import WatchConnectivity

/// What the phone sends to the watch, and what the watch sends back.
///
/// Keys are kept short and the payload flat: WatchConnectivity messages are dictionaries
/// of property-list types, and this one is sent several times per second while a set runs.
enum LinkKey {
    static let count = "c"          // Int   - repetitions counted so far
    static let running = "r"        // Bool  - phone is recording
    static let phase = "p"          // Int   - -1 eccentric, 0 pause, 1 concentric
    static let command = "cmd"      // String - "start" / "stop" / "reset" from the watch
}

/// Shared plumbing for both sides of the link. Subclasses fill in `handle`.
///
/// The class is main-actor isolated because both sides drive SwiftUI state from it; the
/// WCSessionDelegate callbacks arrive on a background queue and hop over explicitly.
@MainActor
class WatchLink: NSObject, ObservableObject, WCSessionDelegate {

    @Published private(set) var reachable = false
    @Published private(set) var linkStatus = String(localized: "not activated")

    private let session: WCSession? = WCSession.isSupported() ? .default : nil

    /// The last payload that went out, and when. Live values are offered several times
    /// a second; sending an unchanged one is work the system may answer by throttling
    /// the channel, which is the opposite of what a reliable link needs.
    private var lastSent: NSDictionary?
    private var lastSentAt = Date.distantPast

    /// Set from asking for activation until the answer arrives. `activate()` runs again
    /// on every return to the foreground, and a second request while the first is still
    /// pending is refused with "already in progress or activated".
    private var activationPending = false

    func activate() {
        guard let session else {
            linkStatus = String(localized: "WatchConnectivity not supported")
            return
        }
        session.delegate = self
        if session.activationState != .activated, !activationPending {
            activationPending = true
            session.activate()
        }
        refreshStatus()
    }

    /// Why the link is or is not up — the counterpart app has to be installed, and on the
    /// phone side a watch has to be paired at all. Without this the UI can only say
    /// "not reachable", which covers half a dozen different causes.
    func refreshStatus() {
        guard let session else { return }
        var parts: [String] = []
        switch session.activationState {
        case .activated: parts.append(String(localized: "active"))
        case .inactive: parts.append(String(localized: "inactive"))
        case .notActivated: parts.append(String(localized: "not activated"))
        @unknown default: parts.append("?")
        }
        // The rest is only defined on an activated session. Read earlier, every one of
        // these properties answers false and logs "WCSession has not been activated":
        // four lines on each launch, from the call right after `activate()`.
        //
        // Likewise each further question only means something once the one before it
        // is answered yes: whether the app is on a watch that is not there, or whether
        // an app that is not there can be reached.
        if session.activationState == .activated {
            #if os(iOS)
            parts.append(session.isPaired ? String(localized: "paired")
                                          : String(localized: "no watch paired"))
            if session.isPaired {
                parts.append(session.isWatchAppInstalled ? String(localized: "app on watch")
                                                         : String(localized: "app missing on watch"))
            }
            #else
            parts.append(session.isCompanionAppInstalled ? String(localized: "app on phone")
                                                         : String(localized: "app missing on phone"))
            #endif
            if hasCounterpart {
                parts.append(session.isReachable ? String(localized: "reachable")
                                                 : String(localized: "not reachable"))
            }
        }
        // Only publish on an actual change: this runs on every send, and writing to a
        // @Published property rebuilds the views observing it whether or not the value
        // differs.
        let next = parts.joined(separator: " · ")
        let isReachable = hasCounterpart && session.isReachable
        if next != linkStatus { linkStatus = next }
        if isReachable != reachable { reachable = isReachable }
    }

    /// Whether there is anyone on the other end. Live values are offered four times a
    /// second during a set; with no watch paired, or no app on it, every one of them
    /// went out anyway and failed with "counterpart app not installed".
    private var hasCounterpart: Bool {
        guard let session, session.activationState == .activated else { return false }
        #if os(iOS)
        return session.isPaired && session.isWatchAppInstalled
        #else
        return session.isCompanionAppInstalled
        #endif
    }

    /// Live values go out as a message when the counterpart is reachable, and as
    /// application context otherwise — context survives the counterpart being asleep,
    /// but only the most recent one is kept, which is exactly right for a counter.
    func send(_ payload: [String: Any]) {
        guard let session, hasCounterpart else { return }

        // Unchanged values are repeated once every two seconds and otherwise skipped.
        // The heartbeat matters because a dropped message leaves the counterpart
        // showing a stale count with nothing to correct it; without it, deduplication
        // would make that permanent.
        let snapshot = payload as NSDictionary
        let stale = Date().timeIntervalSince(lastSentAt) > 2
        guard snapshot != lastSent || stale else { return }
        lastSent = snapshot
        lastSentAt = Date()

        if session.isReachable {
            // A message that fails is simply gone, and the error used to be discarded.
            // Application context survives a sleeping counterpart and keeps only the
            // newest value, which is exactly what a counter wants.
            session.sendMessage(payload, replyHandler: nil) { [weak self] _ in
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self?.sendAsContext(payload) }
                }
            }
        } else {
            sendAsContext(payload)
        }
        refreshStatus()
    }

    private func sendAsContext(_ payload: [String: Any]) {
        guard let session, hasCounterpart else { return }
        try? session.updateApplicationContext(payload)
    }

    func handle(_ payload: [String: Any]) {}

    /// Queues a file for the counterpart. Transfers survive the app being closed and are
    /// retried by the system, which matters for a recording made in a gym basement.
    @discardableResult
    func transfer(file url: URL, metadata: [String: Any]) -> Bool {
        guard let session, session.activationState == .activated else { return false }
        session.transferFile(url, metadata: metadata)
        return true
    }

    /// Overridden on the phone to file an arriving recording.
    func receive(file url: URL, metadata: [String: Any]) {}

    /// Overridden on the watch: a queued transfer finished, successfully or not.
    func finishedTransfer(_ url: URL, error: Error?) {}

    /// Overridden on the watch: the link is up, so whatever had to wait for it can go.
    /// Activation answers asynchronously, so anything tried straight after `activate()`
    /// still finds the session inactive and is quietly dropped.
    func didActivate() {}

    // MARK: WCSessionDelegate (callbacks arrive off the main actor)

    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith state: WCSessionActivationState,
                             error: Error?) {
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                self.activationPending = false
                self.refreshStatus()
                if state == .activated { self.didActivate() }
            }
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async { MainActor.assumeIsolated { self.refreshStatus() } }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        DispatchQueue.main.async { MainActor.assumeIsolated { self.handle(message) } }
    }

    nonisolated func session(_ session: WCSession,
                             didReceiveApplicationContext context: [String: Any]) {
        DispatchQueue.main.async { MainActor.assumeIsolated { self.handle(context) } }
    }

    nonisolated func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer,
                             error: Error?) {
        let url = fileTransfer.file.fileURL
        DispatchQueue.main.async {
            MainActor.assumeIsolated { self.finishedTransfer(url, error: error) }
        }
    }

    nonisolated func session(_ session: WCSession, didReceive file: WCSessionFile) {
        // The file is deleted as soon as this returns, so it has to be copied out of the
        // inbox synchronously here rather than on the main actor later.
        let inbox = FileManager.default.temporaryDirectory
            .appendingPathComponent("inbox_" + file.fileURL.lastPathComponent)
        try? FileManager.default.removeItem(at: inbox)
        try? FileManager.default.copyItem(at: file.fileURL, to: inbox)
        let metadata = file.metadata ?? [:]
        DispatchQueue.main.async {
            MainActor.assumeIsolated { self.receive(file: inbox, metadata: metadata) }
        }
    }

    #if os(iOS)
    /// Pairing, unpairing and installing the watch app all land here. Without it the
    /// status line stayed as it was until something else happened to refresh it, so the
    /// app could keep claiming there was no watch well after one had been paired.
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        DispatchQueue.main.async { MainActor.assumeIsolated { self.refreshStatus() } }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        // Switching to another watch, which needs a fresh activation. Through
        // `activate()`, so the pending flag knows about it.
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                self.lastSent = nil     // the next watch has seen nothing yet
                self.activate()
            }
        }
    }
    #endif
}
