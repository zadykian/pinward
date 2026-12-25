import CoreGraphics
import Foundation
import Testing

@testable import PinwardCore

/// The built program as gpg's agent talks to it, through pipes, with a panel on the screen. One
/// after another, as the panels would take the keyboard from each other.
@Suite(.serialized) struct ServedProgramTests {
    // What GnuPG 2.5.24 sends before each prompt.
    private let start = [
        "OPTION no-grab",
        "OPTION ttytype=xterm-256color",
        "OPTION lc-ctype=en_US.UTF-8",
        "OPTION lc-messages=en_US.UTF-8",
        "OPTION allow-external-password-cache",
        "OPTION default-ok=_OK",
        "OPTION default-cancel=_Cancel",
        "OPTION default-prompt=PIN:",
        "OPTION touch-file=/tmp/S.gpg-agent",
        "OPTION owner=501/501 mac.local",
    ]

    @Test(arguments: [[], ["--display", ":0"]])
    func theProgramSpeaksFirstAndTakesTheOptions(arguments: [String]) throws {
        let agent = try Agent(arguments)
        #expect(agent.reply() == ["OK"])
        for line in start { #expect(agent.ask(line) == ["OK"]) }
        #expect(agent.ask("GETINFO flavor") == ["D pinward", "S FEATURES tabbing", "OK"])
        #expect(agent.ask("GETINFO pid") == ["D \(agent.program.process.processIdentifier)", "OK"])
        #expect(agent.ask("BYE") == ["OK"])
        #expect(agent.program.end() == .success)
    }

    @Test func aDialogThatNobodyAnswersTimesOutAndTheNextOneOpens() throws {
        let agent = try Agent()
        #expect(agent.reply() == ["OK"])
        // Long enough for a slow runner to see the panel.
        #expect(agent.ask("SETTIMEOUT 3") == ["OK"])
        #expect(agent.ask("SETDESC Please unlock the card%0A%0ANumber: 12 345 678") == ["OK"])
        for text in ["", "Bad PIN (try 2 of 3)"] {
            #expect(agent.ask("SETERROR \(text)") == ["OK"])
            agent.send("GETPIN")
            try #require(agent.waits(forAWindow: true))
            #expect(agent.reply() == ["ERR 83886142 nobody answered in time"])
            #expect(agent.waits(forAWindow: false))
        }
        #expect(agent.ask("BYE") == ["OK"])
        #expect(agent.program.end() == .success)
    }

    // The system draws its sheet itself: a window of the program's own is the typed dialog.
    @Test func aStoredPinThatDoesNotOpenIsTyped() throws {
        let home = try ProgramHome(storing: "no sealed PIN")
        let agent = try Agent(home: home)
        #expect(agent.reply() == ["OK"])
        for line in card() { #expect(agent.ask(line).last == "OK") }
        agent.send("GETPIN")
        try #require(agent.waits(forAWindow: true))
        #expect(agent.reply() == ["ERR 83886142 nobody answered in time"])
        #expect(try home.holdsPin)
    }

    @Test func remainingAttemptsDeleteAStoredPinOnDisk() throws {
        let home = try ProgramHome(storing: "no sealed PIN")
        let agent = try Agent(home: home)
        #expect(agent.reply() == ["OK"])
        for line in card(after: "%0A%0ARemaining attempts: 2") { #expect(agent.ask(line).last == "OK") }
        agent.send("GETPIN")
        try #require(agent.waits(forAWindow: true))
        #expect(try !home.holdsPin)
        kill(agent.program.process.processIdentifier, SIGINT)
        #expect(agent.reply() == ["ERR 83886179 canceled"])
    }

    /// The lines of the prompt for the user PIN of the card that `ProgramHome` stores one for.
    private func card(after: String = "") -> [String] {
        start + [
            "SETTIMEOUT 3",
            "SETKEYINFO --clear",
            "SETDESC Please unlock the card%0A%0A\u{1E}Number\u{1F}: 12 345 678%0AHolder\u{1F}: Ann\(after)",
            "SETPROMPT PIN",
        ]
    }

    @Test func anInterruptEndsAnOpenQuestion() throws {
        let agent = try Agent()
        #expect(agent.reply() == ["OK"])
        #expect(agent.ask("SETDESC Insert the card") == ["OK"])
        agent.send("CONFIRM")
        try #require(agent.waits(forAWindow: true))
        kill(agent.program.process.processIdentifier, SIGINT)
        #expect(agent.reply() == ["ERR 83886179 canceled"])
        // The program now waits on its input: the panel must go with no more work of the program's.
        #expect(agent.waits(forAWindow: false))
        #expect(agent.ask("BYE") == ["OK"])
        #expect(agent.program.end() == .success)
    }

    @Test func theEndOfTheInputEndsTheProgram() throws {
        let agent = try Agent()
        #expect(agent.reply() == ["OK"])
        try agent.program.input.fileHandleForWriting.close()
        #expect(agent.program.end() == .success)
    }
}

/// The agent's side of the pipes.
private final class Agent {
    let program: BuiltProgram
    private let channel: LineChannel

    init(_ arguments: [String] = [], home: ProgramHome? = nil) throws {
        program = try BuiltProgram(arguments, home: home)
        channel = LineChannel(
            input: program.output.fileHandleForReading.fileDescriptor,
            output: program.input.fileHandleForWriting.fileDescriptor)
    }

    func ask(_ line: String) -> [String] {
        send(line)
        return reply()
    }

    func send(_ line: String) {
        _ = channel.send(SecretBytes(line + "\n"))
    }

    /// The lines up to `OK` or `ERR`, or up to the program's end.
    func reply() -> [String] {
        var lines: [String] = []
        while let bytes = channel.receive() {
            let line = String(bytes: bytes, encoding: .utf8) ?? ""
            lines.append(line)
            if line == "OK" || line.hasPrefix("ERR ") { break }
        }
        return lines
    }

    /// Waits until the program has a window on the screen, or has none. False after 10 seconds.
    func waits(forAWindow shown: Bool) -> Bool {
        let deadline = Date(timeIntervalSinceNow: 10)
        while true {
            let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
            let owners = windows.compactMap { $0[kCGWindowOwnerPID as String] as? Int32 }
            if owners.contains(program.process.processIdentifier) == shown { return true }
            guard Date() < deadline else { return false }
            Thread.sleep(forTimeInterval: 0.02)
        }
    }
}
