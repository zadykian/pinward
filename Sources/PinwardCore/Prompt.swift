import Foundation

/// What one dialog shows, and how long it waits.
package struct Prompt: Equatable {
    package enum Question: Equatable {
        /// Asks for a PIN or a passphrase.
        case entry(Entry)
        /// Asks for a yes or a no. Return means yes where `acceptHasFocus` says so, and nothing elsewhere.
        case confirmation(acceptHasFocus: Bool)
        /// Tells something, with one button.
        case notice

        var isConfirmation: Bool {
            if case .confirmation = self { true } else { false }
        }

        var isRepeated: Bool {
            if case .entry(let entry) = self { entry.repeated != nil } else { false }
        }
    }

    package var question: Question
    package var description: String
    package var error: String?
    package var accept: ButtonLabel
    package var refuse: ButtonLabel?
    package var cancel: ButtonLabel?
    /// The seconds after which a dialog that nobody answers closes.
    package var timeout: TimeInterval
}

/// The fields of a dialog that asks for a PIN or a passphrase.
package struct Entry: Equatable {
    package var label: String
    /// The second field's label and the text that says that the two differ, for a new passphrase.
    package var repeated: Repeat?
    /// Whether the dialog has the checkbox that keeps the PIN on this Mac.
    package var offersKeeping = false

    package struct Repeat: Equatable {
        package var label: String
        var mismatch: String
    }

    /// Why the dialog refuses what its fields hold and stays open, or nil where it takes `first` as
    /// the answer. `keep` is the checkbox's state.
    package func refusal(of first: SecretBytes, repeated second: SecretBytes, keep: Bool) -> String? {
        if let repeated, !first.holdsTheSame(as: second) { return repeated.mismatch }
        if keep, !Self.canKeep(first) { return "The card takes a PIN of 6 characters or more" }
        return Reply.fits(first) ? nil : "This is longer than gpg's agent takes"
    }

    /// Whether `pin` may be stored. scdaemon refuses one under 6 bytes itself, and spends no try of
    /// the card's, so no later prompt would tell that the stored PIN is wrong.
    static func canKeep(_ pin: SecretBytes) -> Bool { pin.count >= 6 }
}
