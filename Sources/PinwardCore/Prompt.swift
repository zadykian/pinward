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
    }

    package var question: Question
    package var description: String
    package var error: String?
    package var accept: ButtonLabel
    package var refuse: ButtonLabel?
    package var cancel: ButtonLabel?
    /// The seconds after which a dialog that nobody answers closes.
    package var timeout: TimeInterval

    /// Adds the checkbox that keeps the PIN on this Mac, where the prompt asks for an entry.
    mutating func offerKeeping() {
        guard case .entry(var entry) = question else { return }
        entry.offersKeeping = true
        question = .entry(entry)
    }
}

/// The fields of a dialog that asks for a PIN or a passphrase.
package struct Entry: Equatable {
    package var label: String
    /// The second field's label and the text that says that the two differ, for a new passphrase.
    package var repeated: Repeat?
    package var limit = EntryLimit.passphrase
    /// Whether the dialog has the checkbox that keeps the PIN on this Mac.
    package var offersKeeping = false

    package struct Repeat: Equatable {
        package var label: String
        package var mismatch: String
    }

    /// Why the dialog refuses what its fields hold and stays open, or nil where it takes `first` as
    /// the answer. `keep` is the checkbox's state.
    package func refusal(of first: SecretBytes, repeated second: SecretBytes, keep: Bool) -> String? {
        if let repeated, !first.holdsTheSame(as: second) { return repeated.mismatch }
        if keep, !Vault.canKeep(first) { return "The card takes a PIN of 6 characters or more" }
        return limit.holds(first) ? nil : "This is \(limit.excess)"
    }
}
