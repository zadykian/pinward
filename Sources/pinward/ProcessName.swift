import Foundation

/// The names of the Mac's processes.
enum ProcessName {
    /// The name of a running process, or nil where there is none or the system does not tell.
    static func of(_ process: Int32) -> String? {
        var name = [UInt8](repeating: 0, count: 64)
        let count = proc_name(process, &name, UInt32(name.count))
        return count > 0 ? String(bytes: name.prefix(Int(count)), encoding: .utf8) : nil
    }
}
