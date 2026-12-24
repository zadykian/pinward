import CryptoKit
import Foundation
import PinwardCore

/// HPKE between a PIN and the key that it is sealed to. It takes any key, so that a test runs it on
/// one that no enclave holds.
enum PinCipher {
    private static let suite = HPKE.Ciphersuite.P256_SHA256_AES_GCM_256

    /// `pin` sealed to `recipient`, whose private half `key` restores.
    static func seal(
        _ pin: SecretBytes, of serial: CardSerial, to recipient: P256.KeyAgreement.PublicKey, restoredBy key: Data
    ) throws -> SealedPin {
        var sender = try HPKE.Sender(recipientKey: recipient, ciphersuite: suite, info: info(serial))
        let ciphertext = try pin.withBytes { try sender.seal($0) }
        return SealedPin(key: key, encapsulatedKey: sender.encapsulatedKey, ciphertext: ciphertext)
    }

    /// The PIN of `sealed`, which the caller wipes. An enclave's key asks the user first, unless the
    /// key's context holds the answer.
    static func open(
        _ sealed: SealedPin, of serial: CardSerial, by key: some HPKEDiffieHellmanPrivateKey
    ) throws -> SecretBytes {
        var recipient = try HPKE.Recipient(
            privateKey: key, ciphersuite: suite, info: info(serial), encapsulatedKey: sealed.encapsulatedKey)
        var opened = try recipient.open(sealed.ciphertext)
        defer { opened.resetBytes(in: opened.startIndex..<opened.endIndex) }
        return SecretBytes(copying: opened)
    }

    private static func info(_ serial: CardSerial) -> Data {
        Data("pinward card \(serial.text)".utf8)
    }
}
