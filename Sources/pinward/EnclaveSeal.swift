import CryptoKit
import Foundation
import LocalAuthentication
import PinwardCore

/// Seals each PIN to a new key of `keys`, and opens it once the user agrees to the key's use.
struct EnclaveSeal<Keys: KeyHolder>: Seal {
    let keys: Keys

    /// Uses the key's public half alone, so the user is asked for nothing.
    func seal(_ pin: SecretBytes, of serial: CardSerial) throws -> Data {
        let key = try keys.newKey()
        return try JSONEncoder().encode(
            PinCipher.seal(pin, of: serial, to: key.publicKey, restoredBy: key.restoredBy))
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

/// Opens the PIN off the main thread, where a key that still asks would stop the clock and SIGINT.
@concurrent private func open(
    _ sealed: SealedPin, of serial: CardSerial, by key: some HPKEDiffieHellmanPrivateKey
) async throws -> sending SecretBytes {
    try PinCipher.open(sealed, of: serial, by: key)
}
