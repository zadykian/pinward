import Foundation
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
        ["forget", "extra"],
    ])
    func anyOtherCallExitsTwoWithTheUsage(arguments: [String]) {
        let usage = """
            usage: pinward [--display VALUE]
                   pinward forget
                   pinward --version

            gpg's agent starts pinward by the first form, as its pinentry-program.
            forget deletes each PIN that pinward keeps on this Mac.

            """
        #expect(Cli.call(arguments) == .finished(Outcome(status: .usage, errors: usage)))
    }

    @MainActor @Test func forgetDeletesEachStoredPin() throws {
        #expect(Cli.call(["forget"]) == .forget)
        let scripts = try ScriptedVault()
        scripts.keep("123456")
        scripts.keep("654321", for: "0006 12345678")
        #expect(scripts.home.files?.count == 2)
        for _ in 1...2 {
            let outcome = Outcome(status: .success, output: "pinward keeps no PIN on this Mac now\n")
            #expect(Cli.forget(scripts.home.store) == outcome)
            #expect(scripts.home.files == nil)
        }
    }

    // A file in the place of a directory stands for each error of the system's.
    @Test func aFailedForgetExitsOneWithItsReason() throws {
        let home = try TemporaryHome()
        try Data().write(to: home.url.appending(component: "Library"))
        let outcome = Cli.forget(home.store)
        #expect(outcome.status == .failure)
        #expect(outcome.output.isEmpty)
        #expect(outcome.errors.hasPrefix("pinward: the stored PINs remain: "))
        #expect(outcome.errors.hasSuffix("\n"))
    }

    @Test func theStatusesAreZeroOneAndTwo() {
        #expect(ExitStatus.success.rawValue == 0)
        #expect(ExitStatus.failure.rawValue == 1)
        #expect(ExitStatus.usage.rawValue == 2)
    }
}
