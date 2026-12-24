import Testing

@testable import PinwardCore

@Suite struct ButtonLabelTests {
    @Test(arguments: [
        ("_OK", "OK"),
        ("Do _not trust", "Do not trust"),
        ("_Yes _really", "Yes really"),
        ("Allow", "Allow"),
        ("a__b", "a_b"),
        ("end_", "end_"),
        ("", ""),
    ])
    func theTitleShowsNoMarkAndOneUnderscoreForTwo(label: String, title: String) {
        #expect(ButtonLabel(label).title == title)
    }

    @Test(arguments: [("_OK", "O"), ("Do _not trust", "n"), ("_Yes _really", "Y"), ("a__b_c", "c")])
    func theFirstMarkedLetterIsTheShortcut(label: String, shortcut: Character) {
        #expect(ButtonLabel(label).shortcut == shortcut)
    }

    @Test(arguments: ["Allow", "a__b", "end_", ""])
    func aLabelWithNoMarkedLetterHasNoShortcut(label: String) {
        #expect(ButtonLabel(label).shortcut == nil)
    }
}
