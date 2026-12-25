import CryptoKit
import Foundation
import PinwardCore
import Security

/// Seals to a key of this Mac's Secure Enclave, through CryptoKit, and releases by the system's sheet.
/// The key is no keychain item, which would ask for a password when a rebuilt pinward reads it.
struct EnclaveSeal: Seal {
    /// Who may use the key, fixed at its creation: a finger, an Apple Watch or the Mac's login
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

    /// Uses the key's public half alone, so the system asks for no finger.
    func seal(_ pin: SecretBytes, of serial: CardSerial) throws -> Data {
        let key = try SecureEnclave.P256.KeyAgreement.PrivateKey(accessControl: Self.accessControl())
        return try JSONEncoder().encode(
            PinCipher.seal(pin, of: serial, to: key.publicKey, restoredBy: key.dataRepresentation))
    }

    func release(_ request: ReleaseRequest) -> Release {
        SystemSheet().release(request)
    }
}
