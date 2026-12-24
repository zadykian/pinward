import Foundation

/// One line of the Assuan protocol: a command's name, and the text after it.
struct Command {
    let name: String
    let text: String

    /// The words of the text.
    var words: [Substring] { text.split(separator: " ") }

    /// The command of `line`, or nil for a comment and an empty line, which take no answer.
    init?(_ line: [UInt8]) {
        guard let first = line.first, first != UInt8(ascii: "#") else { return nil }
        let isBlank = { (byte: UInt8) in byte == UInt8(ascii: " ") || byte == UInt8(ascii: "\t") }
        let end = line.firstIndex(where: isBlank) ?? line.endIndex
        name = String(bytes: line[..<end], encoding: .utf8)?.uppercased() ?? ""
        text = PercentCode.decode(line[end...].drop(while: isBlank))
    }
}
