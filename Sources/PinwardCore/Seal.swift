/// What seals a card's PIN: this Mac's Secure Enclave in the program, and a script in the tests.
package protocol Seal {
    /// Seals `pin` to a new key, with no question to the user. The card's serial is bound to it, so
    /// that the file of one card opens as no other's.
    func seal(_ pin: SecretBytes, of serial: CardSerial) throws -> SealedPin
}
