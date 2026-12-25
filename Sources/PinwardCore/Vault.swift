/// The PINs that pinward keeps, with what seals and what releases them.
package struct Vault {
    let store: PinStore
    private let seal: any Seal
    let sheet: any Sheet
    private let report: (String) -> Void

    /// `report` takes why a PIN could not be kept or deleted: the dialog is closed by then, and gpg's
    /// agent takes no such text.
    package init(store: PinStore, seal: any Seal, sheet: any Sheet, report: @escaping (String) -> Void) {
        self.store = store
        self.seal = seal
        self.sheet = sheet
        self.report = report
    }

    /// Seals and stores `pin`, where its length allows.
    func keep(_ pin: SecretBytes, of serial: CardSerial) {
        guard Entry.canKeep(pin) else { return }
        do {
            try store.keep(seal.seal(pin, of: serial), of: serial)
        } catch {
            report("the PIN is not kept: \(error.localizedDescription)")
        }
    }

    func delete(_ serial: CardSerial) {
        do {
            try store.delete(serial)
        } catch {
            report("the stored PIN remains: \(error.localizedDescription)")
        }
    }
}
