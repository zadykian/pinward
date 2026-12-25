import Foundation
import LocalAuthentication
import Testing

@testable import pinward
@testable import PinwardCore

extension WaitTests {
    /// The enclave's seal, whole, over keys in memory and a scripted user: a runner has no enclave, and
    /// nobody to answer the system's sheet.
    @MainActor @Suite struct EnclaveSealTests {
        private let serial: CardSerial
        private let other: CardSerial

        init() throws {
            serial = try #require(CardSerial("12 345 678"))
            other = try #require(CardSerial("12 345 679"))
        }

        @Test func aSealedPinIsReleasedOnceTheUserAgrees() async throws {
            let keys = ScriptedKeys()
            let sealed = try seal(by: keys)
            #expect(sealed.range(of: Data("123456".utf8)) == nil)
            let end = await release(sealed, by: keys)
            #expect(end == "the PIN")
            #expect(keys.reasons.count == 1)
            #expect(keys.reasons.first?.hasPrefix("release the PIN of the card 12 345 678 for ") == true)
            // The process has a name: the reason of one with none ends in "the process N".
            #expect(keys.reasons.first?.hasSuffix(", process \(getpid())") == true)
        }

        // A stored PIN opens by these names alone, so a renamed field would open none of them.
        @Test func aSealedPinIsStoredUnderItsThreeNames() throws {
            let stored = try JSONSerialization.jsonObject(with: seal(by: ScriptedKeys())) as? [String: Any]
            #expect(stored?.keys.sorted() == ["ciphertext", "encapsulatedKey", "key"])
        }

        @Test func bytesOfNoSealAreRefusedUnasked() async {
            let keys = ScriptedKeys()
            let end = await release(Data("no sealed PIN".utf8), by: keys)
            #expect(end.hasPrefix("failed("))
            #expect(keys.reasons.isEmpty)
        }

        @Test func aKeyOfAnotherMacIsRefusedUnasked() async throws {
            let sealed = try seal(by: ScriptedKeys())
            let keys = ScriptedKeys()
            let end = await release(sealed, by: keys)
            #expect(end == text(.failed("The key is another Mac's.")))
            #expect(keys.reasons.isEmpty)
        }

        @Test func aSealedPinOpensForNoOtherCard() async throws {
            let keys = ScriptedKeys()
            let end = try await release(seal(by: keys), of: other, by: keys)
            #expect(end.hasPrefix("failed("))
        }

        @Test(arguments: [LAError.userCancel, .systemCancel, .appCancel])
        func aClosedSheetCancels(code: LAError.Code) async throws {
            let keys = ScriptedKeys(user: .ends(code))
            let end = try await release(seal(by: keys), by: keys)
            #expect(end == "canceled")
        }

        @Test(arguments: [LAError.authenticationFailed, .biometryLockout, .notInteractive])
        func aSheetThatFailsTellsItsReason(code: LAError.Code) async throws {
            let keys = ScriptedKeys(user: .ends(code))
            let reason = LAError(code).localizedDescription
            let end = try await release(seal(by: keys), by: keys)
            #expect(end == text(.sheetFailed(reason)))
        }

        @Test func aSheetThatNobodyAnswersTimesOut() async throws {
            let keys = ScriptedKeys(user: .waits {})
            let end = try await release(seal(by: keys), by: keys, timeout: 1)
            #expect(end == "timedOut")
            #expect(keys.reasons.count == 1)
        }

        @Test func anInterruptEndsTheSheet() async throws {
            let keys = ScriptedKeys(user: .waits { kill(getpid(), SIGINT) })
            let end = try await release(seal(by: keys), by: keys)
            #expect(end == "interrupted")
        }

        @Test func aFingerAWatchOrThePasswordUsesTheKey() throws {
            #expect(EnclaveKeys.access == [.privateKeyUsage, .biometryAny, .companion, .devicePasscode, .or])
            _ = try EnclaveKeys.accessControl()
        }

        private func seal(by keys: ScriptedKeys) throws -> Data {
            try EnclaveSeal(keys: keys).seal(SecretBytes("123456"), of: serial)
        }

        /// How a release for the tests' own process ends, after which its consent is withdrawn. The
        /// clock is long: a wait that nothing else ends fails its test, and does not hang it.
        private func release(
            _ sealed: Data, of card: CardSerial? = nil, by keys: ScriptedKeys, timeout: TimeInterval = 30
        ) async -> String {
            let request = ReleaseRequest(serial: card ?? serial, sealed: sealed, client: getpid(), timeout: timeout)
            let end = await onMainLoop {
                let release = EnclaveSeal(keys: keys).release(request)
                guard case .released(let pin) = release else { return text(release) }
                return pin.holdsTheSame(as: SecretBytes("123456")) ? "the PIN" : "another PIN"
            }
            #expect(keys.consents.map(\.isWithdrawn) == [true])
            return end
        }

        private func text(_ release: Release) -> String {
            "\(release)"
        }
    }
}
