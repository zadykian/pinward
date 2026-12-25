/// A prompt for the user PIN of an OpenPGP card, as scdaemon words it in English.
/// `get_prompt_info` in `scd/app-openpgp.c` of GnuPG writes the block that names the card.
struct CardPrompt: Equatable {
    /// What parts this prompt from those for a card's other PINs: a YubiKey's PIV prompts have the
    /// same label, the same block and the same serial.
    private static let firstLine = "Please unlock the card"
    private static let numberLabel = "\u{1E}Number\u{1F}: "

    let serial: CardSerial
    /// Whether the card has refused the PIN that it got last.
    let isRefused: Bool
}

extension CardPrompt {
    /// The card's prompt that these texts of the agent's make, or nil for any other prompt.
    ///
    /// Two of them tell of a refused PIN: any `error`, an empty one too, and a text after the card's
    /// block, in any language, which is the attempts that remain. scdaemon shows those below 3.
    init?(label: String?, description: String?, keyInfo: String?, error: String?) {
        guard label == "PIN", keyInfo == "--clear", let description else { return nil }
        // Split by scalars: a carriage return and a line feed make one character.
        let lines = description.unicodeScalars.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard lines.count > 2, lines[0] == Self.firstLine, lines[1].isEmpty, lines[2].hasPrefix(Self.numberLabel),
            let serial = CardSerial(String(lines[2].dropFirst(Self.numberLabel.count)))
        else { return nil }
        self.serial = serial
        let hasRemainingAttempts = lines[3...].drop { !$0.isEmpty }.contains { !$0.isEmpty }
        isRefused = hasRemainingAttempts || error != nil
    }
}
