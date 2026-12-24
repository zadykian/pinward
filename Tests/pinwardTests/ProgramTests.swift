import Foundation
import Testing

@testable import PinwardCore

/// The built program, reached through pipes, as gpg's agent reaches a pinentry.
@Suite struct ProgramTests {
    @Test func versionPrintsTheVersionAndExitsZero() throws {
        #expect(try run(["--version"]) == Outcome(status: .success, output: "pinward \(Version.current)\n"))
    }

    @Test func aWrongCallPrintsTheUsageAsAnErrorAndExitsTwo() throws {
        #expect(try run(["--version", "extra"]) == Outcome(status: .usage, errors: Cli.usage))
    }

    /// Runs the program to its end. One that runs past 30 seconds is killed, and fails the test.
    /// It reads the output after the end, so the output must fit in a pipe's buffer.
    private func run(_ arguments: [String]) throws -> Outcome {
        let output = Pipe()
        let errors = Pipe()
        let ended = DispatchSemaphore(value: 0)
        let process = Process()
        process.executableURL = Self.program
        process.arguments = arguments
        process.environment = [:]
        process.standardInput = Pipe()
        process.standardOutput = output
        process.standardError = errors
        process.terminationHandler = { _ in ended.signal() }
        try process.run()
        if ended.wait(timeout: .now() + 30) == .timedOut {
            kill(process.processIdentifier, SIGKILL)
        }
        process.waitUntilExit()
        try #require(process.terminationReason == .exit, "pinward ended by signal \(process.terminationStatus)")
        return Outcome(
            status: try #require(ExitStatus(rawValue: process.terminationStatus)),
            output: try text(output),
            errors: try text(errors))
    }

    private func text(_ pipe: Pipe) throws -> String {
        let data = try pipe.fileHandleForReading.readToEnd() ?? Data()
        return try #require(String(data: data, encoding: .utf8))
    }

    /// The pinward that the package built, beside the tests' bundle, where SwiftPM puts both.
    private static var program: URL {
        let bundle = Bundle(for: BundleMarker.self).bundleURL
        let directory = bundle.pathExtension == "xctest" ? bundle.deletingLastPathComponent() : bundle
        return directory.appending(component: "pinward")
    }
}

/// A class of the tests' bundle, by which Foundation finds the bundle.
private final class BundleMarker {}
