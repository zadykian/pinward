import Foundation
import Testing

@testable import PinwardCore

/// The exchanges in which a card's PIN is kept, released and deleted. Each `process` is a pinentry
/// of its own, as gpg's agent starts one a prompt.
@MainActor @Suite struct StoredPinTests {
    private let scripts: ScriptedVault
    private let serial = "12 345 678"

    init() throws {
        scripts = try ScriptedVault()
    }

    @Test func aPinThatTheUserKeepsAnswersTheNextProcess() throws {
        let typed = process(.entered(SecretBytes("123456"), keep: true))
        #expect(typed.replies == ["D 123456\nOK\n"])
        #expect(typed.offers == [true])
        #expect(scripts.sheet.requests.isEmpty)
        #expect(scripts.home.files == ["\(serial).json"])

        #expect(process().replies == ["D 123456\nOK\n"])
        let request = try #require(scripts.sheet.requests.first)
        #expect(request.serial.text == serial)
        #expect(request.client == 4711)
        #expect(request.timeout == 60)
        #expect(scripts.sheet.requests.count == 1)
        // Wiped once it is answered.
        #expect(scripts.sheet.released.map(\.count) == [0])
        #expect(scripts.hasPin())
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

    @Test func eachCardReleasesItsOwnPin() {
        scripts.keep("123456")
        scripts.keep("654321", for: "0006 12345678")
        #expect(process(lines: AgentLines.card(serial: "0006 12345678")).replies == ["D 654321\nOK\n"])
        #expect(process(lines: AgentLines.card(serial: "99 999 999"), .canceled).offers == [true])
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
        #expect(scripts.sheet.requests.isEmpty)
        #expect(scripts.hasPin())
    }

    @Test func aNewPassphraseIsTypedWhateverItsText() {
        scripts.keep("123456")
        let lines = AgentLines.card() + ["SETREPEAT Repeat:"]
        #expect(process(lines: lines, .entered(SecretBytes("abc"))).replies == ["S PIN_REPEATED\nD abc\nOK\n"])
        #expect(scripts.sheet.requests.isEmpty)
    }

    @Test(arguments: ["%0A%0ARemaining attempts: 2", "%0A%0AVerbliebene Versuche: 1"])
    func remainingAttemptsDeleteAStalePin(after: String) {
        scripts.keep("123456")
        let refused = process(lines: AgentLines.card(after: after), .canceled)
        #expect(refused.replies == ["ERR 83886179 canceled\n"])
        #expect(refused.offers == [true])
        #expect(!scripts.hasPin())
        #expect(process(.canceled).offers == [true])
        #expect(scripts.sheet.requests.isEmpty)
    }

    // GnuPG 2.5.25 holds a check of the PIN inside one process, switched off yet.
    @Test func anErrorAfterAReleaseDeletesThePinAndTheUserTypes() {
        scripts.keep("123456")
        let lines = AgentLines.card() + ["GETPIN", "SETERROR Bad PIN (try 2 of 3)"]
        let process = process(lines: lines, .entered(SecretBytes("654321"), keep: true))
        #expect(process.replies == ["D 123456\nOK\n", "D 654321\nOK\n"])
        #expect(process.offers == [true])
        #expect(process.errors == ["Bad PIN (try 2 of 3)"])
        #expect(scripts.sheet.requests.count == 1)
        #expect(self.process().replies == ["D 654321\nOK\n"])
    }

    @Test(arguments: ["SETERROR Bad PIN", "SETERROR "])
    func anErrorDeletesAStoredPin(error: String) {
        scripts.keep("123456")
        #expect(process(lines: AgentLines.card() + [error], .canceled).offers == [true])
        #expect(!scripts.hasPin())
        #expect(scripts.sheet.requests.isEmpty)
    }

    @Test func aStoredPinGoesOutOnceAProcess() {
        scripts.keep("123456")
        let again = process(lines: AgentLines.card() + ["GETPIN"], .entered(SecretBytes("654321"), keep: true))
        #expect(again.replies == ["D 123456\nOK\n", "D 654321\nOK\n"])
        #expect(again.offers == [false])
        #expect(scripts.sheet.requests.count == 1)
        #expect(process().replies == ["D 123456\nOK\n"])
    }

    @Test func aStoredPinAnswersTheFirstRequestAlone() {
        scripts.keep("123456")
        let lines = ["GETPIN"] + AgentLines.card()
        let process = process(lines: lines, .entered(SecretBytes("a")), .entered(SecretBytes("b")))
        #expect(process.replies == ["D a\nOK\n", "D b\nOK\n"])
        #expect(scripts.sheet.requests.isEmpty)
    }

    @Test func theAgentsWaitCoversTheSheet() {
        scripts.keep("123456")
        _ = process(lines: AgentLines.card() + ["SETTIMEOUT 5"])
        #expect(scripts.sheet.requests.map(\.timeout) == [5])
    }

    @Test func aSheetsEndIsAnsweredByItsCodeAndKeepsThePin() {
        scripts.keep("123456")
        for (end, line) in [
            (.canceled, "ERR 83886179 canceled\n"),
            (.interrupted, "ERR 83886179 canceled\n"),
            (.timedOut, "ERR 83886142 nobody answered in time\n"),
            (.noWindowSession, "ERR 83886165 no window session\n"),
        ] as [(Release, String)] {
            scripts.sheet.end = end
            #expect(process().replies == [line])
        }
        #expect(scripts.hasPin())
    }

    @Test func anInterruptedSheetEndsTheProgram() throws {
        scripts.keep("123456")
        for (end, ends) in [(.interrupted, true), (.canceled, false)] as [(Release, Bool)] {
            scripts.sheet.end = end
            let session = Session(dialog: ScriptedDialog([]), vault: scripts.vault)
            for line in AgentLines.card() { _ = session.reply(to: Array(line.utf8)) }
            #expect(session.reply(to: Array("GETPIN".utf8)).ends == ends)
        }
    }

    @Test func aKeyThatDoesNotOpenLeadsToTheTypedDialog() {
        scripts.keep("123456")
        scripts.sheet.end = .failed("no such key.")
        let process = process(.entered(SecretBytes("654321"), keep: true))
        #expect(process.replies == ["D 654321\nOK\n"])
        #expect(process.offers == [false])
        #expect(process.errors == ["The stored PIN does not open: no such key.\nRun `pinward forget` to delete it."])
        scripts.sheet.end = nil
        #expect(self.process().replies == ["D 123456\nOK\n"])
    }

    // The stored PIN is sound, so the text names no `pinward forget`.
    @Test func aSheetThatFailsLeadsToTheTypedDialog() {
        scripts.keep("123456")
        scripts.sheet.end = .sheetFailed("Biometry is locked out.")
        let process = process(.entered(SecretBytes("654321"), keep: true))
        #expect(process.replies == ["D 654321\nOK\n"])
        #expect(process.offers == [false])
        #expect(process.errors == ["The system did not release the stored PIN: Biometry is locked out."])
        scripts.sheet.end = nil
        #expect(self.process().replies == ["D 123456\nOK\n"])
    }

    @Test func aFileThatHoldsNoSealedPinLeadsToTheTypedDialog() throws {
        try scripts.home.write("{}", for: serial)
        let process = process(.entered(SecretBytes("654321")))
        #expect(process.replies == ["D 654321\nOK\n"])
        #expect(process.offers == [false])
        #expect(process.errors.first??.hasSuffix("\nRun `pinward forget` to delete it.") == true)
        #expect(scripts.sheet.requests.isEmpty)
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
