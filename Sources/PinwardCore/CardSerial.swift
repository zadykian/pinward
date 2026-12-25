/// An OpenPGP card's serial, as its prompt shows it.
package struct CardSerial: Equatable, Sendable {
    package let text: String

    /// The serial that `text` writes, or nil where it holds more than hexadecimal digits and spaces.
    /// It names a file, and any program of the user can have gpg's agent send a prompt.
    init?(_ text: String) {
        let isDigit = { (byte: UInt8) in Character(UnicodeScalar(byte)).isHexDigit }
        guard text.utf8.contains(where: isDigit), text.utf8.allSatisfy({ $0 == UInt8(ascii: " ") || isDigit($0) })
        else { return nil }
        self.text = text
    }
}
