/// The lines that answer one command.
struct Reply {
    /// A refusal by its code of libgpg-error, which is all that gpg's agent keeps of it.
    enum Refusal: Int {
        case timeout = 62
        case noPinentry = 85
        case canceled = 99
        case notConfirmed = 114
        case unknownCommand = 275
        case parameter = 280

        /// The code's source, Pinentry, in the bits above the code.
        private static let source = 5 << 24

        var line: String { "ERR \(Self.source | rawValue) \(text)\n" }

        private var text: String {
            switch self {
            case .timeout: "nobody answered in time"
            case .noPinentry: "no window session"
            case .canceled: "canceled"
            case .notConfirmed: "not confirmed"
            case .unknownCommand: "unknown command"
            case .parameter: "invalid parameter"
            }
        }
    }

    /// The bytes that a line of the protocol holds at most, without its end.
    private static let lineLimit = 1000
    private static let dataMark = "D "

    let bytes: SecretBytes
    /// Whether the exchange ends with this answer.
    let ends: Bool

    private init(_ text: String, ends: Bool = false) {
        bytes = SecretBytes(text)
        self.ends = ends
    }

    /// No answer, as to a comment.
    static var none: Reply { Reply("") }

    /// `OK`, after `lines`.
    static func ok(_ lines: String..., ends: Bool = false) -> Reply {
        Reply((lines + ["OK"]).map { $0 + "\n" }.joined(), ends: ends)
    }

    static func refused(_ refusal: Refusal, ends: Bool = false) -> Reply { Reply(refusal.line, ends: ends) }

    /// The entry on one data line, as gpg's agent refuses a second, or on none where it is empty.
    init(entry: SecretBytes, repeated: Bool) {
        let status = repeated ? "S PIN_REPEATED\n" : ""
        let length = PercentCode.encodedCount(entry)
        bytes = SecretBytes(capacity: status.utf8.count + Self.dataMark.utf8.count + length + "\nOK\n".utf8.count)
        ends = false
        bytes.append(status.utf8)
        if length > 0 {
            bytes.append(Self.dataMark.utf8)
            PercentCode.encode(entry, into: bytes)
            bytes.append("\n".utf8)
        }
        bytes.append("OK\n".utf8)
    }

    /// Whether one data line can hold `entry`.
    static func fits(_ entry: SecretBytes) -> Bool {
        dataMark.utf8.count + PercentCode.encodedCount(entry) <= lineLimit
    }
}
