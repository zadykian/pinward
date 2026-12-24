/// What a call prints on each stream and the status it exits with.
package struct Outcome: Equatable {
    package var status: ExitStatus
    package var output = ""
    package var errors = ""
}

/// The command line, as a function of its arguments, so that a test calls it with no process.
package enum Cli {
    package enum Call: Equatable {
        /// Answers gpg's agent on the standard streams.
        case serve
        /// Deletes the stored PINs.
        case forget
        case finished(Outcome)
    }

    static let usage = """
        usage: pinward [--display VALUE]
               pinward forget
               pinward --version

        gpg's agent starts pinward by the first form, as its pinentry-program.
        forget deletes each PIN that pinward keeps on this Mac.

        """

    /// What `arguments` call for. They leave out the program's name.
    package static func call(_ arguments: [String]) -> Call {
        // gpg's agent names its X display where it has one. A Mac's window session needs none.
        if arguments.isEmpty || (arguments.count == 2 && arguments[0] == "--display") { return .serve }
        if arguments == ["forget"] { return .forget }
        if arguments == ["--version"] {
            return .finished(Outcome(status: .success, output: "pinward \(Version.current)\n"))
        }
        return .finished(Outcome(status: .usage, errors: usage))
    }

    /// Deletes the PINs of `store`. A store that holds none is no failure.
    package static func forget(_ store: PinStore) -> Outcome {
        do {
            try store.deleteAll()
            return Outcome(status: .success, output: "pinward keeps no PIN on this Mac now\n")
        } catch {
            let reason = error.localizedDescription
            return Outcome(status: .failure, errors: "pinward: the stored PINs remain: \(reason)\n")
        }
    }
}
