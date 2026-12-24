import Testing

@testable import PinwardCore

@Suite struct CliTests {
    @Test func versionPrintsTheVersionAndExitsZero() {
        let outcome = Outcome(status: .success, output: "pinward \(Version.current)\n")
        #expect(Cli.call(["--version"]) == .finished(outcome))
    }

    @Test(arguments: [[], ["--display", ":0"], ["--display", ""]])
    func theAgentsCallsServeTheProtocol(arguments: [String]) {
        #expect(Cli.call(arguments) == .serve)
    }

    @Test(arguments: [
        ["--help"],
        ["extra"],
        ["--version", "extra"],
        ["extra", "--version"],
        ["--display"],
        ["--display", ":0", "extra"],
    ])
    func anyOtherCallExitsTwoWithTheUsage(arguments: [String]) {
        let usage = """
            usage: pinward [--display VALUE]
                   pinward --version

            gpg's agent starts pinward by the first form, as its pinentry-program.

            """
        #expect(Cli.call(arguments) == .finished(Outcome(status: .usage, errors: usage)))
    }

    @Test func theStatusesAreZeroOneAndTwo() {
        #expect(ExitStatus.success.rawValue == 0)
        #expect(ExitStatus.failure.rawValue == 1)
        #expect(ExitStatus.usage.rawValue == 2)
    }
}
