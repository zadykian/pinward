import Testing

@testable import PinwardCore

@Suite struct SecretBytesTests {
    @Test func theyHoldTheTextInUTF8() {
        let secret = SecretBytes("pä 1")
        #expect(secret.withBytes { Array($0) } == Array("pä 1".utf8))
        #expect(secret.count == 5)
    }

    @Test func aWipeLeavesZerosInTheirPlaceAndHoldsNone() {
        let secret = SecretBytes("123456")
        let place = secret.withBytes { $0 }
        secret.wipe()
        #expect(place.allSatisfy { $0 == 0 })
        #expect(secret.count == 0)  // swiftlint:disable:this empty_count
    }

    @Test func aWipeOfNoneDoesNothing() {
        let secret = SecretBytes("")
        secret.wipe()
        #expect(secret.withBytes { Array($0) } == [])
    }
}
