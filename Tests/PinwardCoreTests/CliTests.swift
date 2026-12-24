import Testing

@testable import PinwardCore

@Suite struct CliTests {
    @Test func versionPrintsTheVersionAndExitsZero() {
        #expect(Cli.run(["--version"]) == Outcome(status: .success, output: "pinward \(Version.current)\n"))
    }

    // gpg's agent starts a pinentry with no argument or with `--display VALUE`, so no test holds
    // either among the wrong calls.
    @Test(arguments: [
        ["--help"],
        ["extra"],
        ["--version", "extra"],
        ["extra", "--version"],
    ])
    func anyOtherCallExitsTwoWithTheUsage(arguments: [String]) {
        #expect(Cli.run(arguments) == Outcome(status: .usage, errors: "usage: pinward --version\n"))
    }

    @Test func theStatusesAreZeroOneAndTwo() {
        #expect(ExitStatus.success.rawValue == 0)
        #expect(ExitStatus.failure.rawValue == 1)
        #expect(ExitStatus.usage.rawValue == 2)
    }
}
