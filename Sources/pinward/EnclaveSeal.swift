import CryptoKit
import Foundation
import LocalAuthentication
import PinwardCore

/// Seals each PIN by HPKE to a new key of `keys`, and opens it once the user agrees to the key's use.
struct EnclaveSeal<Keys: KeyHolder>: Seal {
    let keys: Keys

    /// Uses the key's public half alone, so the user is asked for nothing.
    func seal(_ pin: SecretBytes, of serial: CardSerial) throws -> Data {
        let key = try keys.newKey()
        var sender = try HPKE.Sender(recipientKey: key.publicKey, ciphersuite: suite, info: info(serial))
        let ciphertext = try pin.withBytes { try sender.seal($0) }
        return try JSONEncoder().encode(
            SealedPin(key: key.restoredBy, encapsulatedKey: sender.encapsulatedKey, ciphertext: ciphertext))
    }

    func release(_ request: ReleaseRequest) -> Release {
        guard WindowSession.isPresent() else { return .noWindowSession }
        let consent = keys.newConsent()
        // Takes the sheet off the screen where the clock or SIGINT ended the wait.
        defer { keys.withdraw(consent) }
        let wait = LoopWait<Release>()
        return wait.run(
            seconds: request.timeout, late: { wait.end(.timedOut) }, interrupted: { wait.end(.interrupted) },
            start: { Task { wait.end(await release(request, with: consent)) } })
    }

    private func release(_ request: ReleaseRequest, with consent: Keys.Consent) async -> Release {
        do {
            let sealed = try JSONDecoder().decode(SealedPin.self, from: request.sealed)
            // A key of another Mac fails here, before the user gives a finger for it.
            _ = try keys.key(restoredBy: sealed.key, with: nil)
            let clientName = request.client.flatMap(ProcessName.of)
            try await keys.ask(for: consent, reason: request.reason(clientName: clientName))
            let key = try keys.key(restoredBy: sealed.key, with: consent)
            return .released(try await open(sealed, of: request.serial, by: key))
        } catch let error as LAError {
            return switch error.code {
            case .userCancel, .systemCancel, .appCancel: .canceled
            default: .sheetFailed(error.localizedDescription)
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }
}

/// What the store holds for a card, as JSON.
private struct SealedPin: Codable {
    /// What restores the key in its holder, and nowhere else.
    var key: Data
    /// What HPKE hands to the key's holder, to derive the secret that opens `ciphertext`.
    var encapsulatedKey: Data
    var ciphertext: Data
}

private let suite = HPKE.Ciphersuite.P256_SHA256_AES_GCM_256

/// What HPKE binds to a PIN, so that it opens for its own card alone.
private func info(_ serial: CardSerial) -> Data {
    Data("pinward card \(serial.text)".utf8)
}

/// Opens the PIN off the main thread, where a key that still asks would stop the clock and SIGINT.
@concurrent private func open(
    _ sealed: SealedPin, of serial: CardSerial, by key: some HPKEDiffieHellmanPrivateKey
) async throws -> sending SecretBytes {
    var recipient = try HPKE.Recipient(
        privateKey: key, ciphersuite: suite, info: info(serial), encapsulatedKey: sealed.encapsulatedKey)
    var opened = try recipient.open(sealed.ciphertext)
    defer { opened.resetBytes(in: opened.startIndex..<opened.endIndex) }
    return SecretBytes(copying: opened)
}
