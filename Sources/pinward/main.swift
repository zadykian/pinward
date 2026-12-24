import Foundation
import PinwardCore

switch Cli.call(Array(CommandLine.arguments.dropFirst())) {
case .serve:
    Session(dialog: PanelDialog()).serve(LineChannel(input: STDIN_FILENO, output: STDOUT_FILENO))
case .finished(let outcome):
    FileHandle.standardOutput.write(Data(outcome.output.utf8))
    FileHandle.standardError.write(Data(outcome.errors.utf8))
    exit(outcome.status.rawValue)
}
