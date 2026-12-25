@testable import PinwardCore

/// A dialog that gives its answers in turn, and keeps each prompt that it was asked to show.
final class ScriptedDialog: Dialog {
    private(set) var prompts: [Prompt] = []
    private var answers: [Answer]

    init(_ answers: [Answer]) {
        self.answers = answers
    }

    var errors: [String?] { prompts.map(\.error) }
    /// Whether each prompt offered to keep the PIN.
    var offers: [Bool] {
        prompts.map { if case .entry(let entry) = $0.question { entry.offersKeeping } else { false } }
    }
    /// How much each prompt for an entry takes.
    var limits: [EntryLimit] {
        prompts.compactMap { if case .entry(let entry) = $0.question { entry.limit } else { nil } }
    }

    func answer(to prompt: Prompt) -> Answer {
        prompts.append(prompt)
        return answers.removeFirst()
    }
}
