import Foundation
import XCTest
@testable import DexLinkBluetooth

final class Dex3SessionTests: XCTestCase {
    private func bytes(_ hex: String) -> Data {
        var result = Data(); var idx = hex.startIndex
        while idx < hex.endIndex {
            let end = hex.index(idx, offsetBy: 2)
            result.append(UInt8(hex[idx..<end], radix: 16)!)
            idx = end
        }
        return result
    }
    func testIndependentRFC8439Fixture() throws {
        var secret = Data((1...32).map { UInt8($0) })
        let s = try Dex3Session(secret: &secret, now: 0)
        XCTAssertTrue(secret.isEmpty)
        XCTAssertEqual(try s.seal(kind: .hello, now: 1), bytes("030100000000000000000000630ff2d9f84c12eeaca99c81b9f2d5c6"))
        XCTAssertEqual(try s.open(bytes("030200000000000000000000fcd65fe159fba4edf86a5fb3b28cfc89"), now: 2).0, .ack)
        XCTAssertEqual(try s.seal(kind: .confirm, now: 3), bytes("030300000000000000000001ebaea81364dcd39b0d29f92404c62691"))
        XCTAssertEqual(try s.open(bytes("030400000000000000000001b9695f5261b06fa68e56c4e67ef7293f"), now: 4).0, .finish)
        XCTAssertTrue(s.ready)
        XCTAssertEqual(try s.seal(kind: .data, payload: Data((0..<64).map { UInt8($0) }), now: 5),
            bytes("0305004000000000000000027cfe6fbd2a57b69ef23449dae9eb10ce34dd060270af4de3774e76f98a1c07d752c8eaba0d76148e74028b1ce929775198cb186c15386315d85b973c643575b6fe4027241b11db05a937eb430693cf50"))
        let incoming = bytes("0305003600000000000000026b254f3c3f80ea6ca7b990a427eb7d9d195979981956a0a198515b8e766fa2e4651b071bab7a120fd5a302732360188c575bf75ef022a1f61a60f092927bedde61140e2a3372")
        XCTAssertEqual(try s.open(incoming, now: 6).1, Data((0..<54).map { UInt8($0) }))
        XCTAssertThrowsError(try s.open(incoming, now: 7))
        XCTAssertFalse(s.ready)
    }
}
