import Foundation
import CryptoKit
import XCTest
@testable import Dex4Poll

final class Dex4PollTests: XCTestCase {
    private func hex(_ s: String) -> Data {
        let chars = Array(s)
        return Data(stride(from: 0, to: chars.count, by: 2).map { UInt8(String(chars[$0...$0+1]), radix: 16)! })
    }
    private let hello = "040100000000000000000000dbd318e9eb9268dd600bf7951f2917fe"
    private let ack = "040200000000000000000000638be8ec299142aca4d69cebacaf486d"
    private let confirm = "040300280000000000000001b70efa19383bd0472fa639f672b6e4b9594f7c45a3e0bc5a1557faf29a06ce953564696fe8ef3f998a9435c4fd07af7e25a17b467e9c26ad"
    private let finish = "04040000000000000000000101570862dcc87e7006daef401cb4f06c"
    private let finishAck = "040700280000000000000002fc966a7d8b854ceb198dbaf237c3f0a364f0852e8202d85e5b3cd836a6ebd805b2ad847f91df6f8e07e44eacaf116373f67d1f1c44d3261d"
    private let data = "040500050000000000000002c6ff2a3b32c536ff781b455f16f906804d48b12bc6"
    private let dataAck = "040700280000000000000003364d53ee11da3e6e312a7a89a406b9da5c08fe43e5f9a244a40abfc9215d004c94df23ced5ed22987ca4720934f63b599e006558a919a41d"
    private func fresh(_ start: UInt32 = 0) throws -> Dex4PollSession {
        var seed = Data((1...32).map(UInt8.init))
        let s = try Dex4PollSession(freshSecret: &seed, now: start)
        XCTAssertTrue(seed.isEmpty)
        return s
    }
    private func handshaken() throws -> Dex4PollSession {
        let s = try fresh()
        XCTAssertEqual(try s.start(now: 0), hex(hello))
        XCTAssertEqual(try s.receive(hex(ack), now: 5), .accepted(.ack, Data(), reply: hex(confirm)))
        XCTAssertEqual(try s.receive(hex(ack), now: 6), .duplicate(reply: hex(confirm)))
        XCTAssertEqual(try s.receive(hex(finish), now: 7), .accepted(.finish, Data(), reply: hex(finishAck)))
        XCTAssertTrue(s.ready)
        return s
    }
    func testExactCSevenGoldenVectors() throws {
        let s = try handshaken()
        XCTAssertEqual(try s.receive(hex(finish), now: 8), .duplicate(reply: hex(finishAck)))
        XCTAssertEqual(try s.receive(hex(ack), now: 9), .stale)
        XCTAssertEqual(try s.receive(hex(data), now: 10), .accepted(.data, Data([1,2,3,4,5]), reply: hex(dataAck)))
        XCTAssertEqual(try s.receive(hex(data), now: 11), .duplicate(reply: hex(dataAck)))
        XCTAssertEqual(try s.receive(hex(finish), now: 12), .stale)
    }
    func testTamperedTagAndFutureSequenceClose() throws {
        let s = try handshaken()
        var wrong = hex(data); wrong[wrong.count-1] ^= 1
        XCTAssertThrowsError(try s.receive(wrong, now: 10))
        XCTAssertFalse(s.active)
        XCTAssertThrowsError(try s.receive(hex(data), now: 11))
        let t = try fresh()
        _ = try t.start(now: 0)
        XCTAssertThrowsError(try t.receive(hex(data), now: 1))
        XCTAssertFalse(t.active)
    }
    func testDuplicateDoesNotRefreshActivity() throws {
        let s = try handshaken()
        XCTAssertEqual(try s.receive(hex(finish), now: 120_006), .duplicate(reply: hex(finishAck)))
        XCTAssertFalse(s.tick(120_007))
    }
    func testTimeoutAndWrap() throws {
        let t = try fresh(UInt32.max - 5)
        _ = try t.start(now: UInt32.max - 5)
        XCTAssertTrue(t.tick(29_993))
        XCTAssertFalse(t.tick(29_994))
        let s = try handshaken()
        XCTAssertTrue(s.tick(120_006))
        XCTAssertFalse(s.tick(120_007))
    }
    func testMockReadCallbackIdentityAndEmpty() throws {
        let s = try fresh()
        let p = Dex4ReadPoll(session: s)
        XCTAssertFalse(Dex4ReadPoll.transportQualified)
        XCTAssertEqual(try p.start(now: 0), hex(hello))
        let id = try p.requestRead(now: 1)
        XCTAssertThrowsError(try p.requestRead(now: 2))
        XCTAssertEqual(try p.didRead(id: UUID(), characteristic: "wrong", snapshot: nil, failed: true, now: 2), .ignoredCallback)
        XCTAssertEqual(try p.didRead(id: id, characteristic: Dex4PollSession.txUUID, snapshot: Data(), failed: false, now: 3), .empty)
        let next = try p.requestRead(now: 4)
        XCTAssertEqual(try p.didRead(id: id, characteristic: Dex4PollSession.txUUID, snapshot: hex(ack), failed: false, now: 5), .ignoredCallback)
        XCTAssertEqual(try p.didRead(id: next, characteristic: Dex4PollSession.txUUID, snapshot: hex(ack), failed: false, now: 6), .received(.accepted(.ack, Data(), reply: hex(confirm))))
        let retry = try p.requestRead(now: 7)
        XCTAssertEqual(try p.didRead(id: retry, characteristic: Dex4PollSession.txUUID, snapshot: hex(ack), failed: false, now: 8), .received(.duplicate(reply: hex(confirm))))
        p.cancel()
        XCTAssertFalse(s.active)
        XCTAssertThrowsError(try p.requestRead(now: 9))
    }
    func testReadTimeoutWrongCharacteristicAndCancel() throws {
        let s = try fresh()
        let p = Dex4ReadPoll(session: s)
        _ = try p.start(now: 0); let id = try p.requestRead(now: 1)
        XCTAssertFalse(p.tick(10_001))
        XCTAssertThrowsError(try p.didRead(id: id, characteristic: Dex4PollSession.txUUID, snapshot: hex(ack), failed: false, now: 10_002))
        let t = try fresh(); let q = Dex4ReadPoll(session: t)
        _ = try q.start(now: 0); let second = try q.requestRead(now: 1)
        XCTAssertThrowsError(try q.didRead(id: second, characteristic: Dex4PollSession.rxUUID, snapshot: hex(ack), failed: false, now: 2))
        XCTAssertFalse(t.active)
    }
    private func watchFrame(_ payload: Data, kind: UInt8, seq: UInt8) throws -> Data {
        let salt = Data("DexLink-v4 poll ephemeral visual PSK".utf8)
        let key = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: Data((1...32).map(UInt8.init))), salt: salt, info: Data("DexLink-v4 poll watch-to-phone".utf8), outputByteCount: 32)
        let nonce = try ChaChaPoly.Nonce(data: Data(repeating: 0, count: 11) + Data([seq]))
        let head = Data([4,kind,UInt8(payload.count >> 8),UInt8(payload.count & 255)] + Array(repeating: 0,count: 7) + [seq])
        let sealed = try ChaChaPoly.seal(payload, using: key, nonce: nonce, authenticating: head)
        return head + sealed.ciphertext + sealed.tag
    }
    private func audioPacket(_ seq: UInt16) -> [UInt8] {
        let a: [UInt8] = [68,88,2,2,1,0,UInt8(truncatingIfNeeded: seq),UInt8(seq >> 8),44] + Array(repeating: 0,count:44)
        var crc: UInt8 = 0
        for b in a { crc ^= b; for _ in 0..<8 { crc = (crc << 1) ^ ((crc & 128) != 0 ? 7 : 0) } }
        return a + [crc]
    }
    func testBatchWrapAndStrictValidation() throws {
        let valid = Data([2,54] + audioPacket(65535) + [54] + audioPacket(0))
        XCTAssertTrue(Dex4PollSession.validBatch(valid))
        let s = try handshaken()
        let wire = try watchFrame(valid, kind: 6, seq: 2)
        guard case let .accepted(kind, received, reply) = try s.receive(wire, now: 8) else { XCTFail(); return }
        XCTAssertEqual(kind, .batch); XCTAssertEqual(received, valid); XCTAssertEqual(reply.count, 68)
        XCTAssertEqual(try s.receive(wire, now: 9), .duplicate(reply: reply))
        let invalid = Data([2,54] + audioPacket(65535) + [54] + audioPacket(1))
        let t = try handshaken()
        XCTAssertThrowsError(try t.receive(watchFrame(invalid, kind: 6, seq: 2), now: 8))
        XCTAssertFalse(t.active)
    }
}
