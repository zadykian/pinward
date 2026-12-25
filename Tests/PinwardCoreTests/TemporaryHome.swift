import Foundation

@testable import PinwardCore

/// A user's home for one test, deleted with it.
final class TemporaryHome {
    let url = FileManager.default.temporaryDirectory
        .appending(component: "pinward-\(UUID().uuidString)", directoryHint: .isDirectory)
    var store: PinStore { PinStore(home: url) }
    /// Where the stored PINs are, written out here alone: a store that moves loses sight of them.
    var directory: URL { url.appending(path: "Library/Application Support/pinward", directoryHint: .isDirectory) }

    init() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    /// The names of the stored files, or nil where nothing is stored yet.
    var files: [String]? {
        try? FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
    }

    func mode(_ file: URL) throws -> Int? {
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        return (attributes[.posixPermissions] as? NSNumber)?.intValue
    }

    /// Sets the mode of the directory of the stored PINs. At `0o500` nobody but root stores or deletes
    /// one there.
    func setMode(_ mode: Int) throws {
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: directory.path)
    }

    /// Puts a directory where the PIN of the card `serial` would be, which no read opens as a file.
    func block(_ serial: String) throws {
        try FileManager.default.createDirectory(
            at: directory.appending(component: "\(serial).json"), withIntermediateDirectories: true)
    }
}
