import Foundation

/// The sealed PINs, a file a card, in the user's Library.
package struct PinStore {
    private let directory: URL

    /// The store under a user's home.
    package init(home: URL) {
        directory = home.appending(path: "Library/Application Support/pinward", directoryHint: .isDirectory)
    }

    /// The card's stored PIN, or nil where it has none. Throws where its file is there and cannot be
    /// read.
    func pin(of serial: CardSerial) throws -> SealedPin? {
        let contents: Data
        do {
            contents = try Data(contentsOf: file(of: serial))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
        return try JSONDecoder().decode(SealedPin.self, from: contents)
    }

    /// Stores the card's PIN in place of an older one. A crash leaves the older one or the new one,
    /// never a part.
    func keep(_ pin: SealedPin, of serial: CardSerial) throws {
        try FileManager.default.createDirectory(
            at: directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let file = file(of: serial)
        let draft = file.appendingPathExtension("new")
        // Foundation's own atomic write gives the file its mode only once it is written.
        let descriptor = open(draft.path, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw Self.lastError() }
        let handle = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
        try handle.write(contentsOf: JSONEncoder().encode(pin))
        try handle.synchronize()
        guard rename(draft.path, file.path) == 0 else { throw Self.lastError() }
    }

    /// Deletes the card's stored PIN, where it has one.
    func delete(_ serial: CardSerial) throws {
        try remove(file(of: serial))
    }

    /// Deletes each card's stored PIN.
    func deleteAll() throws {
        try remove(directory)
    }

    private func file(of serial: CardSerial) -> URL {
        directory.appending(component: serial.text + ".json", directoryHint: .notDirectory)
    }

    private func remove(_ url: URL) throws {
        do {
            try FileManager.default.removeItem(at: url)
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
            // Nothing is stored there.
        }
    }

    private static func lastError() -> any Error {
        NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
    }
}
