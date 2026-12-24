import Foundation
import PinwardCore

let home = ProcessInfo.processInfo.environment["HOME"].map { URL(filePath: $0) }
let store = PinStore(home: home ?? FileManager.default.homeDirectoryForCurrentUser)

switch Cli.call(Array(CommandLine.arguments.dropFirst())) {
case .serve:
    let vault = Vault(store: store, seal: EnclaveSeal(), sheet: SystemSheet(), report: SystemLog.report)
    Session(dialog: PanelDialog(), vault: vault).serve(LineChannel(input: STDIN_FILENO, output: STDOUT_FILENO))
case .forget: finish(Cli.forget(store))
case .finished(let outcome): finish(outcome)
}

func finish(_ outcome: Outcome) -> Never {
    FileHandle.standardOutput.write(Data(outcome.output.utf8))
    FileHandle.standardError.write(Data(outcome.errors.utf8))
    exit(outcome.status.rawValue)
}
