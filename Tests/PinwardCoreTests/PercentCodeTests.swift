import Foundation
import Testing

@testable import PinwardCore

@Suite struct PercentCodeTests {
    @Test(arguments: [
        ("Please unlock the card%0A%0ANumber", "Please unlock the card\n\nNumber"),
        ("100%25", "100%"),
        ("%c3%A4", "ä"),
        ("50% of", "50% of"),
        ("50%2", "50%2"),
        ("50%", "50%"),
        ("a+b", "a+b"),
        ("", ""),
    ])
    func aTextIsDecoded(line: String, text: String) {
        #expect(PercentCode.decode(line.utf8) == text)
    }

    @Test func theBytesThatEndALineAndThePercentSignAreEncoded() {
        let text = SecretBytes("a%b\r\nä")
        let line = SecretBytes(capacity: PercentCode.encodedCount(text))
        PercentCode.encode(text, into: line)
        #expect(line.withBytes { String(bytes: $0, encoding: .utf8) } == "a%25b%0D%0Aä")
        #expect(line.count == PercentCode.encodedCount(text))
    }
}
