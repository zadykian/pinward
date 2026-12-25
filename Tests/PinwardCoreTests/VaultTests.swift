import Foundation
import Testing

@testable import PinwardCore

/// The rules by which a stored PIN answers its card's prompt. Each `answer` is a process of its own,
/// as gpg's agent starts one a prompt.
@MainActor @Suite struct VaultTests {
    private let scripts: ScriptedVault
    private let serial: CardSerial
    private let other: CardSerial

    init() throws {
        scripts = try ScriptedVault()
        serial = try #require(CardSerial("12 345 678"))
        other = try #require(CardSerial("0006 12345678"))
    }

    @Test func aPinThatTheUserKeepsAnswersTheNextPrompt() {
        let first = answer(.entered(SecretBytes("123456"), keep: true))
        #expect(first.pin == "123456")
        #expect(first.offers == [true])
        #expect(scripts.seal.requests.isEmpty)
        #expect(scripts.hasPin())

        let second = answer()
        #expect(second.pin == "123456")
        #expect(second.offers.isEmpty)
        #expect(scripts.seal.requests.map(\.serial) == [serial])
        #expect(scripts.hasPin())
    }

    @Test func aPinIsKeptOnlyWhereTheUserAsks() {
        for _ in 1...2 { #expect(answer(.entered(SecretBytes("123456"))).offers == [true]) }
        #expect(scripts.home.files == nil)
    }

    // The dialog refuses it too: this holds for one that does not.
    @Test func aPinThatTheCardWouldNeverSeeIsNotKept() {
        #expect(answer(.entered(SecretBytes("12345"), keep: true)).pin == "12345")
        #expect(scripts.home.files == nil)
    }

    @Test func aPinThatCannotBeKeptStillAnswers() {
        scripts.seal.error = CocoaError(.featureUnsupported)
        #expect(answer(.entered(SecretBytes("123456"), keep: true)).pin == "123456")
        #expect(scripts.home.files == nil)
        #expect(scripts.reports.count == 1)
        #expect(scripts.reports.allSatisfy { !$0.contains("123456") })
    }

    @Test func eachCardReleasesItsOwnPin() {
        scripts.keep("123456")
        #expect(answer(for: other, .canceled).offers == [true])
        scripts.keep("654321", for: other.text)
        #expect(answer(for: other).pin == "654321")
        #expect(answer().pin == "123456")
    }

    @Test func aRefusedPinIsDeletedAndTheUserTypes() {
        scripts.keep("123456")
        let refused = answer(isRefused: true, .canceled)
        #expect("\(refused.answer)" == "canceled")
        #expect(refused.offers == [true])
        #expect(!scripts.hasPin())
        #expect(scripts.seal.requests.isEmpty)
    }

    // Root passes over a directory's mode, so its deletion would not fail.
    @Test(.enabled(if: geteuid() != 0))
    func aRefusedPinThatCannotBeDeletedIsTypedAndReported() throws {
        scripts.keep("123456")
        try scripts.home.setMode(0o500)
        defer { try? scripts.home.setMode(0o700) }
        let refused = answer(isRefused: true, .entered(SecretBytes("654321"), keep: true))
        #expect(refused.pin == "654321")
        #expect(refused.offers == [false])
        #expect(scripts.seal.requests.isEmpty)
        #expect(scripts.reports.count == 1)
        #expect(scripts.hasPin())
    }

    @Test func aLaterRequestOfTheProcessIsTypedAndKeepsTheStoredPin() {
        scripts.keep("123456")
        let later = answer(isFirst: false, .entered(SecretBytes("654321"), keep: true))
        #expect(later.pin == "654321")
        #expect(later.offers == [false])
        #expect(scripts.seal.requests.isEmpty)
        #expect(answer().pin == "123456")
    }

    @Test func aSheetsEndIsTheAnswerAndKeepsThePin() {
        scripts.keep("123456")
        for end in [Release.canceled, .interrupted, .timedOut, .noWindowSession] {
            scripts.seal.end = end
            #expect("\(answer().answer)" == "\(end)")
        }
        #expect(scripts.hasPin())
    }

    @Test func aKeyThatDoesNotOpenLeadsToTheTypedDialog() {
        scripts.keep("123456")
        scripts.seal.end = .failed("no such key.")
        let typed = answer(.entered(SecretBytes("654321"), keep: true))
        #expect(typed.pin == "654321")
        #expect(typed.offers == [false])
        #expect(typed.errors == ["The stored PIN does not open: no such key.\nRun `pinward forget` to delete it."])
        scripts.seal.end = nil
        #expect(answer().pin == "123456")
    }

    // The stored PIN is sound, so the text names no `pinward forget`.
    @Test func aSheetThatFailsLeadsToTheTypedDialog() {
        scripts.keep("123456")
        scripts.seal.end = .sheetFailed("Biometry is locked out.")
        let typed = answer(.entered(SecretBytes("654321"), keep: true))
        #expect(typed.pin == "654321")
        #expect(typed.offers == [false])
        #expect(typed.errors == ["The system did not release the stored PIN: Biometry is locked out."])
        scripts.seal.end = nil
        #expect(answer().pin == "123456")
    }

    @Test func aStoredPinLongerThanTheAgentTakesLeadsToTheTypedDialog() {
        let longest = String(repeating: "1", count: 88)
        scripts.keep(longest)
        #expect(answer().pin == longest)
        scripts.keep(longest + "1", for: other.text)
        let typed = answer(for: other, .entered(SecretBytes("654321"), keep: true))
        #expect(typed.pin == "654321")
        #expect(typed.offers == [false])
        let reason = "The stored PIN is longer than the 88 bytes that pinward sends to gpg's agent."
        #expect(typed.errors == [reason + "\nRun `pinward forget` to delete it."])
        // The one that went out is the answer's to wipe, and the other is wiped at once.
        #expect(scripts.seal.released.map(\.count) == [88, 0])
        #expect(scripts.hasPin(for: other.text))
    }

    // What a file holds is the seal's to read: `aKeyThatDoesNotOpenLeadsToTheTypedDialog`.
    @Test func aFileThatDoesNotReadLeadsToTheTypedDialog() throws {
        try scripts.home.block("12 345 678")
        let typed = answer(.entered(SecretBytes("654321")))
        #expect(typed.pin == "654321")
        #expect(typed.offers == [false])
        #expect(typed.errors.first??.hasPrefix("The stored PIN does not open: ") == true)
        #expect(typed.errors.first??.hasSuffix("\nRun `pinward forget` to delete it.") == true)
        #expect(scripts.seal.requests.isEmpty)
        #expect(scripts.hasPin())
    }

    /// What the vault answered, and what its dialog showed.
    private struct Exchange {
        var answer: Answer
        var errors: [String?]
        var offers: [Bool]

        var pin: String? {
            guard case .entered(let pin, _) = answer else { return nil }
            return pin.withBytes { String(bytes: $0, encoding: .utf8) }
        }
    }

    /// Answers one prompt of the card, with a user who gives `answers` to the dialogs.
    private func answer(
        for card: CardSerial? = nil, isRefused: Bool = false, isFirst: Bool = true, _ answers: Answer...
    ) -> Exchange {
        let dialog = ScriptedDialog(answers)
        let card = CardPrompt(serial: card ?? serial, isRefused: isRefused)
        let answer = scripts.answer(card, isFirst: isFirst, by: dialog)
        return Exchange(answer: answer, errors: dialog.errors, offers: dialog.offers)
    }
}
