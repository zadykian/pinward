import AppKit
import Testing

@testable import pinward
@testable import PinwardCore

extension WaitTests {
    /// The dialog's wait, run in the tests' own process, where a timer works the panel as a user would.
    @MainActor @Suite struct PanelDialogTests {
        @Test func aTypedCharacterStopsTheClock() {
            let others = NSApplication.shared.windows
            work(others, after: 0) { $0.type("1") }
            work(others, after: 2) { $0.cancelButton.performClick(nil) }
            let prompt = Prompt(
                question: .entry(Entry(label: "PIN")), description: "", accept: ButtonLabel("_OK"),
                cancel: ButtonLabel("_Cancel"), timeout: 1)
            #expect("\(PanelDialog().answer(to: prompt))" == "canceled")
        }

        /// Does `action` in `seconds` on the panel that is open then, and was not among `others`.
        private func work(
            _ others: [NSWindow], after seconds: TimeInterval, _ action: @escaping @MainActor (PromptPanel) -> Void
        ) {
            let timer = Timer(timeInterval: seconds, repeats: false) { _ in
                MainActor.assumeIsolated {
                    let windows = NSApplication.shared.windows.filter { !others.contains($0) }
                    for panel in windows.compactMap({ $0.delegate as? PromptPanel }) { action(panel) }
                }
            }
            RunLoop.main.add(timer, forMode: .common)
        }
    }
}
