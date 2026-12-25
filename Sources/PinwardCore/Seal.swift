import Foundation

/// What seals a card's PIN and asks the user to release it: this Mac's Secure Enclave with the
/// system's sheet in the program, and a script in the tests. It alone reads the bytes that it gives.
@MainActor package protocol Seal {
    /// Seals `pin` to a new key, with no question to the user. The card's serial is bound to it, so
    /// that the file of one card opens as no other's.
    func seal(_ pin: SecretBytes, of serial: CardSerial) throws -> Data

    /// Asks the user, waits, and opens the PIN. Bytes that no `seal` gave end as `failed`, with no
    /// question to the user.
    func release(_ request: ReleaseRequest) -> Release
}

/// A stored PIN to release, and what the user is told of it.
package struct ReleaseRequest: Equatable {
    package var serial: CardSerial
    /// What `Seal.seal` gave for the card.
    package var sealed: Data
    /// The process that asked gpg's agent.
    package var client: Int32?
    /// The seconds after which a question that nobody answers closes.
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
