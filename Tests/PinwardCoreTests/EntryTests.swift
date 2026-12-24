import Testing

@testable import PinwardCore

@Suite struct EntryTests {
    private let typedOnce = Entry(label: "PIN")
    private let typedTwice = Entry(
        label: "Passphrase:", repeated: Entry.Repeat(label: "Repeat:", mismatch: "does not match - try again"))

    @Test func anEntryTypedOnceIsTaken() {
        #expect(typedOnce.refusal(of: SecretBytes("123456"), repeated: SecretBytes("")) == nil)
    }

    @Test func aRepeatThatMatchesIsTaken() {
        #expect(typedTwice.refusal(of: SecretBytes("abc"), repeated: SecretBytes("abc")) == nil)
    }

    @Test(arguments: ["abd", "ab", "abcd", ""])
    func aRepeatThatDiffersIsRefusedByTheAgentsText(second: String) {
        let refusal = typedTwice.refusal(of: SecretBytes("abc"), repeated: SecretBytes(second))
        #expect(refusal == "does not match - try again")
    }

    // A line holds 1000 bytes, two of them "D ", and a percent sign takes three.
    @Test(arguments: [("a", 998), ("%", 332)])
    func anEntryLongerThanOneDataLineIsRefused(character: String, most: Int) {
        let longest = SecretBytes(String(repeating: character, count: most))
        let longer = SecretBytes(String(repeating: character, count: most + 1))
        #expect(typedOnce.refusal(of: longest, repeated: SecretBytes("")) == nil)
        #expect(typedOnce.refusal(of: longer, repeated: SecretBytes("")) == "This is longer than gpg's agent takes")
    }
}
