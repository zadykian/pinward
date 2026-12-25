import Foundation

/// The pinward that the package built, beside the tests' bundle, where SwiftPM puts both. A run past
/// 30 seconds is killed, so that a program that hangs fails its test.
final class BuiltProgram {
    /// How a run ended.
    struct End: Equatable {
        static let success = End(reason: .exit, status: 0)

        var reason: Process.TerminationReason
        var status: Int32
    }

    let process = Process()
    let input = Pipe()
    let output = Pipe()
    let errors = Pipe()

    /// Starts the program, with `home` as its whole environment and no signal blocked. A test's thread
    /// blocks signals, and a program that it starts would too.
    init(_ arguments: [String] = [], home: ProgramHome? = nil) throws {
        let bundle = Bundle(for: Self.self).bundleURL
        let directory = bundle.pathExtension == "xctest" ? bundle.deletingLastPathComponent() : bundle
        process.executableURL = directory.appending(component: "pinward")
        process.arguments = arguments
        process.environment = home.map { ["HOME": $0.url.path] } ?? [:]
        process.standardInput = input
        process.standardOutput = output
        process.standardError = errors
        // A write to a program that has ended fails, and does not end the tests.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        var none = sigset_t()
        var blocked = sigset_t()
        sigemptyset(&none)
        pthread_sigmask(SIG_SETMASK, &none, &blocked)
        defer { pthread_sigmask(SIG_SETMASK, &blocked, nil) }
        try process.run()
        DispatchQueue.global().asyncAfter(deadline: .now() + 30) { [process] in
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
        }
    }

    deinit {
        if process.isRunning { kill(process.processIdentifier, SIGKILL) }
    }

    /// Waits for the program's end.
    func end() -> End {
        process.waitUntilExit()
        return End(reason: process.terminationReason, status: process.terminationStatus)
    }
}
