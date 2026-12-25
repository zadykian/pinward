import os

/// The system's log, which the README says how to read.
enum SystemLog {
    static func report(_ message: String) {
        Logger(subsystem: "pinward", category: "dialog").error("\(message, privacy: .public)")
    }
}
