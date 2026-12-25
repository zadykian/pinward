import CryptoKit
import Foundation
import LocalAuthentication

@testable import pinward

/// The keys of a Mac of its own, in memory, and a user who answers each question as `user` says.
@MainActor final class ScriptedKeys: KeyHolder {
    enum User {
        case agrees
        case ends(LAError.Code)
        /// Gives no answer, and does this once asked.
        case waits(@MainActor () -> Void)
    }

    /// The user's answer to one question.
    @MainActor final class Consent {
        fileprivate var isGiven = false
        fileprivate(set) var isWithdrawn = false
        fileprivate var question: CheckedContinuation<Void, any Error>?
    }

    struct KeyOfAnotherMac: LocalizedError {
        var errorDescription: String? { "The key is another Mac's." }
    }

    /// Why the user was asked, a reason a question.
    private(set) var reasons: [String] = []
    private(set) var consents: [Consent] = []
    private let user: User
    private let mac = Data(UUID().uuidString.utf8)

    init(user: User = .agrees) {
        self.user = user
    }

    func newKey() -> (publicKey: P256.KeyAgreement.PublicKey, restoredBy: Data) {
        let key = P256.KeyAgreement.PrivateKey()
        return (key.publicKey, mac + key.rawRepresentation)
    }

    /// Without a given consent, a key that opens nothing, where the enclave's would ask at its use.
    func key(restoredBy bytes: Data, with consent: Consent?) throws -> P256.KeyAgreement.PrivateKey {
        guard bytes.starts(with: mac) else { throw KeyOfAnotherMac() }
        guard consent?.isGiven == true else { return P256.KeyAgreement.PrivateKey() }
        return try P256.KeyAgreement.PrivateKey(rawRepresentation: bytes.dropFirst(mac.count))
    }

    func newConsent() -> Consent {
        let consent = Consent()
        consents.append(consent)
        return consent
    }

    func ask(for consent: Consent, reason: String) async throws {
        guard !consent.isWithdrawn else { throw LAError(.invalidContext) }
        reasons.append(reason)
        switch user {
        case .agrees: consent.isGiven = true
        case .ends(let code): throw LAError(code)
        case .waits(let action):
            try await withCheckedThrowingContinuation { question in
                consent.question = question
                action()
            }
        }
    }

    func withdraw(_ consent: Consent) {
        consent.isWithdrawn = true
        consent.question?.resume(throwing: LAError(.appCancel))
        consent.question = nil
    }
}
