import AppKit
import PinwardCore

/// Shows a prompt in a panel of the user's window session, and closes it on an answer, at the
/// prompt's timeout, or on SIGINT.
@MainActor final class PanelDialog: Dialog {
    func answer(to prompt: Prompt) -> Answer {
        guard WindowSession.isPresent() else { return .noWindowSession }
        NSApplication.shared.mainMenu = Self.menu()
        let wait = LoopWait<Answer>()
        let panel = PromptPanel(prompt, whenTyped: { wait.stopClock() }, whenAnswered: { wait.end($0) })
        defer { panel.close() }
        return wait.run(
            seconds: prompt.timeout, late: { wait.end(.timedOut) }, interrupted: { wait.end(.canceled) },
            start: { panel.show() })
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
