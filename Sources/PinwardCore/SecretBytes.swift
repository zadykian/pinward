import Foundation

/// Bytes that may hold a PIN or a passphrase, in one place of memory that is wiped as they go. It
/// takes `capacity` bytes and never grows, as growing would leave a copy behind.
package final class SecretBytes {
    private let buffer: UnsafeMutableRawBufferPointer
    package private(set) var count = 0

    init(capacity: Int) {
        buffer = .allocate(byteCount: capacity, alignment: 1)
        buffer.initializeMemory(as: UInt8.self, repeating: 0)
    }

    package convenience init(_ text: String) {
        self.init(copying: text.utf8)
    }

    /// Takes a copy: the caller wipes its own.
    package convenience init(copying bytes: some Collection<UInt8>) {
        self.init(capacity: bytes.count)
        append(bytes)
    }

    deinit {
        wipe()
        buffer.deallocate()
    }

    func append(_ bytes: some Sequence<UInt8>) {
        for byte in bytes {
            buffer[count] = byte
            count += 1
        }
    }

    package func withBytes<Result>(_ body: (UnsafeRawBufferPointer) throws -> Result) rethrows -> Result {
        try body(UnsafeRawBufferPointer(rebasing: buffer[..<count]))
    }

    func holdsTheSame(as other: SecretBytes) -> Bool {
        withBytes { bytes in other.withBytes { bytes.elementsEqual($0) } }
    }

    /// Writes zeros over the bytes, by the C library's call that no optimizer leaves out, and holds
    /// none after.
    package func wipe() {
        if let start = buffer.baseAddress {
            #if canImport(Darwin)
                memset_s(start, buffer.count, 0, buffer.count)
            #else
                explicit_bzero(start, buffer.count)
            #endif
        }
        count = 0
    }
}
