import Foundation
import Testing

@testable import PinwardCore

@Suite struct LineChannelTests {
    private let input = Pipe()
    private let output = Pipe()

    private var channel: LineChannel {
        LineChannel(
            input: input.fileHandleForReading.fileDescriptor, output: output.fileHandleForWriting.fileDescriptor)
    }

    @Test func eachLineComesAloneWithoutItsEnd() throws {
        try input.fileHandleForWriting.write(contentsOf: Data("GETINFO pid\nBYE\r\n\n".utf8))
        try input.fileHandleForWriting.close()
        let channel = channel
        #expect(channel.receive() == Array("GETINFO pid".utf8))
        #expect(channel.receive() == Array("BYE".utf8))
        #expect(channel.receive() == [])
        #expect(channel.receive() == nil)
    }

    @Test func aLineLongerThanOneReadComesWhole() throws {
        let line = "SETDESC " + String(repeating: "a", count: 3000)
        try input.fileHandleForWriting.write(contentsOf: Data((line + "\n").utf8))
        #expect(channel.receive() == Array(line.utf8))
    }

    @Test func aLineThatTheInputCutsIsNone() throws {
        try input.fileHandleForWriting.write(contentsOf: Data("GETP".utf8))
        try input.fileHandleForWriting.close()
        #expect(channel.receive() == nil)
    }

    @Test func whatIsSentReachesTheOutputAndIsWiped() throws {
        let bytes = SecretBytes("D 123456\nOK\n")
        let place = bytes.withBytes { $0 }
        #expect(channel.send(bytes))
        #expect(place.allSatisfy { $0 == 0 })
        try output.fileHandleForWriting.close()
        #expect(try output.fileHandleForReading.readToEnd() == Data("D 123456\nOK\n".utf8))
    }
}
