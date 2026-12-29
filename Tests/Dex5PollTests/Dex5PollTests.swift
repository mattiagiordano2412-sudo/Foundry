import Foundation
import CryptoKit
import XCTest
@testable import Dex5Poll

final class Dex5PollTests: XCTestCase {
    private func hex(_ s: String) -> Data {
        let c = Array(s)
        return Data(stride(from:0,to:c.count,by:2).map { UInt8(String(c[$0...$0+1]),radix:16)! })
    }
    private let hello = "0501000000000000000000007c7fa3b561a65ad1f70320909296f68b"
    private let watch_ack = "050200000000000000000000cf3f997e7576ba12e3ae9324bdd07623"
    private let confirm = "050300280000000000000001cd97a2581b77c95064b95b25e3c3b3ab90783bfea9bbe68cc558abebfad4d6ad35c4fe0b14875e73143a44203e8ad7994949716aea654804"
    private let finish = "05040000000000000000000125782381c0d543adb625bcf3c3fe58b7"
    private let finish_ack = "050700280000000000000002bba961e3632e567d164ff72c2298a6db3b92b8407ec17815052c2a66e5c20baa6285c7e95a243fa373f91311409580efa2bb93be00d5ee81"
    private let grant = "0509000b0000000000000002f5a5f5ed37216fd501d13abada63c1ed20a2dc776cb813cf1a1d52"
    private let grant_ack = "050700280000000000000003be2070f111b6e3dfa0a57bb27213080e9d072eff4ce99dff2319dfa81d6117a0847ada460ea712225e7bae031789ff844665c2027835fed8"
    private let phone_0 = "050600dd00000000000000045d5d972c2d778ca11e21c8be45deebe2f92ce59fa5cf2a99c3d86a8fa095fd941a69336f44321c8b35bc8a883dd576d1719205b2f6d0fc942526bfc434a16b250d80f823b6bde9ab602424caf0dc54aade5ab5a0641c35d8cca0f547a169e9442b9a6f5fff11404ad529959188963c1f7fba1311ba5f4b1dcb8da882ba353096172e50ab87d15f488fb9edbb556e2bbd088f7d6a2e96552531f4c93379c8a3fc51662526a3a5e00423024bffb61feb8ce9b270d1002efd15d3d57570fbad2742887547512da452cb288ae2a648702e3fb5deb7639173fbbd9e1a1b338a1fe3d9089fe858f9dd25c489c3272fd6"
    private let phone_1 = "050600dd0000000000000005f6e95162700237f5a9e2e044418484ee605f7648277e2883e747a303192d51d4fd84fab3e8dd8650c4d41e0fef8af658fc961e499f5e47f9d1800e6faf4ec86cc3d1c729b05fe7e7ad0eef6cf772e58650792c2581f6a0764c619fd7413184f973e1400b0fd2eb5f3dc304d7362bc31d0128606fa8ea1a357344cff615788a7c4910df9e4eafb574cc67c7809eee4c529657954898cc71c94366a310c65481650366b1f4c66354ea5ebbe1eaeaecef7210366789eb534b810e3401738e67c66382fa4347ed4aa7beda008541f5e9424dc3e2cdfe51e5ccd3a76390a0160cccb6bb7b7fba4570b48d4a2e858221"
    private let phone_2 = "050600dd0000000000000006ff0a590ab1098f9395659e3ad644f2422676c39bada7ed73271cd633b0f4885c67ec279627d7ab179aff705a20c48690fb27e9265dee812b37f698da91790160ef4fa54acd5e81f374de1b698b98db7007fd27c319155678ee009c248197e283f12752f9c85dd3f632ad476260cadfe14f72ba5b2d29ca47fed5776bea0686e286ccfe9fc251f834de164bcc6e6b1a341b2fd7e3301ca85c09a917e4ab20a3ea82c26eea1bc13d83bb145cb7c4ca84f17b6b17cdfff43dd52622308049d94ec9b945a22e735791b8276cb213ae269a37fe2e65d92590e3b7f1e8df031bd9b49fe2866a5f54c1575a9beace7580"
    private let phone_3 = "050600dd0000000000000007b77c93af86de4a5b83e764e3c9fa80adc93475d27eac9f0b86351a83ef23d1255deead3b7058291d8c45311ebb7f908f4c8fba58df26c469ef24a80c6d85a3ccfa22e42b364e5f3895f45016017cd0ae5ca4dea1225b0e0cdb9ca9bc0c7483d3d75b57546de1abbdc48ee4e7a537c6411fa4c60798b7de0863af1386bb384827c6dd8f6121db4915fe280f79f5b797409d019b48145ad64d4a79c0fb2fa3c963be6a0a4b55216baae3d8e34c16c70551fd846c6bde0cd30b99a43d6a678686d3ecf34d42484979203a500a0b8f8a0eab8c226fa73ec2b9bfa9c8412138f8a1178e8dc17d6fe8818eda7a6c8b03"
    private let phone_4 = "050600dd00000000000000083fecade28c8d04957010f19ee37a51e44a419e4e54fb82fac1719734e6b6ae4dcefdc3790fe10778806b1a27f25ff3f6f93f9fe60a22896ce8c432c28a3e3876c11598d5230d9dd4c70e37dd43434dfc07e481b5722d8a74de34d9f25531509376225225e8d171ea42892a90ed0f9397d3c5555a9d7b2f44f4f6b53b0ac7870b784a0029655cfcf27f2246faaa2e47d0c1e4405bde3a740dddadda48f504db83990e3cceed7fba9ed31fa30a255a1108222ca58a35e1a82853c449b11b34b4dd36eadab4bd6e0969e878bed6542e76e4e9c2456626d8ae3919f54dff83727605613c289bf56cd7ed5bc598c53b"
    private let phone_5 = "050600dd0000000000000009471569e763401ada1c70551640cffb1b34f7d6894480594ab5c95b2f683659937955bbf0db6351c205c3c65019d3f05983f58afc9e921dc232be7830ad56802025afa0ab20092d801816c9cff98ee5a9e7a90919a5ca7f2a7dc7ab6a6cec42c3ba02681f42b48b2129a35f5aaf562c5c04276c78a612fd14dd4b959eca05a34688e594b9dd7e9698821204e91689a566a231e286dcd432dafaec20fd2ef776d32829629a612e1b88a34cde7ac4d6cd694c9ef824bba29e4d7df3c3500df6bb1b4ca061027415ee17d71f8acfda6fa84759fa342837ba668b5e8a04232f644b2e1b5a0828a79001d2731a75336c"
    private let phone_6 = "050600dd000000000000000a545a3e963e6c03768f24d6ef13674ba6c8cc11e43c3f11eebd563c25d00df9f78cb3713647ad55c386f0486b623258186864b6aa24a4948c547fbc15839e0fe5851ca75441dcc7bf588d508a5c80ea6a48076b8308bdf8229ac52402d4f745a8764a60c0a2b0d1495692870978071dec32f2da07d30ac99b3bd665f370e3756c5031ad764e740b10b295ef74ee1659493cfb781b7224a06ee713a0e3883e1afe6aac9924c7e719cbcd5c024e1f9abf1cb9af351f1a7ae0096cf637be6b7ae0ae666391b7646015442dbe74eb834bf559f12a39d31fa4e342ed0c499062dc6c4aaa5be593bf099acc0fe52ee808"
    private let phone_7 = "050600dd000000000000000b9d78ecb23c9b7d0aa0e9619a7869ae3a50ee16737635448ec4e6a795cafe551fc2466cbd61da62a834a6c8c94f1ff2444adab864ea6a97ce0ed34acf4c5e245c3580d91500f08ffdb752c36ff6098f1e7beb67c1fe994abda1be336b51598151dac609181689320932399e64217e70ab46ee9b2292edb4d835241a5eb70af80aa1c90dbf54f6493cab012d29decb65cf58dae0e7ac730d99597bf0350d124c1e8dc00ab5fc0281e0e183fed6f4033c0c4aa876aa2809a640c0fa23c640a360b6d6838fa676937b87e4407aea162043260476a70236803cda8f8117a75400aaaca6971e26e87a50b8d026aa5d92"
    private let receipt = "050800330000000000000003d2a2ce4e26c228aec8515339a5dbe14b8fcb77288288ede6a24de910bdc41a3eafc66b673ad0dd30e4da56c560b89726889c87ff0a3d876c256087a2416cbd6fa865aa"
    private let receipt_ack = "05070028000000000000000cc0e8c65ab73045d7aee839a657ee2d0dd3f5ddd18ac6c76be7e993eab15ce02b440debdec9f4bc6bcdb75e9d2c3960a247ab43d096f1904d"

    private func fresh(_ start: UInt32 = 0) throws -> Dex5PollSession {
        var seed = Data((1...32).map(UInt8.init))
        let s = try Dex5PollSession(freshSecret:&seed,now:start)
        XCTAssertTrue(seed.isEmpty)
        return s
    }
    private func handshaken() throws -> Dex5PollSession {
        let s = try fresh()
        XCTAssertEqual(try s.start(now:1),hex(hello))
        XCTAssertEqual(try s.receive(hex(watch_ack),now:2),.accepted(.ack,Data(),reply:hex(confirm)))
        XCTAssertEqual(try s.receive(hex(watch_ack),now:3),.duplicate(reply:hex(confirm)))
        XCTAssertEqual(try s.receive(hex(finish),now:4),.accepted(.finish,Data(),reply:hex(finish_ack)))
        XCTAssertTrue(s.ready)
        return s
    }
    private func grantPlain(first: UInt8 = 4, count: UInt8 = 8, budget: UInt16 = 1992) -> Data {
        Data(Array(repeating:0,count:7) + [first,count,UInt8(budget >> 8),UInt8(truncatingIfNeeded:budget)])
    }
    private func watchFrame(_ payload: Data, kind: UInt8, seq: UInt8) throws -> Data {
        let salt = Data("DexLink-v5 window ephemeral visual PSK".utf8)
        let key = HKDF<SHA256>.deriveKey(inputKeyMaterial:SymmetricKey(data:Data((1...32).map(UInt8.init))),salt:salt,info:Data("DexLink-v5 window watch-to-phone".utf8),outputByteCount:32)
        let nonce = try ChaChaPoly.Nonce(data:Data(repeating:0,count:11)+Data([seq]))
        let head = Data([5,kind,UInt8(payload.count >> 8),UInt8(payload.count & 255)] + Array(repeating:0,count:7)+[seq])
        let sealed = try ChaChaPoly.seal(payload,using:key,nonce:nonce,authenticating:head)
        return head + sealed.ciphertext + sealed.tag
    }
    private func batch(_ j:Int,kind: UInt8 = 6) -> Data {
        var out:[UInt8] = [4]
        for i in 0..<4 {
            var a:[UInt8] = [68,88,2,kind,7,0,UInt8(30+j*4+i),0,44]+Array(repeating:0,count:44)
            a[13] = UInt8(j*4+i)
            var crc: UInt8=0
            for b in a { crc ^= b; for _ in 0..<8 { crc = (crc << 1) ^ ((crc & 128) != 0 ? 7 : 0) } }
            out += [54]+a+[crc]
        }
        return Data(out)
    }
    private func offered() throws -> Dex5PollSession {
        let s=try handshaken()
        XCTAssertEqual(try s.receive(hex(grant),now:7),.accepted(.turnGrant,grantPlain(),reply:hex(grant_ack)))
        for j in 0..<8 { try s.offer(.batch,payload:batch(j),now:9) }
        return s
    }
    func testAll17CExactVectorsSequentialAndLossReplay() throws {
        let s=try offered()
        let wires=[phone_0,phone_1,phone_2,phone_3,phone_4,phone_5,phone_6,phone_7].map(hex)
        XCTAssertThrowsError(try s.wire(index:1,now:10))
        XCTAssertEqual(try s.wire(index:0,now:10),wires[0])
        // Lost grant ACK; retrieve exact ACK and replay same cached ciphertext.
        XCTAssertEqual(try s.receive(hex(grant),now:10),.duplicate(reply:hex(grant_ack)))
        try s.restartWrites(now:10)
        for i in 0..<8 {
            XCTAssertEqual(try s.wire(index:i,now:UInt32(11+i)),wires[i])
            XCTAssertEqual(try s.wire(index:i,now:UInt32(11+i)),wires[i])
        }
        guard case let .accepted(kind,plain,reply) = try s.receive(hex(receipt),now:21) else { XCTFail(); return }
        XCTAssertEqual(kind,.rxAck); XCTAssertEqual(plain.count,51); XCTAssertEqual(reply,hex(receipt_ack))
        XCTAssertEqual(try s.receive(hex(receipt),now:22),.duplicate(reply:hex(receipt_ack)))
        XCTAssertEqual(try s.receive(hex(grant),now:23),.stale)
        XCTAssertThrowsError(try s.wire(index:0,now:23))
        XCTAssertTrue(s.active)
    }
    func testNoGrantOverBudgetAndPartialNeverExposed() throws {
        let s=try handshaken()
        XCTAssertThrowsError(try s.offer(.batch,payload:batch(0),now:5))
        let g=try watchFrame(grantPlain(count:2,budget:400),kind:9,seq:2)
        _=try s.receive(g,now:6)
        try s.offer(.batch,payload:batch(0),now:7)
        XCTAssertThrowsError(try s.wire(index:0,now:8))
        XCTAssertThrowsError(try s.offer(.batch,payload:batch(1),now:9))
        XCTAssertThrowsError(try s.restartWrites(now:10))
        XCTAssertTrue(s.active)
        XCTAssertFalse(s.tick(10006))
        XCTAssertThrowsError(try s.wire(index:0,now:10007))
    }
    func testMalformedAuthenticatedGrant() throws {
        for p in [grantPlain(first:5),grantPlain(count:0,budget:29),grantPlain(count:9,budget:1992),
                  grantPlain(count:2,budget:57),grantPlain(count:2,budget:499)] {
            let s=try handshaken()
            XCTAssertThrowsError(try s.receive(watchFrame(p,kind:9,seq:2),now:6))
            XCTAssertFalse(s.active)
        }
    }
    func testPrematureAndIncorrectAuthenticatedReceipt() throws {
        let partial=try handshaken()
        _=try partial.receive(hex(grant),now:7)
        try partial.offer(.batch,payload:batch(0),now:9)
        XCTAssertThrowsError(try partial.receive(hex(receipt),now:10))
        XCTAssertFalse(partial.active)
        let full=try offered()
        for i in 0..<8 { _=try full.wire(index:i,now:11) }
        var wrong=Data(repeating:0,count:51)
        wrong[7]=2; wrong[15]=4; wrong[16]=8; wrong[17]=7; wrong[18]=200 // true fields; incorrect transcript
        XCTAssertThrowsError(try full.receive(watchFrame(wrong,kind:8,seq:3),now:21))
        XCTAssertFalse(full.active)
    }
    func testUnexpectedGrantDuringWindowAndTamper() throws {
        let s=try offered()
        XCTAssertThrowsError(try s.receive(watchFrame(grantPlain(first:13),kind:9,seq:3),now:12))
        XCTAssertFalse(s.active)
        let t=try handshaken()
        var wrong=hex(grant); wrong[wrong.count-1] ^= 1
        XCTAssertThrowsError(try t.receive(wrong,now:7))
        XCTAssertFalse(t.active)
    }
    func testDirectionAndCancelAndTimeoutAfterPartialDelivery() throws {
        let s=try handshaken()
        _=try s.receive(hex(grant),now:7)
        XCTAssertThrowsError(try s.offer(.batch,payload:batch(0,kind:2),now:8))
        XCTAssertFalse(s.active)
        let t=try offered()
        _=try t.wire(index:0,now:10); _=try t.wire(index:1,now:11)
        XCTAssertTrue(t.tick(10006))
        XCTAssertFalse(t.tick(10007))
        XCTAssertThrowsError(try t.restartWrites(now:10008))
        let u=try offered()
        u.close(); XCTAssertFalse(u.active)
        XCTAssertThrowsError(try u.receive(hex(receipt),now:21))
    }
    func testFutureSequenceAndWrongVersionAndHandshakeTimeout() throws {
        let s=try fresh()
        _=try s.start(now:0)
        XCTAssertThrowsError(try s.receive(hex(grant),now:1))
        XCTAssertFalse(s.active)
        let t=try handshaken(); var v=hex(grant); v[0]=4
        XCTAssertThrowsError(try t.receive(v,now:7)); XCTAssertFalse(t.active)
        let u=try fresh(UInt32.max - 5)
        _=try u.start(now:UInt32.max - 5)
        XCTAssertTrue(u.tick(29993)); XCTAssertFalse(u.tick(29994))
    }
}
