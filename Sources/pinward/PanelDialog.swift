import AppKit
import os
import PinwardCore

/// Shows a prompt in a panel of the user's window session, and closes it on an answer, at the
/// prompt's timeout, or on SIGINT, which gpg's agent sends once its client is gone.
@MainActor final class PanelDialog: Dialog {
    private var answer: Answer?

    func answer(to prompt: Prompt) -> Answer {
        guard CGSessionCopyCurrentDictionary() != nil else {
            // gpg's agent drops an error's text and gives the program no standard error.
            Logger(subsystem: "pinward", category: "dialog")
                .error("no dialog: the program that started gpg's agent runs outside a window session")
            return .noWindowSession
        }
        answer = nil
        let app = NSApplication.shared
        // A program with no bundle may show no window by default.
        app.setActivationPolicy(.accessory)
        app.mainMenu = Self.menu()

        let clock = Timer(timeInterval: prompt.timeout, repeats: false) { [self] _ in
            MainActor.assumeIsolated { end(.timedOut) }
        }
        let panel = PromptPanel(prompt, whenTyped: { clock.invalidate() }, whenAnswered: { [self] in end($0) })
        let interrupt = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
        interrupt.setEventHandler { [self] in MainActor.assumeIsolated { end(.canceled) } }
        // The panel opens once the source watches: a SIGINT before that ends the program, and one
        // after it closes the panel, so none is lost.
        interrupt.setRegistrationHandler {
            MainActor.assumeIsolated {
                signal(SIGINT, SIG_IGN)
                panel.show()
            }
        }
        interrupt.activate()
        RunLoop.main.add(clock, forMode: .common)

        var ended = answer
        while ended == nil {
            app.run()
            ended = answer
        }
        clock.invalidate()
        signal(SIGINT, SIG_DFL)
        interrupt.cancel()
        panel.close()
        answer = nil
        return ended ?? .canceled
    }

    /// Ends the wait with the first answer. The event wakes the application's loop, which looks for
    /// a stop only after an event, and a timer or a signal is none.
    private func end(_ answer: Answer) {
        guard self.answer == nil else { return }
        self.answer = answer
        NSApplication.shared.stop(nil)
        let wake = NSEvent.otherEvent(
            with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil,
            subtype: 0, data1: 0, data2: 0)
        if let wake { NSApplication.shared.postEvent(wake, atStart: false) }
    }

    /// The menu that gives a field Command-V. The application shows no menu bar.
    private static func menu() -> NSMenu {
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        let item = NSMenuItem()
        item.submenu = edit
        let menu = NSMenu()
        menu.addItem(item)
        return menu
    }
}
