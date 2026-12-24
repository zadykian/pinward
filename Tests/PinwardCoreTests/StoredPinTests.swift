import Foundation
import Testing

@testable import PinwardCore

/// The exchanges in which a card's PIN is kept and deleted. Each `process` is a pinentry
/// of its own, as gpg's agent starts one a prompt.
@MainActor @Suite struct StoredPinTests {
    private let scripts: ScriptedVault
    private let serial = "12 345 678"

    init() throws {
        scripts = try ScriptedVault()
    }

    @Test func aPinThatTheUserKeepsIsStoredForItsCard() throws {
        let typed = process(.entered(SecretBytes("123456"), keep: true))
        #expect(typed.replies == ["D 123456\nOK\n"])
        #expect(typed.offers == [true])
        #expect(scripts.home.files == ["\(serial).json"])
        #expect(process(.canceled).offers == [false])
        #expect(process(lines: AgentLines.card(serial: "99 999 999"), .canceled).offers == [true])
    }

    @Test func aPinIsKeptOnlyWhereTheUserAsks() {
        for _ in 1...2 { #expect(process(.entered(SecretBytes("123456"))).offers == [true]) }
        #expect(scripts.home.files == nil)
    }

    // The dialog refuses it too: this holds for one that does not.
    @Test func aPinThatTheCardWouldNeverSeeIsNotKept() {
        #expect(process(.entered(SecretBytes("12345"), keep: true)).replies == ["D 12345\nOK\n"])
        #expect(scripts.home.files == nil)
    }

    @Test func aPinThatCannotBeKeptStillAnswers() {
        scripts.seal.error = CocoaError(.featureUnsupported)
        #expect(process(.entered(SecretBytes("123456"), keep: true)).replies == ["D 123456\nOK\n"])
        #expect(scripts.home.files == nil)
        #expect(scripts.reports.count == 1)
        #expect(scripts.reports.allSatisfy { !$0.contains("123456") })
    }

    @Test(arguments: [
        "Please enter the PIN of your PIV card",
        "Please enter the Unblocking Key of your PIV card",
        "Please enter the Admin PIN",
        "Please enter the PIN",
        "Bitte entsperren Sie die Karte",
    ])
    func anotherPromptOfTheSameCardIsTyped(firstLine: String) {
        scripts.keep("123456")
        let process = process(lines: AgentLines.card(firstLine), .entered(SecretBytes("typed"), keep: true))
        #expect(process.replies == ["D typed\nOK\n"])
        #expect(process.offers == [false])
        #expect(scripts.hasPin())
    }

    @Test func aNewPassphraseIsTypedWhateverItsText() {
        scripts.keep("123456")
        let lines = AgentLines.card() + ["SETREPEAT Repeat:"]
        #expect(process(lines: lines, .entered(SecretBytes("abc"))).replies == ["S PIN_REPEATED\nD abc\nOK\n"])
    }

    @Test(arguments: ["%0A%0ARemaining attempts: 2", "%0A%0AVerbliebene Versuche: 1"])
    func remainingAttemptsDeleteAStalePin(after: String) {
        scripts.keep("123456")
        let refused = process(lines: AgentLines.card(after: after), .canceled)
        #expect(refused.replies == ["ERR 83886179 canceled\n"])
        #expect(refused.offers == [true])
        #expect(!scripts.hasPin())
        #expect(process(.canceled).offers == [true])
    }

    @Test(arguments: ["SETERROR Bad PIN", "SETERROR "])
    func anErrorDeletesAStoredPin(error: String) {
        scripts.keep("123456")
        #expect(process(lines: AgentLines.card() + [error], .canceled).offers == [true])
        #expect(!scripts.hasPin())
    }

    @Test func aFileThatHoldsNoSealedPinLeadsToTheTypedDialog() throws {
        try scripts.home.write("{}", for: serial)
        let process = process(.entered(SecretBytes("654321")))
        #expect(process.replies == ["D 654321\nOK\n"])
        #expect(process.offers == [false])
        #expect(process.errors.first??.hasSuffix("\nRun `pinward forget` to delete it.") == true)
        #expect(scripts.hasPin())
    }

    /// What one pinentry answered to each `GETPIN`, and what its dialogs showed.
    private struct Exchange {
        var replies: [String?]
        var prompts: [Prompt]

        var errors: [String?] { prompts.map(\.error) }
        var offers: [Bool] {
            prompts.map { if case .entry(let entry) = $0.question { entry.offersKeeping } else { false } }
        }
    }

    /// Runs one pinentry on `lines` and a `GETPIN`, with a user who gives `answers` to its dialogs.
    private func process(lines: [String] = AgentLines.card(), _ answers: Answer...) -> Exchange {
        let dialog = ScriptedDialog(answers)
        let session = Session(dialog: dialog, vault: scripts.vault)
        let replies = (lines + ["GETPIN", "BYE"]).map { ($0, session.reply(to: Array($0.utf8)).text) }
        return Exchange(replies: replies.filter { $0.0 == "GETPIN" }.map(\.1), prompts: dialog.prompts)
    }
}
