/// What shows a prompt: a panel in the program, and a script in the tests.
@MainActor package protocol Dialog {
    /// Shows `prompt` and waits for its answer.
    func answer(to prompt: Prompt) -> Answer
}

/// How a prompt ended: by its dialog, or by the sheet that releases a stored PIN.
package enum Answer {
    /// What the user typed, and whether to keep it on this Mac, or the stored PIN that the user
    /// released. The caller wipes it.
    case entered(SecretBytes, keep: Bool = false)
    case confirmed
    /// The button of `SETNOTOK`.
    case refused
    /// The cancel button, or gpg's agent, by SIGINT to a dialog. The exchange goes on.
    case canceled
    /// gpg's agent sent SIGINT to the sheet, as its client is gone. The exchange ends, and no dialog
    /// gives this answer.
    case interrupted
    case timedOut
    /// Nothing showed, as the program runs outside a window session.
    case noWindowSession
}
