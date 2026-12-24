/// What shows a prompt: a panel in the program, and a script in the tests.
@MainActor package protocol Dialog {
    /// Shows `prompt` and waits for its answer.
    func answer(to prompt: Prompt) -> Answer
}

/// How a dialog ended.
package enum Answer {
    /// What the user typed, which the caller wipes, and whether to keep it on this Mac.
    case entered(SecretBytes, keep: Bool = false)
    case confirmed
    /// The button of `SETNOTOK`.
    case refused
    /// The cancel button, or gpg's agent, by SIGINT.
    case canceled
    case timedOut
    /// No dialog showed, as the program runs outside a window session.
    case noWindowSession
}
