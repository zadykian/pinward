/// What gpg's agent of GnuPG 2.5.24 sends.
enum AgentLines {
    /// The lines before `GETPIN` for the user PIN of an OpenPGP card, or for the prompt whose first
    /// line is `firstLine`. `after` is what follows the card's block.
    static func card(
        _ firstLine: String = "Please unlock the card", serial: String = "12 345 678", after: String = ""
    ) -> [String] {
        [
            "OPTION no-grab",
            "OPTION allow-external-password-cache",
            "OPTION default-ok=_OK",
            "OPTION default-cancel=_Cancel",
            "OPTION default-prompt=PIN:",
            "OPTION owner=4711/501 mac.local",
            "GETINFO flavor",
            "GETINFO version",
            "GETINFO ttyinfo",
            "GETINFO pid",
            "SETKEYINFO --clear",
            "SETDESC \(firstLine)%0A%0A\u{1E}Number\u{1F}: \(serial)%0AHolder\u{1F}: Ann Example\(after)",
            "SETPROMPT PIN",
        ]
    }
}
