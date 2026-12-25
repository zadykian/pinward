import Testing

@testable import PinwardCore

/// The exchanges in which the agent's lines reach the vault, and its answer the agent. Each
/// `process` is a pinentry of its own, as gpg's agent starts one a prompt.
@MainActor @Suite struct StoredPinTests {
    private let scripts: ScriptedVault

    init() throws {
        scripts = try ScriptedVault()
    }

    @Test func aPinThatTheUserKeepsAnswersTheNextProcess() {
        #expect(process(.entered(SecretBytes("123456"), keep: true)).replies == ["D 123456\nOK\n"])
        #expect(process().replies == ["D 123456\nOK\n"])
        // Wiped once it is answered.
        #expect(scripts.sheet.released.map(\.count) == [0])
    }

    @Test func theAgentsClientAndWaitReachTheSheet() {
        scripts.keep("123456")
        _ = process()
        _ = process(lines: AgentLines.card() + ["SETTIMEOUT 5"])
        #expect(scripts.sheet.requests.map(\.client) == [4711, 4711])
        #expect(scripts.sheet.requests.map(\.timeout) == [60, 5])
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

    @Test func anEmptyErrorDeletesTheStoredPinToo() {
        scripts.keep("123456")
        #expect(process(lines: AgentLines.card() + ["SETERROR "], .canceled).offers == [true])
        #expect(!scripts.hasPin())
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

    @Test func anInterruptedSheetEndsTheProgram() {
        scripts.keep("123456")
        for (end, ends) in [(.interrupted, true), (.canceled, false)] as [(Release, Bool)] {
            scripts.sheet.end = end
            let session = Session(dialog: ScriptedDialog([]), vault: scripts.vault)
            for line in AgentLines.card() { _ = session.reply(to: Array(line.utf8)) }
            let reply = session.reply(to: Array("GETPIN".utf8))
            #expect(reply.text == "ERR 83886179 canceled\n")
            #expect(reply.ends == ends)
        }
    }

    /// What one pinentry answered to each `GETPIN`, and what its dialogs showed.
    private struct Exchange {
        var replies: [String?]
        var errors: [String?]
        var offers: [Bool]
    }

    /// Runs one pinentry on `lines` and a `GETPIN`, with a user who gives `answers` to its dialogs.
    private func process(lines: [String] = AgentLines.card(), _ answers: Answer...) -> Exchange {
        let dialog = ScriptedDialog(answers)
        let session = Session(dialog: dialog, vault: scripts.vault)
        let replies = (lines + ["GETPIN", "BYE"]).map { ($0, session.reply(to: Array($0.utf8)).text) }
        return Exchange(
            replies: replies.filter { $0.0 == "GETPIN" }.map(\.1), errors: dialog.errors, offers: dialog.offers)
    }
}
