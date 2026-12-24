@testable import PinwardCore

/// A dialog that gives its answers in turn, and keeps each prompt that it was asked to show.
final class ScriptedDialog: Dialog {
    private(set) var prompts: [Prompt] = []
    private var answers: [Answer]

    init(_ answers: [Answer]) {
        self.answers = answers
    }

    func answer(to prompt: Prompt) -> Answer {
        prompts.append(prompt)
        return answers.removeFirst()
    }
}
