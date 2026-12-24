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
    ]

    private var texts = Texts()
    /// The agent's own labels, by the options' names, for what no command sets.
    private var labels: [String: String] = [:]
    /// The wait of a dialog where the agent sets none: gpg's agent asks nobody else while one is open.
    private var timeout: TimeInterval = 60

    package init() {}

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
        case "OPTION": return setOption(command.text)
        case "SETTIMEOUT": return setTimeout(command.text)
        case "GETINFO": return information(command.text)
        case "RESET":
            texts = Texts()
            return .ok()
        // pinward keeps no passphrase that these could name, and a match shows by the dialog's end.
        case "SETKEYINFO", "CLEARPASSPHRASE", "SETREPEATOK": return .ok()
        case "BYE": return .ok(ends: true)
        default: return .refused(.unknownCommand)
        }
    }

    /// Takes every option, as an error on some ends the agent's prompt, and uses the labels alone.
    private func setOption(_ text: String) -> Reply {
        let parts = text.split(separator: "=", maxSplits: 1)
        if parts.count == 2 { labels[String(parts[0])] = String(parts[1]) }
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
}
