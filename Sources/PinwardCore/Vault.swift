/// The PINs that pinward keeps, and the rules by which one answers its card's prompt.
@MainActor package struct Vault {
    private let store: PinStore
    private let seal: any Seal
    private let report: (String) -> Void

    /// `report` takes why a PIN could not be kept or deleted: the dialog is closed by then, and gpg's
    /// agent takes no such text.
    package init(store: PinStore, seal: any Seal, report: @escaping (String) -> Void) {
        self.store = store
        self.seal = seal
        self.report = report
    }

    /// Whether `pin` may be stored. scdaemon refuses one under 6 bytes itself, and spends no try of
    /// the card's, so no later prompt would tell that the stored PIN is wrong.
    nonisolated static func canKeep(_ pin: SecretBytes) -> Bool { pin.count >= 6 }

    /// Answers the prompt of `card` with its stored PIN, which the user releases by the sheet, or with
    /// what the user types in `dialog`. A PIN that the user keeps is stored on return, as gpg's agent
    /// may start its next pinentry right after the answer.
    ///
    /// `prompt` asks for the PIN once. The vault adds the offer to keep it where the card has none
    /// stored, and the reason where a stored one was not released. `client` is the process that asked
    /// the agent.
    ///
    /// `isFirst` says that the agent has asked this process for no entry before. A stored PIN answers
    /// the first request alone: the agent of a later GnuPG may ask again where the card refused one.
    func answer(
        to prompt: Prompt, of card: CardPrompt, client: Int32?, isFirst: Bool, by dialog: any Dialog
    ) -> Answer {
        if card.isRefused { delete(card.serial) }
        do {
            guard let sealed = try store.pin(of: card.serial) else {
                return offerKeeping(prompt, of: card.serial, by: dialog)
            }
            // A refused PIN is here only where its deletion failed.
            guard isFirst, !card.isRefused else { return dialog.answer(to: prompt) }
            let request = ReleaseRequest(serial: card.serial, sealed: sealed, client: client, timeout: prompt.timeout)
            return release(request, orAsk: prompt, by: dialog)
        } catch {
            return ask(prompt, by: dialog, past: Self.unopened(error.localizedDescription))
        }
    }

    /// Lets the user type the PIN and keep it.
    private func offerKeeping(_ prompt: Prompt, of serial: CardSerial, by dialog: any Dialog) -> Answer {
        var prompt = prompt
        prompt.offerKeeping()
        let answer = dialog.answer(to: prompt)
        if case .entered(let pin, keep: true) = answer, Self.canKeep(pin) { keep(pin, of: serial) }
        return answer
    }

    /// Asks for the stored PIN by the sheet, or lets the user type where the sheet or the key fails.
    private func release(_ request: ReleaseRequest, orAsk prompt: Prompt, by dialog: any Dialog) -> Answer {
        switch seal.release(request) {
        case .released(let pin): give(pin, orAsk: prompt, by: dialog)
        case .canceled: .canceled
        case .interrupted: .interrupted
        case .timedOut: .timedOut
        case .noWindowSession: .noWindowSession
        case .sheetFailed(let reason):
            ask(prompt, by: dialog, past: "The system did not release the stored PIN: \(reason)")
        case .failed(let reason): ask(prompt, by: dialog, past: Self.unopened(reason))
        }
    }

    /// Answers with a released PIN, or lets the user type where gpg's agent has no room for it: pinward
    /// v0.1.0 stored a longer one too.
    private func give(_ pin: SecretBytes, orAsk prompt: Prompt, by dialog: any Dialog) -> Answer {
        let limit = EntryLimit.cardPin
        guard !limit.holds(pin) else { return .entered(pin) }
        pin.wipe()
        return ask(prompt, by: dialog, past: "The stored PIN is \(limit.excess).\nRun `pinward forget` to delete it.")
    }

    /// Lets the user type the PIN where the stored one gave no answer, and shows why.
    private func ask(_ prompt: Prompt, by dialog: any Dialog, past failure: String) -> Answer {
        var prompt = prompt
        prompt.error = failure
        return dialog.answer(to: prompt)
    }

    private static func unopened(_ reason: String) -> String {
        "The stored PIN does not open: \(reason)\nRun `pinward forget` to delete it."
    }

    private func keep(_ pin: SecretBytes, of serial: CardSerial) {
        do {
            try store.keep(seal.seal(pin, of: serial), of: serial)
        } catch {
            report("the PIN is not kept: \(error.localizedDescription)")
        }
    }

    private func delete(_ serial: CardSerial) {
        do {
            try store.delete(serial)
        } catch {
            report("the stored PIN remains: \(error.localizedDescription)")
        }
    }
}
