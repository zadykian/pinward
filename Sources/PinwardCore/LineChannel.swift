import Foundation

/// The two streams that gpg's agent talks to a pinentry on, a line at a time.
package final class LineChannel {
    private let input: Int32
    private let output: Int32
    private var unread: [UInt8] = []

    /// The channel on two open descriptors, which it leaves open.
    package init(input: Int32, output: Int32) {
        self.input = input
        self.output = output
    }

    /// The next line, without its end, or nil once the input ends. It waits for a line.
    func receive() -> [UInt8]? {
        while true {
            if let end = unread.firstIndex(of: UInt8(ascii: "\n")) {
                var line = unread[..<end]
                if line.last == UInt8(ascii: "\r") { line.removeLast() }
                unread.removeSubrange(...end)
                return Array(line)
            }
            var chunk = [UInt8](repeating: 0, count: 1024)
            let count = read(input, &chunk, chunk.count)
            if count < 0, errno == EINTR { continue }
            guard count > 0 else { return nil }
            unread += chunk[..<count]
        }
    }

    /// Writes `bytes` whole, with no buffer that would keep a copy, then wipes them. Returns whether
    /// the output took them.
    func send(_ bytes: SecretBytes) -> Bool {
        defer { bytes.wipe() }
        return bytes.withBytes { bytes in
            var rest = bytes[...]
            while !rest.isEmpty {
                let count = write(output, UnsafeRawBufferPointer(rebasing: rest).baseAddress, rest.count)
                if count < 0, errno == EINTR { continue }
                guard count > 0 else { return false }
                rest = rest.dropFirst(count)
            }
            return true
        }
    }
}
