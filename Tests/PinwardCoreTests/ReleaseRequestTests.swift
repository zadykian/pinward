import Foundation
import Testing

@testable import PinwardCore

@Suite struct ReleaseRequestTests {
    @Test func theSheetNamesTheCardAndTheClient() throws {
        let sealed = SealedPin(key: Data(), encapsulatedKey: Data(), ciphertext: Data())
        let serial = try #require(CardSerial("12 345 678"))
        var request = ReleaseRequest(serial: serial, sealed: sealed, client: 4711, timeout: 60)
        #expect(request.reason(clientName: "ssh") == "release the PIN of the card 12 345 678 for ssh, process 4711")
        #expect(request.reason(clientName: nil) == "release the PIN of the card 12 345 678 for the process 4711")
        request.client = nil
        #expect(request.reason(clientName: nil) == "release the PIN of the card 12 345 678")
    }
}
