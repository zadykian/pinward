import Foundation

/// A PIN sealed to a key that one Mac's Secure Enclave alone uses, as `EnclaveSeal` stores it.
struct SealedPin: Codable {
    /// The key as the enclave wrapped it, which that enclave alone restores.
    var key: Data
    /// What HPKE hands to the key's holder, to derive the secret that opens `ciphertext`.
    var encapsulatedKey: Data
    var ciphertext: Data
}
