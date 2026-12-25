import Testing

@testable import PinwardCore

@Suite struct EntryTests {
    private let typedOnce = Entry(label: "PIN")
    private let typedTwice = Entry(
        label: "Passphrase:", repeated: Entry.Repeat(label: "Repeat:", mismatch: "does not match - try again"))

    @Test func anEntryTypedOnceIsTaken() {
        #expect(typedOnce.refusal(of: SecretBytes("123456"), repeated: SecretBytes(""), keep: false) == nil)
    }

    @Test func aRepeatThatMatchesIsTaken() {
        #expect(typedTwice.refusal(of: SecretBytes("abc"), repeated: SecretBytes("abc"), keep: false) == nil)
    }

    @Test(arguments: ["abd", "ab", "abcd", ""])
    func aRepeatThatDiffersIsRefusedByTheAgentsText(second: String) {
        let refusal = typedTwice.refusal(of: SecretBytes("abc"), repeated: SecretBytes(second), keep: false)
        #expect(refusal == "does not match - try again")
    }

    // scdaemon counts bytes, and an accented letter has two.
    @Test(arguments: [("", false), ("12345", false), ("äb12", false), ("123456", true), ("äb123", true)])
    func aPinToKeepHasTheLengthThatTheCardTakes(pin: String, isTaken: Bool) {
        let refusal = typedOnce.refusal(of: SecretBytes(pin), repeated: SecretBytes(""), keep: true)
        #expect(refusal == (isTaken ? nil : "The card takes a PIN of 6 characters or more"))
        #expect(typedOnce.refusal(of: SecretBytes(pin), repeated: SecretBytes(""), keep: false) == nil)
    }

    // gpg's agent counts bytes, and an accented letter has two.
    @Test(arguments: [
        (.cardPin, String(repeating: "1", count: 88)), (.cardPin, String(repeating: "ä", count: 44)),
        (.passphrase, String(repeating: "a", count: 255)), (.passphrase, String(repeating: "%", count: 255)),
    ] as [(EntryLimit, String)])
    func anEntryLongerThanTheAgentTakesIsRefused(limit: EntryLimit, longest: String) {
        let entry = Entry(label: "PIN", limit: limit)
        for keep in [false, true] {
            #expect(entry.refusal(of: SecretBytes(longest), repeated: SecretBytes(""), keep: keep) == nil)
            let refusal = entry.refusal(of: SecretBytes(longest + "1"), repeated: SecretBytes(""), keep: keep)
            #expect(refusal == "This is longer than the \(limit.rawValue) bytes that pinward sends to gpg's agent")
        }
    }

    // The agent refuses a second data line, and a line of the protocol holds 1000 bytes.
    @Test func theLongestEntryFitsOnOneLine() {
        let longest = SecretBytes(String(repeating: "%", count: EntryLimit.passphrase.rawValue))
        #expect("D ".utf8.count + PercentCode.encodedCount(longest) <= 1000)
    }
}
