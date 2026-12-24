import Foundation
import PinwardCore

switch Cli.call(Array(CommandLine.arguments.dropFirst())) {
case .serve:
    let home = ProcessInfo.processInfo.environment["HOME"].map { URL(filePath: $0) }
    let vault = Vault(
        store: PinStore(home: home ?? FileManager.default.homeDirectoryForCurrentUser),
        seal: EnclaveSeal(), sheet: SystemSheet(), report: SystemLog.report)
    Session(dialog: PanelDialog(), vault: vault).serve(LineChannel(input: STDIN_FILENO, output: STDOUT_FILENO))
case .finished(let outcome):
    FileHandle.standardOutput.write(Data(outcome.output.utf8))
    FileHandle.standardError.write(Data(outcome.errors.utf8))
    exit(outcome.status.rawValue)
}
