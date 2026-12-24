/// The percent code of the Assuan protocol, which keeps a text on one line.
enum PercentCode {
    /// The text of `bytes`. A percent sign that no two hexadecimal digits follow stands for itself.
    static func decode(_ bytes: some Sequence<UInt8>) -> String {
        var decoded: [UInt8] = []
        var rest = ArraySlice(bytes)
        while let byte = rest.popFirst() {
            if byte == UInt8(ascii: "%"), let high = digit(rest.first), let low = digit(rest.dropFirst().first) {
                decoded.append(high << 4 | low)
                rest = rest.dropFirst(2)
            } else {
                decoded.append(byte)
            }
        }
        // A prompt whose text is not all UTF-8 still shows, with a mark in place of the rest.
        // swiftlint:disable:next optional_data_string_conversion
        return String(decoding: decoded, as: UTF8.self)
    }

    /// Appends `bytes` to `line` as a data line holds them. Each goes straight there, as an array
    /// on the way would leave a PIN's bytes in freed memory.
    static func encode(_ bytes: SecretBytes, into line: SecretBytes) {
        bytes.withBytes { bytes in
            for byte in bytes {
                if let code = code(byte) {
                    line.append(code.utf8)
                } else {
                    line.append(CollectionOfOne(byte))
                }
            }
        }
    }

    /// The number of bytes that `encode` appends for `bytes`.
    static func encodedCount(_ bytes: SecretBytes) -> Int {
        bytes.withBytes { $0.reduce(0) { $0 + (code($1)?.utf8.count ?? 1) } }
    }

    /// What stands for `byte` in a data line, or nil where it stands for itself.
    private static func code(_ byte: UInt8) -> String? {
        switch byte {
        case UInt8(ascii: "%"): "%25"
        case UInt8(ascii: "\r"): "%0D"
        case UInt8(ascii: "\n"): "%0A"
        default: nil
        }
    }

    private static func digit(_ byte: UInt8?) -> UInt8? {
        guard let byte, let value = Character(UnicodeScalar(byte)).hexDigitValue else { return nil }
        return UInt8(value)
    }
}
