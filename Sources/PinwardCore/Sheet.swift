import Foundation

/// What asks the user to release a stored PIN: the system's sheet in the program, and a script in
/// the tests.
@MainActor package protocol Sheet {
    /// Asks, waits for the user, and opens the PIN.
    func release(_ request: ReleaseRequest) -> Release
}

/// A stored PIN to release, and what the sheet says of it.
package struct ReleaseRequest: Equatable {
    package var serial: CardSerial
    package var sealed: SealedPin
    /// The process that asked gpg's agent.
    package var client: Int32?
    /// The seconds after which a sheet that nobody answers closes.
    package var timeout: TimeInterval

    /// Why the sheet asks. The system names pinward itself in the sheet's title.
    package func reason(clientName: String?) -> String {
        let reason = "release the PIN of the card \(serial.text)"
        guard let client else { return reason }
        guard let clientName else { return "\(reason) for the process \(client)" }
        return "\(reason) for \(clientName), process \(client)"
    }
}

/// How a request ended.
package enum Release {
    /// The PIN, which the caller wipes.
    case released(SecretBytes)
    case canceled
    /// gpg's agent sent SIGINT, as its client is gone.
    case interrupted
    case timedOut
    /// No sheet showed, as the program runs outside a window session.
    case noWindowSession
    /// The sheet ended with no consent, for this reason. The next one may open the PIN.
    case sheetFailed(String)
    /// The key did not open the PIN, for this reason.
    case failed(String)
}
