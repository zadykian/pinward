import Foundation

/// A home for the built program, deleted with it, so that no test reads or deletes a stored PIN of
/// the person who runs the tests.
final class ProgramHome {
    let url = FileManager.default.temporaryDirectory
        .appending(component: "pinward-\(UUID().uuidString)", directoryHint: .isDirectory)
    private let pin: URL

    /// A home that holds `text` as the stored PIN of the card 12 345 678.
    init(storing text: String) throws {
        let directory = url.appending(path: "Library/Application Support/pinward", directoryHint: .isDirectory)
        pin = directory.appending(component: "12 345 678.json")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data(text.utf8).write(to: pin)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    var holdsPin: Bool { FileManager.default.fileExists(atPath: pin.path) }
}
