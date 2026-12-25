import AppKit
import Testing

@testable import pinward
@testable import PinwardCore

/// The panel's own parts, worked as a user would. No test here shows it.
@MainActor @Suite struct PromptPanelTests {
    /// What the panel told its owner.
    private final class Record {
        var typed = 0
        var answers: [Answer] = []

        var entries: [String?] {
            answers.map { answer in
                guard case .entered(let entry, _) = answer else { return nil }
                return entry.withBytes { String(bytes: $0, encoding: .utf8) }
            }
        }

        var kept: [Bool] {
            answers.map { answer in
                if case .entered(_, let keep) = answer { keep } else { false }
            }
        }
    }

    private let record = Record()

    @Test func itFloatsOverEachSpaceAndActivatesNothing() {
        let window = panel(.entry(Entry(label: "PIN"))).window
        #expect(window.styleMask.contains(.nonactivatingPanel))
        #expect(window.level == .floating)
        #expect(!window.hidesOnDeactivate)
        #expect(window.animationBehavior == .none)
        #expect(window.collectionBehavior == [.canJoinAllSpaces, .fullScreenAuxiliary])
        #expect(window.canBecomeKey)
    }

    @Test func itShowsTheTextsAndTheLabels() {
        let panel = panel(.entry(Entry(label: "PIN")), error: "Bad PIN")
        let rows = (panel.window.contentView as? NSStackView)?.arrangedSubviews ?? []
        let texts = rows.compactMap { ($0 as? NSTextField)?.stringValue }
        #expect(texts == ["Please unlock the card\n\nNumber: 12 345 678", "Bad PIN", "PIN", ""])
        #expect(panel.acceptButton.title == "OK")
        #expect(panel.cancelButton.title == "Cancel")
        #expect(panel.refuseButton.isHidden)
        #expect(panel.repeatField.window == nil)
        #expect(panel.window.initialFirstResponder === panel.entryField)
    }

    @Test func okActsOnlyOnceThePanelIsKey() {
        let panel = panel(.entry(Entry(label: "PIN")))
        panel.entryField.stringValue = "123456"
        panel.acceptButton.performClick(nil)
        #expect(record.answers.isEmpty)
        becomeKey(panel)
        panel.acceptButton.performClick(nil)
        #expect(record.entries == ["123456"])
        #expect(record.kept == [false])
        #expect(panel.keepBox.window == nil)
    }

    @Test func aPinIsKeptWhereItsBoxIsChecked() {
        let panel = panel(.entry(Entry(label: "PIN", offersKeeping: true)))
        #expect(panel.keepBox.window === panel.window)
        #expect(panel.keepBox.title == "Keep this PIN on this Mac")
        #expect(panel.keepBox.state == .off)
        becomeKey(panel)
        panel.entryField.stringValue = "123456"
        panel.acceptButton.performClick(nil)
        panel.keepBox.performClick(nil)
        panel.acceptButton.performClick(nil)
        #expect(record.entries == ["123456", "123456"])
        #expect(record.kept == [false, true])
    }

    @Test func aShortPinIsKeptByNoDialog() {
        let panel = panel(.entry(Entry(label: "PIN", offersKeeping: true)))
        becomeKey(panel)
        panel.keepBox.performClick(nil)
        panel.entryField.stringValue = "12345"
        panel.acceptButton.performClick(nil)
        #expect(record.answers.isEmpty)
        #expect(!panel.errorLabel.isHidden)
        panel.keepBox.performClick(nil)
        panel.acceptButton.performClick(nil)
        #expect(record.entries == ["12345"])
        #expect(record.kept == [false])
    }

    @Test func anEntryLongerThanTheAgentTakesShowsWhyAndStaysOpen() {
        let panel = panel(.entry(Entry(label: "PIN", limit: .cardPin)))
        becomeKey(panel)
        panel.entryField.stringValue = String(repeating: "1", count: 89)
        panel.acceptButton.performClick(nil)
        #expect(record.answers.isEmpty)
        #expect(panel.errorLabel.stringValue == "This is longer than the 88 bytes that pinward sends to gpg's agent")
        #expect(!panel.errorLabel.isHidden)
        panel.entryField.stringValue = "123456"
        panel.acceptButton.performClick(nil)
        #expect(record.entries == ["123456"])
    }

    @Test func aNewPassphraseThatIsTooLongIsShortenedInTheFirstField() {
        let repeated = Entry.Repeat(label: "Repeat:", mismatch: "does not match")
        let panel = panel(.entry(Entry(label: "Passphrase:", repeated: repeated)))
        becomeKey(panel)
        panel.window.makeFirstResponder(panel.repeatField)
        for field in [panel.entryField, panel.repeatField] { field.stringValue = String(repeating: "a", count: 256) }
        panel.acceptButton.performClick(nil)
        #expect(record.answers.isEmpty)
        #expect(panel.entryField.currentEditor() != nil)
        #expect(panel.repeatField.currentEditor() == nil)
    }

    @Test func aRepeatThatDiffersShowsTheAgentsTextAndStaysOpen() {
        let repeated = Entry.Repeat(label: "Repeat:", mismatch: "does not match")
        let panel = panel(.entry(Entry(label: "Passphrase:", repeated: repeated)))
        becomeKey(panel)
        #expect(panel.errorLabel.isHidden)
        let height = panel.window.frame.height
        panel.entryField.stringValue = "abc"
        panel.repeatField.stringValue = "abd"
        panel.acceptButton.performClick(nil)
        #expect(record.answers.isEmpty)
        #expect(panel.errorLabel.stringValue == "does not match")
        #expect(!panel.errorLabel.isHidden)
        #expect(panel.window.frame.height > height)
        #expect(panel.repeatField.currentEditor() != nil)
        panel.repeatField.stringValue = "abc"
        panel.acceptButton.performClick(nil)
        #expect(record.entries == ["abc"])
    }

    @Test func aTypedCharacterIsTold() {
        let panel = panel(.entry(Entry(label: "PIN")))
        #expect(record.typed == 0)
        panel.type("1")
        #expect(record.typed == 1)
        #expect(panel.entryField.stringValue == "1")
    }

    @Test func returnAndEscapeAnswerAnEntry() {
        let panel = panel(.entry(Entry(label: "PIN")))
        #expect(panel.acceptButton.keyEquivalent == "\r")
        #expect(panel.cancelButton.keyEquivalent == "\u{1B}")
    }

    @Test func returnAgreesToAQuestionOnlyWhereTheAgentGivesOkTheFocus() {
        let asked = panel(.confirmation(acceptHasFocus: false))
        #expect(asked.acceptButton.keyEquivalent == "o")
        #expect(asked.acceptButton.keyEquivalentModifierMask == .command)
        #expect(asked.window.initialFirstResponder === asked.cancelButton)
        let focused = panel(.confirmation(acceptHasFocus: true))
        #expect(focused.acceptButton.keyEquivalent == "\r")
        #expect(focused.window.initialFirstResponder === focused.acceptButton)
    }

    @Test func eachButtonGivesItsOwnAnswer() {
        let panel = panel(.confirmation(acceptHasFocus: false), refuse: "_No")
        becomeKey(panel)
        for button in [panel.acceptButton, panel.refuseButton, panel.cancelButton] { button.performClick(nil) }
        #expect(record.answers.map { "\($0)" } == ["confirmed", "refused", "canceled"])
    }

    @Test func aClosedPanelHoldsNoEntry() {
        let panel = panel(.entry(Entry(label: "PIN")))
        panel.entryField.stringValue = "123456"
        panel.repeatField.stringValue = "123456"
        panel.close()
        #expect(panel.entryField.stringValue.isEmpty)
        #expect(panel.repeatField.stringValue.isEmpty)
    }

    private func panel(_ question: Prompt.Question, error: String? = nil, refuse: String? = nil) -> PromptPanel {
        _ = NSApplication.shared
        let prompt = Prompt(
            question: question, description: "Please unlock the card\n\nNumber: 12 345 678", error: error,
            accept: ButtonLabel("_OK"), refuse: refuse.map(ButtonLabel.init), cancel: ButtonLabel("_Cancel"),
            timeout: 60)
        let record = record
        return PromptPanel(prompt, whenTyped: { record.typed += 1 }, whenAnswered: { record.answers.append($0) })
    }

    /// Tells the panel that it has the keyboard, as the window server would.
    private func becomeKey(_ panel: PromptPanel) {
        panel.windowDidBecomeKey(Notification(name: NSWindow.didBecomeKeyNotification, object: panel.window))
    }
}

extension PromptPanel {
    /// Types `text` into the first field, as the keyboard would.
    func type(_ text: String) {
        window.makeFirstResponder(entryField)
        let editor = entryField.currentEditor() as? NSTextView
        editor?.insertText(text, replacementRange: NSRange(location: NSNotFound, length: 0))
    }
}
