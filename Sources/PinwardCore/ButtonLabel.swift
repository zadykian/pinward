/// A button's label as gpg's agent sends it, where an underscore marks the letter of the button's
/// shortcut, and two show one.
package struct ButtonLabel: Equatable {
    package private(set) var title = ""
    package private(set) var shortcut: Character?

    init(_ label: String) {
        var rest = label[...]
        while let character = rest.popFirst() {
            guard character == "_", let next = rest.popFirst() else {
                title.append(character)
                continue
            }
            title.append(next)
            if next != "_", shortcut == nil { shortcut = next }
        }
    }
}
