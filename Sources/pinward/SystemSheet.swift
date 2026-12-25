import CryptoKit
import Foundation
import LocalAuthentication
import PinwardCore

/// Releases a stored PIN by the system's own sheet, which takes a finger, an Apple Watch or the
/// Mac's login password.
@MainActor final class SystemSheet {
    func release(_ request: ReleaseRequest) -> Release {
        guard WindowSession.isPresent() else { return .noWindowSession }
        let context = LAContext()
        // Takes the sheet off the screen where the clock or SIGINT ended the wait.
        defer { context.invalidate() }
        let wait = LoopWait<Release>()
        return wait.run(
            seconds: request.timeout, late: { wait.end(.timedOut) }, interrupted: { wait.end(.interrupted) },
            start: { Task { wait.end(await Self.open(request, context)) } })
    }

    /// How a request ends whose sheet or whose key gave `error`.
    static func end(_ error: any Error) -> Release {
        guard let error = error as? LAError else { return .failed(error.localizedDescription) }
        return switch error.code {
        case .userCancel, .systemCancel, .appCancel: .canceled
        default: .sheetFailed(error.localizedDescription)
        }
    }

    private static func open(_ request: ReleaseRequest, _ context: LAContext) async -> Release {
        do {
            let sealed = try JSONDecoder().decode(SealedPin.self, from: request.sealed)
            // A key of another Mac fails here, before the user gives a finger for it.
            _ = try SecureEnclave.P256.KeyAgreement.PrivateKey(dataRepresentation: sealed.key)
            try await ask(request, context)
            let released = try SecureEnclave.P256.KeyAgreement.PrivateKey(
                dataRepresentation: sealed.key, authenticationContext: context)
            return .released(try await open(sealed, of: request.serial, by: released))
        } catch {
            return end(error)
        }
    }

    /// Shows the sheet, and returns once the user agreed. `context` then holds the consent.
    private static func ask(_ request: ReleaseRequest, _ context: LAContext) async throws {
        let access = try EnclaveSeal.accessControl()
        let reason = request.reason(clientName: request.client.flatMap(ProcessName.of))
        try await withCheckedThrowingContinuation { (asked: CheckedContinuation<Void, any Error>) in
            // The system calls back on a queue of its own, so no actor may own the closure.
            let reply: @Sendable (Bool, (any Error)?) -> Void = { isAllowed, error in
                if isAllowed { asked.resume() } else { asked.resume(throwing: error ?? LAError(.authenticationFailed)) }
            }
            context.evaluateAccessControl(
                access, operation: .useKeyKeyExchange, localizedReason: reason, reply: reply)
        }
    }

    /// Opens the PIN off the main thread, where a key that still asks would stop the clock and SIGINT.
    @concurrent nonisolated private static func open(
        _ sealed: SealedPin, of serial: CardSerial, by key: SecureEnclave.P256.KeyAgreement.PrivateKey
    ) async throws -> sending SecretBytes {
        try PinCipher.open(sealed, of: serial, by: key)
    }
}
