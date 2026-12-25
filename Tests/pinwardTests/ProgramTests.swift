import Foundation
import Testing

@testable import PinwardCore

/// The built program's calls that serve no protocol.
@Suite struct ProgramTests {
    @Test func versionPrintsTheVersionAndExitsZero() throws {
        #expect(try run(["--version"]) == Outcome(status: .success, output: "pinward \(Version.current)\n"))
    }

    @Test func aWrongCallPrintsTheUsageAsAnErrorAndExitsTwo() throws {
        #expect(try run(["--version", "extra"]) == Outcome(status: .usage, errors: Cli.usage))
    }

    @Test func forgetDeletesWhatIsStoredInTheUsersHome() throws {
        let home = try ProgramHome(storing: "a sealed PIN")
        let outcome = Outcome(status: .success, output: "pinward keeps no PIN on this Mac now\n")
        #expect(try run(["forget"], home) == outcome)
        #expect(try !home.holdsPin)
    }

    /// Runs the program to its end. It reads the output after the end, so the output must fit in a
    /// pipe's buffer.
    private func run(_ arguments: [String], _ home: ProgramHome? = nil) throws -> Outcome {
        let program = try BuiltProgram(arguments, home: home)
        let end = program.end()
        try #require(end.reason == .exit, "pinward ended by signal \(end.status)")
        return Outcome(
            status: try #require(ExitStatus(rawValue: end.status)),
            output: try text(program.output),
            errors: try text(program.errors))
    }

    private func text(_ pipe: Pipe) throws -> String {
        let data = try pipe.fileHandleForReading.readToEnd() ?? Data()
        return try #require(String(data: data, encoding: .utf8))
    }
}
