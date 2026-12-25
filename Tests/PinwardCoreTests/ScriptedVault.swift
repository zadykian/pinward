import Foundation

@testable import PinwardCore

/// A vault in a home of its own, with a seal and a sheet that need no Mac.
@MainActor final class ScriptedVault {
    let home: TemporaryHome
    let sheet = ScriptedSheet()
    let seal = ScriptedSeal()
    private(set) var reports: [String] = []
    var vault: Vault {
        Vault(store: home.store, seal: seal, sheet: sheet) { report in
            MainActor.assumeIsolated { self.reports.append(report) }
        }
    }

    init() throws {
        home = try TemporaryHome()
    }

    /// Stores `pin` as an earlier process did.
    func keep(_ pin: String, for serial: String = "12 345 678") {
        guard let serial = CardSerial(serial) else { return }
        let dialog = ScriptedDialog([.entered(SecretBytes(pin), keep: true)])
        _ = answer(CardPrompt(serial: serial, isRefused: false), by: dialog)
    }

    /// Answers the prompt of `card` by the vault, with a user who works `dialog`.
    func answer(_ card: CardPrompt, isFirst: Bool = true, by dialog: ScriptedDialog) -> Answer {
        let prompt = Prompt(
            question: .entry(Entry(label: "PIN")), description: "", accept: ButtonLabel("OK"), timeout: 60)
        return vault.answer(to: prompt, of: card, client: 4711, isFirst: isFirst, by: dialog)
    }

    func hasPin(for serial: String = "12 345 678") -> Bool {
        home.files?.contains("\(serial).json") == true
    }
}

/// A seal that turns each byte over, and binds the serial by its name.
final class ScriptedSeal: Seal {
    var error: (any Error)?

    func seal(_ pin: SecretBytes, of serial: CardSerial) throws -> SealedPin {
        if let error { throw error }
        return SealedPin(
            key: Data(serial.text.utf8), encapsulatedKey: Data(), ciphertext: pin.withBytes { Data($0.map { ~$0 }) })
    }
}

/// A sheet whose user agrees, unless `end` says how else the request ends. It keeps each request.
final class ScriptedSheet: Sheet {
    private(set) var requests: [ReleaseRequest] = []
    private(set) var released: [SecretBytes] = []
    var end: Release?

    func release(_ request: ReleaseRequest) -> Release {
        requests.append(request)
        if let end { return end }
        let pin = SecretBytes(copying: request.sealed.ciphertext.map { ~$0 })
        released.append(pin)
        return .released(pin)
    }
}
