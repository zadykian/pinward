import AppKit
import PinwardCore
import QuartzCore

/// The panel of one prompt. It floats over each app and each space, and takes the keyboard while
/// the app in front stays the active one. It tells of the first typed character, and of the answer.
@MainActor final class PromptPanel: NSObject, NSWindowDelegate, NSTextFieldDelegate {
    private static let textWidth: CGFloat = 380

    let window = NSPanel(
        contentRect: .zero, styleMask: [.titled, .nonactivatingPanel], backing: .buffered, defer: false)
    let entryField = NSSecureTextField()
    let repeatField = NSSecureTextField()
    let keepBox = NSButton(checkboxWithTitle: "Keep this PIN on this Mac", target: nil, action: nil)
    let errorLabel = NSTextField(wrappingLabelWithString: "")
    let acceptButton = NSButton(title: "", target: nil, action: nil)
    let refuseButton = NSButton(title: "", target: nil, action: nil)
    let cancelButton = NSButton(title: "", target: nil, action: nil)
    private let rows = NSStackView()
    private let prompt: Prompt
    private let whenTyped: () -> Void
    private let whenAnswered: (Answer) -> Void

    init(_ prompt: Prompt, whenTyped: @escaping () -> Void, whenAnswered: @escaping (Answer) -> Void) {
        self.prompt = prompt
        self.whenTyped = whenTyped
        self.whenAnswered = whenAnswered
        super.init()
        setUpButtons()
        layOut()
        setUpWindow()
    }

    func show() {
        window.center()
        window.makeKeyAndOrderFront(nil)
    }

    /// Takes the panel off the screen at once, as the program then waits on its input and draws
    /// nothing, and empties the fields.
    func close() {
        entryField.stringValue = ""
        repeatField.stringValue = ""
        window.orderOut(nil)
        CATransaction.flush()
    }

    /// The accept button waits for the keyboard: until then a typed key goes to the app in front.
    func windowDidBecomeKey(_ notification: Notification) {
        guard !acceptButton.isEnabled else { return }
        acceptButton.isEnabled = true
        window.makeFirstResponder(focused)
    }

    func controlTextDidChange(_ notification: Notification) {
        whenTyped()
    }

    @objc private func accept() {
        guard case .entry(let entry) = prompt.question else {
            whenAnswered(.confirmed)
            return
        }
        let typed = SecretBytes(entryField.stringValue)
        let keep = entry.offersKeeping && keepBox.state == .on
        if let refusal = entry.refusal(of: typed, repeated: SecretBytes(repeatField.stringValue), keep: keep) {
            showError(refusal)
            window.makeFirstResponder(refusal == entry.repeated?.mismatch ? repeatField : entryField)
        } else {
            whenAnswered(.entered(typed, keep: keep))
        }
    }

    @objc private func refuse() {
        whenAnswered(.refused)
    }

    @objc private func cancel() {
        whenAnswered(.canceled)
    }

    /// What takes the keys. A question with no focus asked for gives them to the cancel button, so
    /// that a key typed for another app agrees to nothing.
    private var focused: NSView {
        switch prompt.question {
        case .entry: entryField
        case .notice, .confirmation(acceptHasFocus: true): acceptButton
        case .confirmation(acceptHasFocus: false): cancelButton
        }
    }

    private func setUpButtons() {
        let returnAccepts = focused !== cancelButton
        setUp(acceptButton, prompt.accept, #selector(accept), key: returnAccepts ? "\r" : nil)
        setUp(refuseButton, prompt.refuse, #selector(refuse), key: nil)
        setUp(cancelButton, prompt.cancel, #selector(cancel), key: "\u{1B}")
        acceptButton.isEnabled = false
    }

    /// Gives a button its label, and its key: `key`, or else the label's letter with Command.
    private func setUp(_ button: NSButton, _ label: ButtonLabel?, _ action: Selector, key: String?) {
        button.isHidden = label == nil
        button.title = label?.title ?? ""
        button.target = self
        button.action = action
        if let key {
            button.keyEquivalent = key
        } else if let shortcut = label?.shortcut {
            button.keyEquivalent = shortcut.lowercased()
            button.keyEquivalentModifierMask = .command
        }
    }

    private func layOut() {
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        if !prompt.description.isEmpty { addText(NSTextField(wrappingLabelWithString: prompt.description)) }
        errorLabel.textColor = .systemRed
        addText(errorLabel)
        if case .entry(let entry) = prompt.question {
            addField(entryField, entry.label)
            if let repeated = entry.repeated { addField(repeatField, repeated.label) }
            if entry.offersKeeping { addRow(keepBox) }
        }
        let buttons = NSStackView()
        buttons.setViews([refuseButton, cancelButton, acceptButton], in: .trailing)
        addRow(buttons)
    }

    private func addField(_ field: NSSecureTextField, _ label: String) {
        addText(NSTextField(wrappingLabelWithString: label))
        field.setAccessibilityLabel(label)
        field.delegate = self
        addRow(field)
    }

    private func addText(_ text: NSTextField) {
        text.isSelectable = false
        text.preferredMaxLayoutWidth = Self.textWidth
        addRow(text)
    }

    private func addRow(_ row: NSView) {
        rows.addArrangedSubview(row)
        row.widthAnchor.constraint(equalToConstant: Self.textWidth).isActive = true
    }

    /// Shows `text` over the fields, in a window that grows to hold it.
    private func showError(_ text: String?) {
        errorLabel.stringValue = text ?? ""
        errorLabel.isHidden = text == nil
        window.setContentSize(rows.fittingSize)
    }

    private func setUpWindow() {
        window.title = "pinward"
        window.contentView = rows
        window.isFloatingPanel = true
        window.hidesOnDeactivate = false
        // The program draws nothing once it waits on its input, so a fade would stand still.
        window.animationBehavior = .none
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.initialFirstResponder = focused
        showError(prompt.error)
    }
}
