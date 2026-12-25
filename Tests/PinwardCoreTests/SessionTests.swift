import Foundation
import Testing

@testable import PinwardCore

/// The answers to what is no prompt. The error numbers are libgpg-error's codes with the source
/// Pinentry, as gpg's agent reads them.
@MainActor @Suite struct SessionTests {
    private let session: Session

    init() throws {
        session = Session(dialog: ScriptedDialog([]), vault: try ScriptedVault().vault)
    }

    @Test(arguments: [
        "OPTION no-grab",
        "OPTION grab",
        "OPTION ttyname=/dev/ttys001",
        "OPTION ttytype=xterm-256color",
        "OPTION lc-ctype=en_US.UTF-8",
        "OPTION lc-messages=en_US.UTF-8",
        "OPTION allow-external-password-cache",
        "OPTION allow-emacs-prompt",
        "OPTION default-ok=_OK",
        "OPTION default-cancel=_Cancel",
        "OPTION default-prompt=PIN:",
        "OPTION default-cf-visi=Do you really want to make your passphrase visible on the screen?",
        "OPTION invisible-char=*",
        "OPTION touch-file=/Users/me/.gnupg/S.gpg-agent",
        "OPTION owner=501/501 mac.local",
        "OPTION formatted-passphrase",
        "OPTION constraints-enforce",
        "SETTIMEOUT 30",
        "SETKEYINFO --clear",
        "SETKEYINFO n/0123456789ABCDEF0123456789ABCDEF01234567",
        "SETDESC Please unlock the card%0A",
        "SETPROMPT PIN",
        "SETERROR Bad PIN (try 2 of 3)",
        "SETREPEATERROR does not match - try again",
        "SETREPEATOK Passphrases match.",
        "SETREPEAT Repeat:",
        "SETOK Allow",
        "SETNOTOK No",
        "SETCANCEL Deny",
        "CLEARPASSPHRASE n/0123456789ABCDEF0123456789ABCDEF01234567",
        "RESET",
        "getinfo ttyinfo",
    ])
    func aCommandThatAsksNothingIsTaken(line: String) throws {
        #expect(try answer(line).hasSuffix("OK\n"))
    }

    @Test func theFlavorNamesTheFeatureThatKeepsTheCardsBlock() throws {
        #expect(try answer("GETINFO flavor") == "D pinward\nS FEATURES tabbing\nOK\n")
    }

    @Test func theProgramTellsOfItself() throws {
        #expect(try answer("GETINFO version") == "D \(Version.current)\nOK\n")
        #expect(try answer("GETINFO ttyinfo") == "D - - -\nOK\n")
        #expect(try answer("GETINFO pid") == "D \(ProcessInfo.processInfo.processIdentifier)\nOK\n")
        #expect(try answer("GETINFO color") == "ERR 83886360 invalid parameter\n")
    }

    // The agent goes past the code 275 alone.
    @Test(arguments: ["SETQUALITYBAR Quality:", "SETQUALITYBAR_TT x", "SETGENPIN New", "SETGENPIN_TT x", "NOPE", " "])
    func anUnknownCommandIsRefusedByItsCode(line: String) throws {
        #expect(try answer(line) == "ERR 83886355 unknown command\n")
    }

    @Test(arguments: ["", "# a comment"])
    func aCommentAndAnEmptyLineTakeNoAnswer(line: String) throws {
        #expect(try answer(line).isEmpty)
    }

    @Test(arguments: ["SETTIMEOUT", "SETTIMEOUT 0", "SETTIMEOUT -1", "SETTIMEOUT soon"])
    func aWaitOfNoSecondsIsRefused(line: String) throws {
        #expect(try answer(line) == "ERR 83886360 invalid parameter\n")
    }

    @Test func onlyByeEndsTheExchange() {
        #expect(session.reply(to: Array("BYE".utf8)).ends)
        #expect(!session.reply(to: Array("RESET".utf8)).ends)
        #expect(!session.reply(to: Array("NOPE".utf8)).ends)
    }

    @Test func theServerSpeaksFirstAndEndsAfterBye() throws {
        #expect(try served("GETINFO flavor\nBYE\nGETINFO pid\n") == "OK\nD pinward\nS FEATURES tabbing\nOK\nOK\n")
    }

    @Test func theServerEndsWithItsInput() throws {
        #expect(try served("SETPROMPT PIN\n") == "OK\nOK\n")
    }

    private func answer(_ line: String) throws -> String {
        try #require(session.reply(to: Array(line.utf8)).text)
    }

    /// What the server writes where its input holds `lines` and ends.
    private func served(_ lines: String) throws -> String? {
        let input = Pipe()
        let output = Pipe()
        try input.fileHandleForWriting.write(contentsOf: Data(lines.utf8))
        try input.fileHandleForWriting.close()
        session.serve(
            LineChannel(
                input: input.fileHandleForReading.fileDescriptor, output: output.fileHandleForWriting.fileDescriptor))
        try output.fileHandleForWriting.close()
        return String(bytes: try output.fileHandleForReading.readToEnd() ?? Data(), encoding: .utf8)
    }
}

extension Reply {
    var text: String? { bytes.withBytes { String(bytes: $0, encoding: .utf8) } }
}
