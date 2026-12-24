import CryptoKit
import Foundation
import LocalAuthentication
import Testing

@testable import pinward
@testable import PinwardCore

/// What stands around the system's sheet. No test opens it: a runner has nobody to answer.
@MainActor @Suite struct SystemSheetTests {
    @Test(arguments: [LAError.userCancel, .systemCancel, .appCancel])
    func aClosedSheetCancels(code: LAError.Code) {
        #expect("\(SystemSheet.end(LAError(code)))" == "canceled")
    }

    @Test(arguments: [LAError.authenticationFailed, .biometryLockout, .notInteractive])
    func aSheetThatFailsTellsItsReason(code: LAError.Code) {
        guard case .sheetFailed(let reason) = SystemSheet.end(LAError(code)) else {
            Issue.record("\(code) is no failure of the sheet")
            return
        }
        #expect(reason == LAError(code).localizedDescription)
        #expect(!reason.isEmpty)
    }

    @Test func aKeyThatFailsTellsItsReason() {
        let error = CryptoKitError.authenticationFailure
        guard case .failed(let reason) = SystemSheet.end(error) else {
            Issue.record("the key's error is no failure of the key")
            return
        }
        #expect(reason == error.localizedDescription)
    }

    @Test func aProcessHasItsNameWhileItRuns() {
        let own = ProcessInfo.processInfo
        #expect(ProcessName.of(own.processIdentifier)?.isEmpty == false)
        #expect(ProcessName.of(.max) == nil)
    }
}
