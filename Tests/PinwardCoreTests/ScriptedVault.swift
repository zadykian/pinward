import Foundation

@testable import PinwardCore

/// A vault in a home of its own, with a seal that needs no Mac.
@MainActor final class ScriptedVault {
    let home: TemporaryHome
    let seal = ScriptedSeal()
    private(set) var reports: [String] = []
    var vault: Vault {
        Vault(store: home.store, seal: seal) { report in
            MainActor.assumeIsolated { self.reports.append(report) }
        }
    }

    init() throws {
        home = try TemporaryHome()
    }

    /// Stores `pin` as an earlier process did.
    func keep(_ pin: String, for serial: String = "12 345 678") {
        guard let serial = CardSerial(serial) else { return }
        vault.keep(SecretBytes(pin), of: serial)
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
