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

    // A line holds 1000 bytes, two of them "D ", and a percent sign takes three.
    @Test(arguments: [("a", 998), ("%", 332)])
    func anEntryLongerThanOneDataLineIsRefused(character: String, most: Int) {
        let longest = SecretBytes(String(repeating: character, count: most))
        let longer = SecretBytes(String(repeating: character, count: most + 1))
        #expect(typedOnce.refusal(of: longest, repeated: SecretBytes(""), keep: false) == nil)
        let refusal = typedOnce.refusal(of: longer, repeated: SecretBytes(""), keep: false)
        #expect(refusal == "This is longer than gpg's agent takes")
    }
}
