import CryptoKit
import Foundation

/// What holds the keys of the sealed PINs, and asks the user for their use: the Secure Enclave with
/// the system's sheet in the program, and keys in memory with a scripted user in the tests.
@MainActor protocol KeyHolder {
    associatedtype Key: HPKEDiffieHellmanPrivateKey where Key.PublicKey == P256.KeyAgreement.PublicKey
    /// The user's answer for one release, which holds none until `ask` returns.
    associatedtype Consent

    /// The public half of a new key, and the bytes that restore the key in this holder alone. Asks the
    /// user nothing.
    func newKey() throws -> (publicKey: P256.KeyAgreement.PublicKey, restoredBy: Data)

    /// The key that `bytes` restore. It opens a PIN unasked only with a `consent` that holds the yes:
    /// without one its holder asks the user at the key's use, or opens nothing. Restoring it asks
    /// nothing, and throws where another holder made the key.
    func key(restoredBy bytes: Data, with consent: Consent?) throws -> Key

    func newConsent() -> Consent

    /// Asks the user for `reason`, and returns once `consent` holds the yes. Throws an `LAError` where
    /// the question ends with none, and at once where `consent` was withdrawn.
    func ask(for consent: Consent, reason: String) async throws

    /// Ends the consent, and the question that still waits for it.
    func withdraw(_ consent: Consent)
}
