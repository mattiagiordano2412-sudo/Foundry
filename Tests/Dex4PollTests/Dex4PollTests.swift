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
    private let turn_grant = "040900000000000000000002e15db5d14fd4015a9129f52017e2bac4"
    private let turn_grant_ack = "040700280000000000000003364d53ee11da3e6e8eccd39dd60e8376204493075c5ccabd7e79b624c807d6b1387c3a0bd436440e24b2eb3199031587bb9f3978319a71ce"
    private let phone_batch = "040600dd00000000000000044923b8e3a2a56d704ebe8728a672b9b567c92b2bea44b0ceb7660017eb86af370c014322327de8aa6db6003f97a60feb43be836dc7a1e4eba43a80785afe40ae1a8b0fe7d9683be31f0c30d4b88fc2c07d0acaa11a091b4c99901e66b2cd82b0a071da2c987b40486bab4652226ed701b41b727f3bbc07d8c74a77fede6b9b45552c71cc1849c43934e0ed717aa1bcbb9ccd10f8fe8c1a78691917f8b2e645ff1db9b74cbed1666d59d623cc0f6f95e4d1f29c769208b8845dfcaeccc29d10017bbde92e8ca7ffde7790fe1fa1d951c5c29718a8cb6ae426449dc7c58ca79b089979288ec1951880a1157156ec"
    private let phone_batch_rx_ack = "040800280000000000000003278389af2a272dd5e8b50d6a9029307446b64f0259559d84562db2e00aba1b6be92921b60e1119b5956efb418387dd606e5dff0b48aed185"
    private let phone_batch_final_ack = "040700280000000000000005290848237b3d4c57c87872cbcbbd6c03fa28bfe81b79d557fe876fcff9e7b6063072223215649cd5b0fdcd2c64b2b0799826a559f54143ce"
    private let watch_batch = "040600dd0000000000000002c3cb6d6735a96dcfd74b669e7452f85f04ca5660def7ab5c847aa5bdd92a1c4514a2cc9fb945d8463f429ceae3163185202786ac2f57a240a50e7ce969d6b41fb3743589fe9d6b77fda651d31591afa1ddee7231b33200a84f2ace8cb061c3b94541720a2c66356b2c897498a506dfc1cc7d9d4596b933359f8d46a739869cc0294964890d108d2473cb75b5b808f4d9ce72124979a28572ed48c3a43eede11c0db7f6afaf690e2cdadbf86b95afdbc1dee8a75576e2db1d88f284b353db6abce245182e7a2d05504f114a96616a3349335561371da5480fce499bf4b2e768627ed1767af5418c229454706d8e"
    private let watch_batch_ack = "040700280000000000000003364d53ee11da3e6eccd13a5f07e6a778e08f2db9ec0f69d5ca7332e68ca7fa5cf69d3aec9c9eeb738d99a7b852f1476f99b10fbd9b1364f2"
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

    private func vectorBatch(kind: UInt8) -> Data {
        var out: [UInt8] = [4]
        for i in 0..<4 {
            var a: [UInt8] = [68,88,2,kind,7,0,UInt8(30+i),0,44] + Array(repeating:0,count:44)
            a[13] = UInt8(i)
            var crc: UInt8 = 0
            for b in a { crc ^= b; for _ in 0..<8 { crc = (crc << 1) ^ ((crc & 128) != 0 ? 7 : 0) } }
            out += [54] + a + [crc]
        }
        return Data(out)
    }
    func testExactWatchBatchGolden() throws {
        let s = try handshaken()
        XCTAssertEqual(try s.receive(hex(watch_batch), now: 8),
            .accepted(.batch,vectorBatch(kind:2),reply:hex(watch_batch_ack)))
        XCTAssertEqual(try s.receive(hex(watch_batch), now: 9),.duplicate(reply:hex(watch_batch_ack)))
    }
    func testExactGrantAndPhoneBatchGoldensWithLossReplay() throws {
        let s = try handshaken()
        let batch = vectorBatch(kind:6)
        XCTAssertThrowsError(try s.send(.batch,payload:batch,now:8))
        XCTAssertTrue(s.active)
        XCTAssertEqual(try s.receive(hex(turn_grant),now:9),.accepted(.turnGrant,Data(),reply:hex(turn_grant_ack)))
        XCTAssertEqual(try s.send(.batch,payload:batch,now:10),hex(phone_batch))
        // Grant ACK may be lost. Retry exact cached grant ACK, then exact phone wire.
        XCTAssertEqual(try s.receive(hex(turn_grant),now:11),.duplicate(reply:hex(turn_grant_ack)))
        XCTAssertEqual(try s.retryData(now:12),hex(phone_batch))
        XCTAssertThrowsError(try s.send(.batch,payload:batch,now:13))
        XCTAssertTrue(s.active)
        let received = try s.receive(hex(phone_batch_rx_ack),now:14)
        guard case let .accepted(kind,plain,reply) = received else { XCTFail(); return }
        XCTAssertEqual(kind,.rxAck)
        XCTAssertEqual(plain.count,40)
        XCTAssertEqual(reply,hex(phone_batch_final_ack))
        XCTAssertThrowsError(try s.retryData(now:15))
        XCTAssertThrowsError(try s.send(.batch,payload:batch,now:15))
        XCTAssertEqual(try s.receive(hex(phone_batch_rx_ack),now:16),.duplicate(reply:hex(phone_batch_final_ack)))
        XCTAssertEqual(try s.receive(hex(turn_grant),now:17),.stale)
        XCTAssertTrue(s.active)
    }
    func testWrongAuthenticatedProofAndUnexpectedDataClose() throws {
        let s = try handshaken()
        _ = try s.receive(hex(turn_grant),now:8)
        _ = try s.send(.batch,payload:vectorBatch(kind:6),now:9)
        var wrong = Data(repeating:0,count:40)
        wrong[7] = 4 // proper sequence, wrong HMAC
        XCTAssertThrowsError(try s.receive(watchFrame(wrong,kind:8,seq:3),now:10))
        XCTAssertFalse(s.active)
        let t = try handshaken()
        _ = try t.receive(hex(turn_grant),now:8)
        XCTAssertThrowsError(try t.receive(watchFrame(Data([1]),kind:5,seq:3),now:9))
        XCTAssertFalse(t.active)
        let u = try handshaken()
        XCTAssertThrowsError(try u.receive(watchFrame(Data(repeating:0,count:40),kind:8,seq:2),now:8))
        XCTAssertFalse(u.active)
    }
    func testGrantTimeoutAndDirectionValidation() throws {
        let s = try handshaken()
        _ = try s.receive(hex(turn_grant),now:8)
        _ = try s.send(.batch,payload:vectorBatch(kind:6),now:9)
        XCTAssertTrue(s.tick(10_007))
        XCTAssertFalse(s.tick(10_008))
        XCTAssertThrowsError(try s.retryData(now:10_009))
        let t = try handshaken()
        _ = try t.receive(hex(turn_grant),now:8)
        XCTAssertThrowsError(try t.send(.batch,payload:vectorBatch(kind:2),now:9))
        XCTAssertFalse(t.active)
    }
}
