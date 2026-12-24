import AppKit

/// A wait in the application's loop for one outcome, while a panel or the system's sheet is open.
/// The clock ends it, and so does SIGINT, which gpg's agent sends once its client is gone.
@MainActor final class LoopWait<Outcome> {
    private var outcome: Outcome?
    private var clock: Timer?

    /// Calls `start`, and waits until `end` has an outcome. `late` is called after `seconds`, and
    /// `interrupted` on SIGINT: each ends the wait.
    func run(
        seconds: TimeInterval, late: @escaping @MainActor () -> Void, interrupted: @escaping @MainActor () -> Void,
        start: @escaping @MainActor () -> Void
    ) -> Outcome {
        let app = NSApplication.shared
        // A program with no bundle may show no window by default.
        app.setActivationPolicy(.accessory)
        let clock = Timer(timeInterval: seconds, repeats: false) { _ in MainActor.assumeIsolated { late() } }
        self.clock = clock
        let interrupt = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
        interrupt.setEventHandler { MainActor.assumeIsolated { interrupted() } }
        // `start` runs once the source watches: a SIGINT before that ends the program, and one after
        // it ends the wait, so none is lost.
        interrupt.setRegistrationHandler {
            MainActor.assumeIsolated {
                signal(SIGINT, SIG_IGN)
                start()
            }
        }
        interrupt.activate()
        RunLoop.main.add(clock, forMode: .common)
        defer {
            clock.invalidate()
            signal(SIGINT, SIG_DFL)
            interrupt.cancel()
        }
        while true {
            if let outcome { return outcome }
            app.run()
        }
    }

    /// Lets the wait last as long as the user needs.
    func stopClock() {
        clock?.invalidate()
    }

    /// Ends the wait with the first outcome. The event wakes the application's loop, which looks for
    /// a stop only after an event, and a timer or a signal is none.
    func end(_ outcome: Outcome) {
        guard self.outcome == nil else { return }
        self.outcome = outcome
        NSApplication.shared.stop(nil)
        let wake = NSEvent.otherEvent(
            with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            subtype: 0, data1: 0, data2: 0)
        if let wake { NSApplication.shared.postEvent(wake, atStart: false) }
    }
}
