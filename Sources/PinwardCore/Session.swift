import Foundation

/// One pinentry's exchange with gpg's agent: each line that comes in, and the lines that answer it.
/// The agent's source, `agent/call-pinentry.c` of GnuPG, says which errors it goes past.
@MainActor package final class Session {
    /// What the agent has set for its next prompts.
    private struct Texts {
        var description: String?
        var prompt: String?
        var error: String?
        var repeated: String?
        var mismatch: String?
        var accept: String?
        var refuse: String?
        var cancel: String?
        /// The name of the passphrase that the agent asks for, or `--clear` for a card's PIN.
        var keyInfo: String?
    }

    /// The commands that set a text.
    private static let setters: [String: WritableKeyPath<Texts, String?>] = [
        "SETDESC": \.description,
        "SETPROMPT": \.prompt,
        "SETERROR": \.error,
        "SETREPEAT": \.repeated,
        "SETREPEATERROR": \.mismatch,
        "SETOK": \.accept,
        "SETNOTOK": \.refuse,
        "SETCANCEL": \.cancel,
        "SETKEYINFO": \.keyInfo,
    ]

    private let dialog: any Dialog
    private let vault: Vault
    private var texts = Texts()
    /// The agent's options by their names, with its own labels for what no command sets.
    private var options: [String: String] = [:]
    /// The wait of a dialog where the agent sets none: gpg's agent asks nobody else while one is open.
    private var timeout: TimeInterval = 60

    package init(dialog: any Dialog, vault: Vault) {
        self.dialog = dialog
        self.vault = vault
    }

    /// Greets, then answers each line of `channel` until `BYE` or the input's end.
    package func serve(_ channel: LineChannel) {
        var reply = Reply.ok()
        while channel.send(reply.bytes), !reply.ends, let line = channel.receive() {
            reply = self.reply(to: line)
        }
    }

    func reply(to line: [UInt8]) -> Reply {
        guard let command = Command(line) else { return .none }
        if let text = Self.setters[command.name] {
            texts[keyPath: text] = command.text
            return .ok()
        }
        return perform(command)
    }

    private func perform(_ command: Command) -> Reply {
        switch command.name {
        case "GETPIN": return askForEntry()
        case "CONFIRM": return confirm(command.words)
        case "MESSAGE": return ask(.notice)
        case "OPTION": return setOption(command.text)
        case "SETTIMEOUT": return setTimeout(command.text)
        case "GETINFO": return information(command.text)
        case "RESET":
            texts = Texts()
            return .ok()
        // pinward keeps no passphrase that this could name, and a match shows by the dialog's end.
        case "CLEARPASSPHRASE", "SETREPEATOK": return .ok()
        case "BYE": return .ok(ends: true)
        default: return .refused(.unknownCommand)
        }
    }

    /// Takes every option, as an error on some ends the agent's prompt.
    private func setOption(_ text: String) -> Reply {
        let parts = text.split(separator: "=", maxSplits: 1)
        if parts.count == 2 { options[String(parts[0])] = String(parts[1]) }
        return .ok()
    }

    private func setTimeout(_ text: String) -> Reply {
        guard let seconds = UInt32(text), seconds > 0 else { return .refused(.parameter) }
        timeout = TimeInterval(seconds)
        return .ok()
    }

    /// The feature `tabbing` keeps the bytes that mark a card's block in the description: the agent
    /// drops them for a pinentry that does not name it.
    private func information(_ what: String) -> Reply {
        switch what {
        case "flavor": .ok("D pinward", "S FEATURES tabbing")
        case "version": .ok("D \(Version.current)")
        case "ttyinfo": .ok("D - - -")
        case "pid": .ok("D \(ProcessInfo.processInfo.processIdentifier)")
        default: .refused(.parameter)
        }
    }

    private func askForEntry() -> Reply {
        let repeated = texts.repeated.map { label in
            Entry.Repeat(
                label: Self.first(label) ?? "Repeat:", mismatch: Self.first(texts.mismatch) ?? "The two differ")
        }
        texts.repeated = nil
        let label = Self.first(texts.prompt, options["default-prompt"]) ?? "PIN:"
        let entry = Entry(label: label, repeated: repeated)
        let card = CardPrompt(label: texts.prompt, description: texts.description, keyInfo: texts.keyInfo)
        guard let card, repeated == nil else { return ask(.entry(entry)) }
        return askForPin(entry, of: card)
    }

    /// Lets the user type a card's PIN, and keep it where none is stored. A refusal by the card deletes
    /// the stored one.
    private func askForPin(_ entry: Entry, of card: CardPrompt) -> Reply {
        if card.hasRemainingAttempts || texts.error != nil { vault.delete(card.serial) }
        do {
            guard try vault.store.pin(of: card.serial) == nil else { return ask(.entry(entry)) }
            var entry = entry
            entry.offersKeeping = true
            return ask(.entry(entry), card: card.serial)
        } catch {
            return askPastStoredPin(entry, error.localizedDescription)
        }
    }

    /// Lets the user type a PIN whose stored copy stays closed.
    private func askPastStoredPin(_ entry: Entry, _ reason: String) -> Reply {
        texts.error = "The stored PIN does not open: \(reason)\nRun `pinward forget` to delete it."
        return ask(.entry(entry))
    }

    /// Passes over a word that it does not know, as an error here ends the agent's signature.
    private func confirm(_ words: [Substring]) -> Reply {
        ask(words.contains("--one-button") ? .notice : .confirmation(acceptHasFocus: words.contains("--focus=ok")))
    }

    /// Shows the dialog. An entry that the user keeps is stored as the PIN of `card` before the
    /// answer, as the agent may start its next pinentry right after it.
    private func ask(_ question: Prompt.Question, card: CardSerial? = nil) -> Reply {
        let answer = dialog.answer(to: prompt(question))
        texts.error = nil
        switch answer {
        case .entered(let entry, let keep):
            defer { entry.wipe() }
            if keep, let card { vault.keep(entry, of: card) }
            return Reply(entry: entry, repeated: question.isRepeated)
        case .confirmed: return .ok()
        case .refused: return .refused(.notConfirmed)
        case .canceled: return .refused(.canceled)
        case .timedOut: return .refused(.timeout)
        case .noWindowSession: return .refused(.noPinentry)
        }
    }

    private func prompt(_ question: Prompt.Question) -> Prompt {
        Prompt(
            question: question,
            description: Self.shown(texts.description ?? ""),
            error: Self.first(texts.error),
            accept: ButtonLabel(Self.first(texts.accept, options["default-ok"]) ?? "OK"),
            refuse: question.isConfirmation ? Self.first(texts.refuse).map(ButtonLabel.init) : nil,
            cancel: question == .notice
                ? nil : ButtonLabel(Self.first(texts.cancel, options["default-cancel"]) ?? "Cancel"),
            timeout: timeout)
    }

    /// The description without the bytes that mark a card's block, whose rows are lines already, and
    /// without the line feed that ends a file key's.
    private static func shown(_ description: String) -> String {
        description.filter { $0 != "\u{1E}" && $0 != "\u{1F}" }.trimmingCharacters(in: .newlines)
    }

    /// The first of `texts` that says anything.
    private static func first(_ texts: String?...) -> String? {
        texts.lazy.compactMap { $0 }.first { !$0.isEmpty }
    }
}
