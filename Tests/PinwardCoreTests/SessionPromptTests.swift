import Testing

@testable import PinwardCore

/// The exchanges in which gpg's agent asks for a dialog.
@MainActor @Suite struct SessionPromptTests {
    private let scripts: ScriptedVault

    init() throws {
        scripts = try ScriptedVault()
    }

    @Test func aCardsPromptShowsItsBlockAsLines() {
        let dialog = ScriptedDialog([.entered(SecretBytes("123456"))])
        #expect(replies(dialog, AgentLines.card() + ["GETPIN"]).last == "D 123456\nOK\n")
        #expect(
            dialog.prompts == [
                Prompt(
                    question: .entry(Entry(label: "PIN", limit: .cardPin, offersKeeping: true)),
                    description: "Please unlock the card\n\nNumber: 12 345 678\nHolder: Ann Example",
                    accept: ButtonLabel("_OK"), cancel: ButtonLabel("_Cancel"), timeout: 60),
            ])
    }

    @Test func aFileKeysPromptShowsNoEmptyLastLine() {
        let dialog = ScriptedDialog([.canceled])
        _ = replies(dialog, ["SETDESC Please enter the passphrase%0Acreated 2026-12-24.%0A", "GETPIN"])
        #expect(dialog.prompts.map(\.description) == ["Please enter the passphrase\ncreated 2026-12-24."])
    }

    @Test(arguments: [
        // A card's prompts, by the label that the agent gives the PIN, in its own language.
        (["SETKEYINFO --clear", "SETPROMPT PIN"], .cardPin),
        (["SETKEYINFO --clear", "SETPROMPT Admin PIN"], .cardPin),
        (["SETKEYINFO --clear", "SETPROMPT PUK"], .cardPin),
        (["SETKEYINFO --clear", "SETPROMPT Rückstellcode"], .cardPin),
        (["SETKEYINFO --clear", "SETPROMPT Admin PIN", "SETREPEAT Repeat:"], .cardPin),
        // A program's own GET_PASSPHRASE with no cache id sends the lines of a card's prompt.
        (["SETKEYINFO --clear", "SETPROMPT Password"], .cardPin),
        // A passphrase of a key, of a new key, and of a program that asks by GET_PASSPHRASE.
        (["SETKEYINFO n/0123456789ABCDEF", "SETPROMPT Passphrase:"], .passphrase),
        (["SETKEYINFO --clear", "SETPROMPT Passphrase:", "SETREPEAT Repeat:"], .passphrase),
        (["SETKEYINFO --clear", "SETPROMPT PIN:"], .passphrase),
        (["SETKEYINFO --clear", "SETPROMPT PIN："], .passphrase),
        (["SETKEYINFO u/backup", "SETPROMPT Password"], .passphrase),
        (["SETPROMPT PIN"], .passphrase),
        ([], .passphrase),
    ] as [([String], EntryLimit)])
    func thePromptSetsHowMuchTheAgentTakes(lines: [String], limit: EntryLimit) {
        let dialog = ScriptedDialog([.canceled])
        _ = replies(dialog, lines + ["GETPIN"])
        #expect(dialog.limits == [limit])
    }

    @Test func aBareRequestShowsPinwardsOwnLabels() {
        let dialog = ScriptedDialog([.canceled])
        _ = replies(dialog, ["GETPIN"])
        #expect(
            dialog.prompts == [
                Prompt(
                    question: .entry(Entry(label: "PIN:")), description: "", accept: ButtonLabel("OK"),
                    cancel: ButtonLabel("Cancel"), timeout: 60),
            ])
    }

    @Test func theEntryIsWipedOnceItIsAnswered() {
        let entry = SecretBytes("123456")
        let place = entry.withBytes { $0 }
        #expect(replies(ScriptedDialog([.entered(entry)]), ["GETPIN"]) == ["D 123456\nOK\n"])
        #expect(place.allSatisfy { $0 == 0 })
    }

    @Test func theEntryIsEncodedOnItsOneLine() {
        let dialog = ScriptedDialog([.entered(SecretBytes("50% ä\n"))])
        #expect(replies(dialog, ["GETPIN"]) == ["D 50%25 ä%0A\nOK\n"])
    }

    @Test func anEmptyEntryIsNoDataLine() {
        #expect(replies(ScriptedDialog([.entered(SecretBytes(""))]), ["GETPIN"]) == ["OK\n"])
    }

    // Without the status line the agent asks for the passphrase again in a second pinentry.
    @Test func aRepeatIsNamedBeforeTheDataLineAndAskedForOnce() {
        let dialog = ScriptedDialog([.entered(SecretBytes("abc")), .entered(SecretBytes("abc"))])
        let lines = ["SETREPEATERROR does not match", "SETREPEATOK match", "SETREPEAT Repeat:", "GETPIN", "GETPIN"]
        #expect(replies(dialog, lines).suffix(2) == ["S PIN_REPEATED\nD abc\nOK\n", "D abc\nOK\n"])
        #expect(
            dialog.prompts.map(\.question) == [
                .entry(Entry(label: "PIN:", repeated: Entry.Repeat(label: "Repeat:", mismatch: "does not match"))),
                .entry(Entry(label: "PIN:")),
            ])
    }

    @Test func anErrorShowsInTheNextDialogAlone() {
        let dialog = ScriptedDialog([.entered(SecretBytes("a")), .entered(SecretBytes("b")), .canceled])
        _ = replies(dialog, ["GETPIN", "SETERROR Bad Passphrase (try 2 of 3)", "GETPIN", "GETPIN"])
        #expect(dialog.prompts.map(\.error) == [nil, "Bad Passphrase (try 2 of 3)", nil])
    }

    @Test func aDialogsEndIsAnsweredByItsCode() {
        let dialog = ScriptedDialog([.canceled, .timedOut, .refused, .noWindowSession, .confirmed])
        #expect(
            replies(dialog, Array(repeating: "CONFIRM", count: 5)) == [
                "ERR 83886179 canceled\n",
                "ERR 83886142 nobody answered in time\n",
                "ERR 83886194 not confirmed\n",
                "ERR 83886165 no window session\n",
                "OK\n",
            ])
    }

    @Test(arguments: ["GETPIN", "CONFIRM", "MESSAGE"])
    func theAgentsWaitReplacesPinwards(command: String) {
        let dialog = ScriptedDialog([.timedOut, .timedOut])
        _ = replies(dialog, [command, "SETTIMEOUT 5", command])
        #expect(dialog.prompts.map(\.timeout) == [60, 5])
    }

    @Test func aQuestionHasTheButtonsThatTheAgentNames() {
        let dialog = ScriptedDialog([.confirmed])
        _ = replies(dialog, ["SETDESC Trust it%3F", "SETOK _Yes", "SETNOTOK _No", "SETCANCEL _Later", "CONFIRM"])
        #expect(
            dialog.prompts == [
                Prompt(
                    question: .confirmation(acceptHasFocus: false), description: "Trust it?",
                    accept: ButtonLabel("_Yes"), refuse: ButtonLabel("_No"), cancel: ButtonLabel("_Later"),
                    timeout: 60),
            ])
    }

    @Test(arguments: [
        ("CONFIRM", .confirmation(acceptHasFocus: false)),
        ("CONFIRM --focus=ok", .confirmation(acceptHasFocus: true)),
        ("CONFIRM --unheard-of", .confirmation(acceptHasFocus: false)),
        ("CONFIRM --unheard-of --focus=ok", .confirmation(acceptHasFocus: true)),
        ("CONFIRM --one-button", .notice),
        ("MESSAGE", .notice),
    ] as [(String, Prompt.Question)])
    func aWordAfterConfirmSetsTheDialog(line: String, question: Prompt.Question) {
        let dialog = ScriptedDialog([.confirmed])
        #expect(replies(dialog, [line]) == ["OK\n"])
        #expect(dialog.prompts.map(\.question) == [question])
    }

    @Test func aNoticeHasOneButton() {
        let dialog = ScriptedDialog([.confirmed])
        _ = replies(dialog, ["SETNOTOK No", "SETCANCEL Cancel", "CONFIRM --one-button"])
        #expect(dialog.prompts.map(\.refuse) == [nil])
        #expect(dialog.prompts.map(\.cancel) == [nil])
    }

    @Test func aResetClearsTheTextsAndKeepsTheOptions() {
        let dialog = ScriptedDialog([.confirmed])
        let texts = ["SETDESC a", "SETERROR b", "SETOK c", "SETNOTOK d", "SETCANCEL e"]
        _ = replies(dialog, AgentLines.card() + ["SETTIMEOUT 5"] + texts + ["RESET", "CONFIRM"])
        #expect(
            dialog.prompts == [
                Prompt(
                    question: .confirmation(acceptHasFocus: false), description: "", accept: ButtonLabel("_OK"),
                    cancel: ButtonLabel("_Cancel"), timeout: 5),
            ])
    }

    private func replies(_ dialog: ScriptedDialog, _ lines: [String]) -> [String?] {
        let session = Session(dialog: dialog, vault: scripts.vault)
        return lines.map { session.reply(to: Array($0.utf8)).text }
    }
}
