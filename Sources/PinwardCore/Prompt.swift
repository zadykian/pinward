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

    package struct Repeat: Equatable {
        package var label: String
        var mismatch: String
    }

    /// Why the dialog refuses what its fields hold and stays open, or nil where it takes `first` as
    /// the answer.
    package func refusal(of first: SecretBytes, repeated second: SecretBytes) -> String? {
        if let repeated, !first.holdsTheSame(as: second) { return repeated.mismatch }
        return Reply.fits(first) ? nil : "This is longer than gpg's agent takes"
    }
}
