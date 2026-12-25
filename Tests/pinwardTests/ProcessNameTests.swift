import Foundation
import Testing

@testable import pinward

@Suite struct ProcessNameTests {
    @Test func aProcessHasItsNameWhileItRuns() {
        let own = ProcessInfo.processInfo
        #expect(ProcessName.of(own.processIdentifier)?.isEmpty == false)
        #expect(ProcessName.of(.max) == nil)
    }
}
