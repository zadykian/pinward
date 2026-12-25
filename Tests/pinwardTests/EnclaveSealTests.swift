import CryptoKit
import Foundation
import Security
import Testing

@testable import pinward
@testable import PinwardCore

/// The seal without an enclave, which no runner of CI's has: its cipher on a key in memory, and the
/// access that its keys get.
@MainActor @Suite struct EnclaveSealTests {
    private let key = P256.KeyAgreement.PrivateKey()
    private let serial: CardSerial
    private let other: CardSerial

    init() throws {
        serial = try #require(CardSerial("12 345 678"))
        other = try #require(CardSerial("12 345 679"))
    }

    @Test func aSealedPinOpensByItsKey() throws {
        let sealed = try seal("123456")
        #expect(sealed.key == Data("key".utf8))
        #expect(sealed.ciphertext.range(of: Data("123456".utf8)) == nil)
        let opened = try PinCipher.open(sealed, of: serial, by: key)
        #expect(opened.holdsTheSame(as: SecretBytes("123456")))
    }

    @Test func aSealedPinOpensForNoOtherKeyOrCard() throws {
        let sealed = try seal("123456")
        #expect(throws: (any Error).self) {
            try PinCipher.open(sealed, of: serial, by: P256.KeyAgreement.PrivateKey())
        }
        #expect(throws: (any Error).self) { try PinCipher.open(sealed, of: other, by: key) }
    }

    @Test func aFingerAWatchOrThePasswordUsesTheKey() throws {
        #expect(EnclaveSeal.access == [.privateKeyUsage, .biometryAny, .companion, .devicePasscode, .or])
        _ = try EnclaveSeal.accessControl()
    }

    private func seal(_ pin: String) throws -> SealedPin {
        try PinCipher.seal(SecretBytes(pin), of: serial, to: key.publicKey, restoredBy: Data("key".utf8))
    }
}
