import Testing

@testable import PinwardCore

@Suite struct CardPromptTests {
    private static let number = "\u{1E}Number\u{1F}: 12 345 678"
    private static let block = number + "\nHolder\u{1F}: Ann Example"

    @Test(arguments: [
        ("12 345 678", block),
        ("12 345 678", number + "\nHolder\u{1F}: "),
        ("12 345 678", block + "\nCounter\u{1F}: 7"),
        ("0006 12345678", "\u{1E}Number\u{1F}: 0006 12345678\nHolder\u{1F}: "),
        ("FFFE 1A2B3C4D", "\u{1E}Number\u{1F}: FFFE 1A2B3C4D\nHolder\u{1F}: "),
    ])
    func theUserPinsPromptNamesItsCard(serial: String, block: String) {
        let prompt = prompt("Please unlock the card\n\n" + block)
        #expect(prompt?.serial.text == serial)
        #expect(prompt?.isRefused == false)
    }

    @Test(arguments: ["Remaining attempts: 2", "Verbliebene Versuche: 1", "?"])
    func anyTextAfterTheBlockTellsOfARefusedPin(text: String) {
        for block in [Self.block, Self.block + "\nCounter\u{1F}: 7"] {
            #expect(prompt("Please unlock the card\n\n\(block)\n\n\(text)")?.isRefused == true)
        }
    }

    @Test(arguments: ["Bad PIN (try 2 of 3)", ""])
    func anErrorOfTheAgentsTellsOfARefusedPin(error: String) {
        #expect(prompt("Please unlock the card\n\n" + Self.block, error: error)?.isRefused == true)
    }

    @Test(arguments: [
        "Please enter the PIN of your PIV card",
        "Please enter the Unblocking Key of your PIV card",
        "Please enter the Admin PIN",
        "Please enter the Reset Code for the card",
        "Please enter the PIN",
        "New PIN",
        "Bitte entsperren Sie die Karte",
        "Please unlock the card now",
        "",
    ])
    func anotherFirstLineIsNoMatch(line: String) {
        #expect(prompt("\(line)\n\n\(Self.block)") == nil)
    }

    @Test(arguments: [
        "Please unlock the card",
        "Please unlock the card\n\n",
        "Please unlock the card\n" + block,
        "Please unlock the card\n\nNumber: 12 345 678",
        "Please unlock the card\n\nHolder\u{1F}: \u{1E}Number\u{1F}: 12 345 678",
        "Please unlock the card\n\nHolder\u{1F}: Ann\n" + number,
        "Please unlock the card\r\n\r\n" + block,
    ])
    func aTextWithoutTheBlockInItsPlaceIsNoMatch(description: String) {
        #expect(prompt(description) == nil)
    }

    @Test(arguments: ["", " ", "../12 345 678", "12/345", "12.345", "12 345 67G", "12 345 678\r", "１２３"])
    func aSerialOfMoreThanDigitsAndSpacesIsNoMatch(serial: String) {
        #expect(prompt("Please unlock the card\n\n\u{1E}Number\u{1F}: \(serial)\nHolder\u{1F}: ") == nil)
    }

    @Test func anotherLabelOrAKeysNameIsNoMatch() {
        let description = "Please unlock the card\n\n" + Self.block
        for label in ["PIN:", "Admin PIN", nil] {
            #expect(CardPrompt(label: label, description: description, keyInfo: "--clear", error: nil) == nil)
        }
        for keyInfo in ["n/ABCDEF", "", nil] {
            #expect(CardPrompt(label: "PIN", description: description, keyInfo: keyInfo, error: nil) == nil)
        }
        #expect(CardPrompt(label: "PIN", description: nil, keyInfo: "--clear", error: nil) == nil)
    }

    private func prompt(_ description: String, error: String? = nil) -> CardPrompt? {
        CardPrompt(label: "PIN", description: description, keyInfo: "--clear", error: error)
    }
}
