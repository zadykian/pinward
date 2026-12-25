import CryptoKit
import Foundation
import LocalAuthentication
import Security

/// The keys of this Mac's Secure Enclave, through CryptoKit, each used by a yes to the system's sheet.
/// A key is no keychain item, which would ask for a password when a rebuilt pinward reads it.
struct EnclaveKeys: KeyHolder {
    /// Who may use a key, fixed at its creation: a finger, an Apple Watch or the Mac's login
    /// password, on this Mac alone. `userPresence` would name no watch. A test holds the flags, as an
    /// access control cannot be read back.
    static let access: SecAccessControlCreateFlags = [
        .privateKeyUsage, .biometryAny, .companion, .devicePasscode, .or,
    ]

    /// The access control of a key, new for each use.
    static func accessControl() throws -> SecAccessControl {
        var error: Unmanaged<CFError>?
        let control = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly, access, &error)
        if let control { return control }
        if let error { throw error.takeRetainedValue() }
        throw CocoaError(.featureUnsupported)
    }

    func newKey() throws -> (publicKey: P256.KeyAgreement.PublicKey, restoredBy: Data) {
        let key = try SecureEnclave.P256.KeyAgreement.PrivateKey(accessControl: Self.accessControl())
        return (key.publicKey, key.dataRepresentation)
    }

    func key(
        restoredBy bytes: Data, with consent: LAContext?
    ) throws -> SecureEnclave.P256.KeyAgreement.PrivateKey {
        try SecureEnclave.P256.KeyAgreement.PrivateKey(dataRepresentation: bytes, authenticationContext: consent)
    }

    func newConsent() -> LAContext {
        LAContext()
    }

    /// Shows the system's sheet, which takes a finger, an Apple Watch or the Mac's login password.
    func ask(for consent: LAContext, reason: String) async throws {
        let access = try Self.accessControl()
        try await withCheckedThrowingContinuation { (asked: CheckedContinuation<Void, any Error>) in
            // The system calls back on a queue of its own, so no actor may own the closure.
            let reply: @Sendable (Bool, (any Error)?) -> Void = { isAllowed, error in
                if isAllowed { asked.resume() } else { asked.resume(throwing: error ?? LAError(.authenticationFailed)) }
            }
            consent.evaluateAccessControl(
                access, operation: .useKeyKeyExchange, localizedReason: reason, reply: reply)
        }
    }

    func withdraw(_ consent: LAContext) {
        consent.invalidate()
    }
}
