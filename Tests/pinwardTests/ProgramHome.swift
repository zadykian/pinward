import Foundation
import Testing

@testable import PinwardCore

/// A home for the built program, deleted with it, so that no test reads or deletes a stored PIN of
/// the person who runs the tests.
final class ProgramHome {
    let url = FileManager.default.temporaryDirectory
        .appending(component: "pinward-\(UUID().uuidString)", directoryHint: .isDirectory)
    private let store: PinStore
    private let serial: CardSerial

    /// A home that holds `text` as the stored PIN of the card 12 345 678.
    init(storing text: String) throws {
        store = PinStore(home: url)
        serial = try #require(CardSerial("12 345 678"))
        try store.keep(Data(text.utf8), of: serial)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    var holdsPin: Bool {
        get throws { try store.pin(of: serial) != nil }
    }
}
