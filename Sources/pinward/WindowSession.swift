import CoreGraphics

/// The user's session at the Mac's screen, outside which the system shows no dialog.
enum WindowSession {
    /// Whether the program runs in one. Where it does not, the system's log tells: gpg's agent drops
    /// an error's text and gives the program no standard error.
    static func isPresent() -> Bool {
        if CGSessionCopyCurrentDictionary() != nil { return true }
        SystemLog.report("no dialog: the program that started gpg's agent runs outside a window session")
        return false
    }
}
