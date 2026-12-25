import Foundation

/// A card's PIN as its file holds it: sealed to a key that one Mac's Secure Enclave alone uses.
package struct SealedPin: Codable, Equatable, Sendable {
    /// The key as the enclave wrapped it, which that enclave alone restores.
    package var key: Data
    /// What HPKE hands to the key's holder, to derive the secret that opens `ciphertext`.
    package var encapsulatedKey: Data
    package var ciphertext: Data

    package init(key: Data, encapsulatedKey: Data, ciphertext: Data) {
        self.key = key
        self.encapsulatedKey = encapsulatedKey
        self.ciphertext = ciphertext
    }
}
