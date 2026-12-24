/// What a call prints on each stream and the status it exits with.
package struct Outcome: Equatable {
    package var status: ExitStatus
    package var output = ""
    package var errors = ""
}

/// The command line, as a function of its arguments, so that a test calls it with no process.
package enum Cli {
    static let usage = "usage: pinward --version\n"

    /// Runs the call. `arguments` leaves out the program's name.
    package static func run(_ arguments: [String]) -> Outcome {
        if arguments == ["--version"] {
            return Outcome(status: .success, output: "pinward \(Version.current)\n")
        }
        return Outcome(status: .usage, errors: usage)
    }
}
