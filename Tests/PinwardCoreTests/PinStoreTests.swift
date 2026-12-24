import Foundation
import Testing

@testable import PinwardCore

@Suite struct PinStoreTests {
    private let home: TemporaryHome
    private let serial: CardSerial
    private let other: CardSerial

    init() throws {
        home = try TemporaryHome()
        serial = try #require(CardSerial("12 345 678"))
        other = try #require(CardSerial("0006 12345678"))
    }

    @Test func eachCardHasItsOwnPin() throws {
        #expect(try home.store.pin(of: serial) == nil)
        try home.store.keep(sealed("a"), of: serial)
        #expect(try home.store.pin(of: serial) == sealed("a"))
        #expect(try home.store.pin(of: other) == nil)
        try home.store.keep(sealed("b"), of: other)
        try home.store.keep(sealed("c"), of: serial)
        #expect(try home.store.pin(of: serial) == sealed("c"))
        #expect(try home.store.pin(of: other) == sealed("b"))
        #expect(home.files == ["0006 12345678.json", "12 345 678.json"])
    }

    @Test func theUserAloneReadsWhatIsStored() throws {
        try home.store.keep(sealed("a"), of: serial)
        #expect(try home.mode(home.directory) == 0o700)
        #expect(try home.mode(home.directory.appending(component: "12 345 678.json")) == 0o600)
    }

    @Test func aHalfWrittenFileFromACrashIsNoStoredPin() throws {
        try home.store.keep(sealed("a"), of: serial)
        let draft = home.directory.appending(component: "12 345 678.json.new")
        try Data("{".utf8).write(to: draft)
        #expect(try home.store.pin(of: serial) == sealed("a"))
        try home.store.keep(sealed("b"), of: serial)
        #expect(try home.store.pin(of: serial) == sealed("b"))
        #expect(home.files == ["12 345 678.json"])
    }

    @Test func aFileThatHoldsNoSealedPinIsAnError() throws {
        try home.write("{}", for: "12 345 678")
        #expect(throws: DecodingError.self) { try home.store.pin(of: serial) }
    }

    @Test func aDeletedPinIsGoneAndASecondDeletionIsNoError() throws {
        try home.store.delete(serial)
        try home.store.keep(sealed("a"), of: serial)
        try home.store.keep(sealed("b"), of: other)
        for _ in 1...2 {
            try home.store.delete(serial)
            #expect(home.files == ["0006 12345678.json"])
        }
    }

    @Test func allPinsAreDeletedWithTheirDirectory() throws {
        try home.store.keep(sealed("a"), of: serial)
        try home.store.keep(sealed("b"), of: other)
        for _ in 1...2 {
            try home.store.deleteAll()
            #expect(home.files == nil)
        }
        #expect(FileManager.default.fileExists(atPath: home.directory.deletingLastPathComponent().path))
    }

    private func sealed(_ text: String) -> SealedPin {
        SealedPin(key: Data(text.utf8), encapsulatedKey: Data([0, 255]), ciphertext: Data())
    }
}
