/// The most bytes that pinward sends for a prompt, by the buffers of gpg's agent in GnuPG 2.5.24 and
/// 2.5.25. `getpin_cb` in `agent/call-pinentry.c` refuses more in the middle of an answer, and the agent
/// then reads each later one late. With each byte percent-encoded, either fits the protocol's line.
package enum EntryLimit: Int {
    /// Any PIN of a card: `inq_needpin` in `agent/call-scd.c` has 90 bytes. `getpin_cb` in
    /// `agent/divert-scd.c`, which is `scd_getpin` in 2.5.25, passes on 89, and the callback keeps one
    /// for the end.
    case cardPin = 88
    /// A passphrase: `MAX_PASSPHRASE_LEN` in `agent/agent.h`. The agent's `GET_PASSPHRASE` with no
    /// `--newsymkey` takes 495, but nothing that the agent sends tells it from one with it.
    case passphrase = 255

    /// The limit for a prompt with these texts. A card's prompt names no key, and its label ends in no
    /// colon. The agent's label for a passphrase ends in one, of full width in Chinese. A program's own
    /// `GET_PASSPHRASE` with no cache id and no colon is taken for a card's.
    init(label: String?, keyInfo: String?) {
        if keyInfo == "--clear", let last = label?.last, last != ":", last != "\u{FF1A}" {
            self = .cardPin
        } else {
            self = .passphrase
        }
    }

    /// What is wrong with an entry that it does not hold.
    var excess: String { "longer than the \(rawValue) bytes that pinward sends to gpg's agent" }

    func holds(_ entry: SecretBytes) -> Bool { entry.count <= rawValue }
}
