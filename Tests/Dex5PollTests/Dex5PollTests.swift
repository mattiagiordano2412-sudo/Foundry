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

    private let duplex_watch_batch_first = "050600dd0000000000000002f193b1b5352368d117d6de68bf3c63e05bc95edd4f800a2556b05547ffe58096b6b9bbff6d6335f925c7c513abd56af0c64e1464636d9cc7e793b1d80addbf7291d0a7b1e846dadab90d8e2c42657a5630a73bd12ec592621e6bfba6bde3fb4df21e2cdb2999b99b48a33aa6a6753799c8fea7be7e775274438687b80550dd43e11ad4532c54fdb9ecd38cbc4b3de7ba36c589278543389612ee26f4fd1947351f7e36fa16aa291a680f67185d80e1b7dc1c502dc012d065eda04cc854e9d30b0333c2cc6d80bd985c6934eb1cc534d0ec8bb791971cdd58185d3a059cd45095c4ae0bd0eda0da77eb683add6e"
    private let duplex_watch_batch_first_ack = "050700280000000000000003be2070f111b6e3df877cca6d364f7e820445e9b3782334b0919658553e34870b79b5538688fc872f50fc2ad5ba421577ed80f9d6c23c4147"
    private let duplex_grant = "0509000b0000000000000003d2a2ce4e26c228a9c0569bbb7c9febafa04c87ca38df2e6911eff9"
    private let duplex_grant_ack = "050700280000000000000004596bd3742f718ba2958ad20874c2e6b441b700212d8c3878b6af25dd64671d845a23205af7f02f2fe0e9bffd1cd07d665596ca31102b1ef4"
    private let duplex_phone_0 = "050600dd0000000000000005f6e95162700237f595e2e044418484ea605f7648277e2883e747a303192d51d4fd84fab3e8dd8650c4d41e0fef8af658fc961e499f5e47efd1800e6faf4ec850c3d1c729b05fe3e7ad0eef6cf772e58650792c2581f6a0764c619fd7413184f973e1400b0fd2eb5f3dc304d7362bd51d0128606fa8ea1e357344cff6157c8a7c4910df9e4eafb574cc67c7809eee4c529657954898cc71c94366a310c65481650366b1f4c63554ea5ebbe1eaeae8ef7210366789ef534b810e3401738e67c66382fa4347ed4aa7beda008541f5e9424dc3e2cdfe51e5ccd3a76390a0403617b6471bf1fdb4075bc3b65bf0192d"
    private let duplex_phone_1 = "050600dd0000000000000006ff0a590ab1098f9391659e3ad644f24e2676c39bada7ed73271cd633b0f4885c67ec279627d7ab179aff705a20c48690fb27e9265dee811337f698da91790164ef4fa54acd5e8df374de1b698b98db7007fd27c319155678ee009c248197e283f12752f9c85dd3f632ad476260cae7e14f72ba5b2d29c647fed5776bea0a86e286ccfe9fc251f834de164bcc6e6b1a341b2fd7e3301ca85c09a917e4ab20a3ea82c26eea1b3b3d83bb145cb7c4c684f17b6b17cdf3f43dd52622308049d94ec9b945a22e735791b8276cb213ae269a37fe2e65d92590e3b7f1e8df03e110a1493dda7fa91cb9b80bae3ece6cb0"
    private let duplex_phone_2 = "050600dd0000000000000007b77c93af86de4a5b8fe764e3c9fa80a9c93475d27eac9f0b86351a83ef23d1255deead3b7058291d8c45311ebb7f908f4c8fba58df26c4fdef24a80c6d85a3c0fa22e42b364e5b3895f45016017cd0ae5ca4dea1225b0e0cdb9ca9bc0c7483d3d75b57546de1abbdc48ee4e7a53752411fa4c60798b7da0863af1386bb3c4827c6dd8f6121db4915fe280f79f5b797409d019b48145ad64d4a79c0fb2fa3c963be6a0a4b55776baae3d8e34c16c30551fd846c6bda0cd30b99a43d6a678686d3ecf34d42484979203a500a0b8f8a0eab8c226fa73ec2b9bfa9c841216ec0536f42a22a412c3ede740bc2e8267f"
    private let duplex_phone_3 = "050600dd00000000000000083fecade28c8d04957410f19ee37a51f84a419e4e54fb82fac1719734e6b6ae4dcefdc3790fe10778806b1a27f25ff3f6f93f9fe60a228988e8c432c28a3e3872c11598d5230d81d4c70e37dd43434dfc07e481b5722d8a74de34d9f25531509376225225e8d171ea42892a90ed0f7797d3c5555a9d7b3344f4f6b53b0adb870b784a0029655cfcf27f2246faaa2e47d0c1e4405bde3a740dddadda48f504db83990e3cceeddaba9ed31fa30a25461108222ca58a29e1a82853c449b11b34b4dd36eadab4bd6e0969e878bed6542e76e4e9c2456626d8ae3919f54dff26d9917e352c516b655f269ca633124b8a"
    private let duplex_phone_4 = "050600dd0000000000000009471569e763401ada0070551640cffb1f34f7d6894480594ab5c95b2f683659937955bbf0db6351c205c3c65019d3f05983f58afc9e921dd532be7830ad56803c25afa0ab200929801816c9cff98ee5a9e7a90919a5ca7f2a7dc7ab6a6cec42c3ba02681f42b48b2129a35f5aaf563b5c04276c78a612f914dd4b959eca01a34688e594b9dd7e9698821204e91689a566a231e286dcd432dafaec20fd2ef776d32829629a61781b88a34cde7ac4d2cd694c9ef824bfa29e4d7df3c3500df6bb1b4ca061027415ee17d71f8acfda6fa84759fa342837ba668b5e8a042379fb567f76ddc31bf4437d174557593e1e"
    private let duplex_phone_5 = "050600dd000000000000000a545a3e963e6c03768b24d6ef13674baac8cc11e43c3f11eebd563c25d00df9f78cb3713647ad55c386f0486b623258186864b6aa24a494b4547fbc15839e0fe1851ca75441dccbbf588d508a5c80ea6a48076b8308bdf8229ac52402d4f745a8764a60c0a2b0d14956928709780725ec32f2da07d30ac59b3bd665f370ef756c5031ad764e740b10b295ef74ee1659493cfb781b7224a06ee713a0e3883e1afe6aac9924c71d19cbcd5c024e1f96bf1cb9af351f167ae0096cf637be6b7ae0ae666391b7646015442dbe74eb834bf559f12a39d31fa4e342ed0c499098ac4b34389481a8ddf4fc7ed01b114a1f"
    private let duplex_phone_6 = "050600dd000000000000000b9d78ecb23c9b7d0aace9619a7869ae3e50ee16737635448ec4e6a795cafe551fc2466cbd61da62a834a6c8c94f1ff2444adab864ea6a975a0ed34acf4c5e24503580d91500f08bfdb752c36ff6098f1e7beb67c1fe994abda1be336b51598151dac609181689320932399e64217ee4ab46ee9b2292edb0d835241a5eb70ef80aa1c90dbf54f6493cab012d29decb65cf58dae0e7ac730d99597bf0350d124c1e8dc00ab5fc5481e0e183fed6f4073c0c4aa876aa2c09a640c0fa23c640a360b6d6838fa676937b87e4407aea162043260476a70236803cda8f8117a702cc8adb983a75290c58c44030ea335076"
    private let duplex_phone_7 = "050600dd000000000000000cc4de8202b53642d43c170a612a61838be1390ce4ac4f0d20a3e4d37b75549585442188fcf3889e2011ba7ea41ad5c2858f62fb96bc24e03e0f857be1c822c16b189f1962d4f6e7b9601510b070e585dd4780fdb781b47df35ba716edf22198532822e34512d7527e0c3dacdafdd779cf27f88e3de434061526dd9995b5b74f35b30b58a5b52b13cb047da767e4ca292c6f729393b5441249062ef7c00adc83093cce4d89763568e4c84db612316181eb4766144be977bca347b909c591347c7f0071eb6501a910088490cc9dbad6efa55e76ba39d7f99f8646e7b9c5e1bab9719291e4f4228650c464e9a06f49"
    private let duplex_receipt = "050800330000000000000004fe49a55f4db277ff1d9ba5fa3483ef42458ff5a30dcec65dfcd423ddb2d9053b6a70a9007f6a7de6689af4a07104855f5c3b965a3505367c700d4a6853e2dc6efd7ba8"
    private let duplex_receipt_ack = "05070028000000000000000df40c01b5f400976c7292ad3dae1b0301a3346fd964a07828136689e12a0992ef62f7353adf697be2984716b3e0790ba47ef4c637fb7f5428"
    private let duplex_watch_batch_second = "050600dd000000000000000551e4ccfcf832cf4e5bf65f77b37465fafff6af09483cda844cc6e58dffd93bc28cd4acc5d34da710713a128f88ac8da546a3ba287a2cf05e86b2435e15f086282c4287d4d91bd58075dda92b16eb20138581c1bdb1a6048a96b49f61bcece5355a4b1d9b68a3c2e087d248d0b33ba1e9fcaf2ecd96c50265796a0af376a44b85c27ab84e329777c901d99839d5b5e9f95c60a3d0a4b8dc762381a22b89303f65c8829e8750bd487f387f7efb18c886c860d587a6cc38d9e53a8a1b961ba67c5deb095de72be73a2ebcd8bfa014860860defd7ec967cbdfdc8f825638d90334140a4466db13e3d6e6315ba10b6a"
    private let duplex_watch_batch_second_ack = "05070028000000000000000ef62a16860bd89442140a04d336bdf4e40c05466dd7f6da8716764eaf0210910c8d04430a94e441edec40dfcf52b838775adb5052d3125ae0"
    private let duplex_watch_data = "050500360000000000000006cd51c3daffc0dada0055ab402c4dea36e9e11ee39e284e5b3feef5752a6d466dcc7d51caa808b1830e895b162127c075f459f26ab5f14615a5025e4529c9468ba26e2c913808"
    private let duplex_watch_data_ack = "05070028000000000000000f53f2031fcb993b776abc482ab3beefce8a7c838de7297ca33682c23643218a13a29dd5cb3e20e3cf5c7f3147d58bb2ae08a9b19a00f99b22"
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
        XCTAssertEqual(try s.receive(hex(grant),now:7),.accepted(.turnGrant,Data(),reply:hex(grant_ack)))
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
        XCTAssertEqual(kind,.rxAck); XCTAssertTrue(plain.isEmpty); XCTAssertEqual(reply,hex(receipt_ack))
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

    func testNormalDataBoundsAndDuplicate() throws {
        let s=try handshaken()
        let frame=try watchFrame(Data([9,8,7]),kind:5,seq:2)
        guard case let .accepted(kind,plain,reply) = try s.receive(frame,now:6) else { XCTFail(); return }
        XCTAssertEqual(kind,.data); XCTAssertEqual(plain,Data([9,8,7])); XCTAssertEqual(reply.count,68)
        XCTAssertEqual(try s.receive(frame,now:7),.duplicate(reply:reply))
        let t=try handshaken()
        XCTAssertThrowsError(try t.receive(watchFrame(Data(),kind:5,seq:2),now:6))
        XCTAssertFalse(t.active)
        let u=try handshaken()
        XCTAssertThrowsError(try u.receive(watchFrame(Data(repeating:1,count:65),kind:5,seq:2),now:6))
        XCTAssertFalse(u.active)
    }
    func testAuthenticatedWrongAudioDirectionAndCrossedTraffic() throws {
        let s=try handshaken()
        XCTAssertThrowsError(try s.receive(watchFrame(batch(0,kind:6),kind:6,seq:2),now:6))
        XCTAssertFalse(s.active)
        let t=try offered()
        XCTAssertThrowsError(try t.receive(watchFrame(batch(0,kind:2),kind:6,seq:3),now:11))
        XCTAssertFalse(t.active)
        let u=try offered()
        XCTAssertThrowsError(try u.receive(watchFrame(Data([1,2]),kind:5,seq:3),now:11))
        XCTAssertFalse(u.active)
    }
    func testNormalDuplicateNeverRefreshesActivityAndTamper() throws {
        let s=try handshaken()
        let frame=try watchFrame(batch(0,kind:2),kind:6,seq:2)
        guard case let .accepted(_,_,reply) = try s.receive(frame,now:6) else { XCTFail(); return }
        XCTAssertEqual(try s.receive(frame,now:120005),.duplicate(reply:reply))
        XCTAssertFalse(s.tick(120006))
        let t=try handshaken()
        var wrong=frame; wrong[wrong.count-1] ^= 1
        XCTAssertThrowsError(try t.receive(wrong,now:6))
        XCTAssertFalse(t.active)
    }

    func testRealCInterleavedWatchBatchWindowWatchBatch() throws {
        let s=try handshaken()
        XCTAssertEqual(try s.receive(hex(duplex_watch_batch_first),now:7),
            .accepted(.batch,batch(0,kind:2),reply:hex(duplex_watch_batch_first_ack)))
        XCTAssertEqual(try s.receive(hex(duplex_watch_batch_first),now:8),
            .duplicate(reply:hex(duplex_watch_batch_first_ack)))
        XCTAssertEqual(try s.receive(hex(duplex_grant),now:10),
            .accepted(.turnGrant,Data(),reply:hex(duplex_grant_ack)))
        XCTAssertEqual(try s.receive(hex(duplex_watch_batch_first),now:10),.stale)
        for j in 0..<8 { try s.offer(.batch,payload:batch(j),now:11) }
        let wires=[duplex_phone_0,duplex_phone_1,duplex_phone_2,duplex_phone_3,
                   duplex_phone_4,duplex_phone_5,duplex_phone_6,duplex_phone_7].map(hex)
        XCTAssertEqual(try s.wire(index:0,now:12),wires[0])
        XCTAssertEqual(try s.receive(hex(duplex_grant),now:13),.duplicate(reply:hex(duplex_grant_ack)))
        try s.restartWrites(now:13)
        for i in 0..<8 { XCTAssertEqual(try s.wire(index:i,now:UInt32(14+i)),wires[i]) }
        XCTAssertEqual(try s.receive(hex(duplex_receipt),now:23),.accepted(.rxAck,Data(),reply:hex(duplex_receipt_ack)))
        XCTAssertEqual(try s.receive(hex(duplex_receipt),now:24),.duplicate(reply:hex(duplex_receipt_ack)))
        XCTAssertEqual(try s.receive(hex(duplex_watch_batch_second),now:27),
            .accepted(.batch,batch(1,kind:2),reply:hex(duplex_watch_batch_second_ack)))
        XCTAssertEqual(try s.receive(hex(duplex_watch_batch_second),now:28),.duplicate(reply:hex(duplex_watch_batch_second_ack)))
        XCTAssertEqual(try s.receive(hex(duplex_receipt),now:29),.stale)
        let single = Data(batch(2,kind:2).dropFirst(2).prefix(54))
        XCTAssertEqual(try s.receive(hex(duplex_watch_data),now:30),
            .accepted(.data,single,reply:hex(duplex_watch_data_ack)))
        XCTAssertEqual(try s.receive(hex(duplex_watch_data),now:31),.duplicate(reply:hex(duplex_watch_data_ack)))
        XCTAssertTrue(s.active)
    }
}


private final class WakeMockLink:Dex5Transport {
 var sink:((Dex5TransportEvent)->Void)?
 var peer:UUID?,reads:[UUID]=[],writes:[(UUID,Data)]=[],stops=0,subscriptions=0
 func begin(selected:UUID){peer=selected}
 func subscribeWake(){subscriptions+=1}
 func read(id:UUID){reads.append(id)}
 func write(_ value:Data,id:UUID){writes.append((id,value))}
 func stop(){stops+=1}
 func hint(_ data:Data=Data([1])){sink?(.hint(data))}
 func readReply(_ data:Data){sink?(.read(reads.last!,data))}
 func written(){sink?(.written(writes.last!.0))}
}
private final class WakeState {var now:UInt32=0;var foreground=true;var leasePermit=true;var leases=0;var ends=0}
extension Dex5PollTests {
    private var v6_secret: Data { hex("6527c6311f5567e96e585b791f6c8973c8ef7f0adfc80dc36aa17ca6b82e2827") }
    private var v6_hello: Data { hex("0501000000000000000000009800fe87c1204f65e6990638d1c1922e") }
    private var v6_ack: Data { hex("0502000000000000000000009502d6e781cec6e25849a74c34ecc106") }
    private var v6_confirm: Data { hex("05030028000000000000000182b5bd4ec03843500cf8f8185772c06e7097150cca47b247c20cf80b237495c63dc01768b84755d3fd9a883df220057cc84e808e5c13137d") }
    private var v6_finish: Data { hex("0504000000000000000000010e5e094bf3d45b208c8e79e7f83d8546") }
    private var v6_finishAck: Data { hex("05070028000000000000000234f55de4d3fa4a91e63365427eba10e005eb260f5b0468c0d5e1a287db7361a5970c51c1914df4181e2e01879e43c885e395e861e2a785bd") }
    private var v6_data: Data { hex("050500030000000000000002af1bcfec6e3e70f29a3d3e83374d1db8ee1ea6") }
    private var v6_dataAck: Data { hex("0507002800000000000000031a5e4cc2b7f43a7913f998258714d06abc2e1104175a34f9fbf6d21b308a3856ba5ea004fc64bfe676c8b704f86c29e17fe0fab7c0701ae9") }

    private var v6_grant: Data { hex("0509000b0000000000000002ae19ccb4a0a36eff97d432dc3709f321407bcce3cb64db440b3c09") }
    private var v6_grantAck: Data { hex("0507002800000000000000031a5e4cc2b7f43a796b5fee8716f383cc90b3d96d0b0292b18ce5624bbd9895d1495a4c6fddf80134366703f07eead431c6c28fa8aaf3f894") }
    private var v6_phone: Data { hex("0505000100000000000000042bf53a4294287d6d8fcf99bda4ddc1d233") }
    private var v6_receipt: Data { hex("050800330000000000000003ce9d8f5ba881c27fd41ee5dc77492cb54c3a471edf7d6aefb58f0840fb3fb696bd438803ac1309425ea461aab6e987aa56609cf006c8b7c3641b83cb348f0e70f8a90c") }
    private var v6_receiptAck: Data { hex("05070028000000000000000531932d5fc6b87fa794717aaa23236a593df52ed440804f60868eddb2222b820d25f04a04422925dc87bfc8dabc94bea343c15cec36747241") }
    private func profile6(limit:Int=249,read:Int=249,notifyOnly:Bool=true)->Dex5Profile {
        .init(service:Dex5PollSession.serviceUUID,rx:Dex5PollSession.rxUUID,tx:Dex5PollSession.txUUID,
              wake:Dex5PollSession.wakeUUID,rxWriteOnly:true,txReadOnly:true,wakeNotifyOnly:notifyOnly,
              writeValueLimit:limit,qualifiedReadValueLimit:read)
    }
    private func setup6(background:Bool=true,handshake:Bool=true)throws->(Dex6WakeController,WakeMockLink,WakeState){
        let f=WakeMockLink(),st=WakeState(),peer=UUID()
        let c=Dex6WakeController(transport:f,clock:{st.now},foreground:{st.foreground},
            beginWakeLease:{st.leases+=1;return st.leasePermit},endWakeLease:{st.ends+=1})
        try c.connect(selected:peer,ownerConfirmed:true,boardQualified:true,backgroundConfirmed:background)
        XCTAssertEqual(f.subscriptions,0);XCTAssertTrue(f.writes.isEmpty)
        f.sink?(.discovered(peer,profile6()))
        XCTAssertTrue(c.canArm);XCTAssertEqual(f.subscriptions,0);XCTAssertTrue(f.writes.isEmpty)
        var raw=Data((1...16).map(UInt8.init))
        var seed=try Dex6Enrollment.derive(seed:&raw)
        XCTAssertTrue(raw.isEmpty);XCTAssertEqual(seed,v6_secret)
        try c.arm(secret:&seed,localSubmitConfirmed:true)
        XCTAssertTrue(seed.isEmpty);XCTAssertEqual(f.subscriptions,1);XCTAssertTrue(f.writes.isEmpty)
        f.sink?(.subscribed)
        XCTAssertEqual(f.writes.last?.1,v6_hello)
        if handshake{
            f.written();st.now+=49;c.tick();XCTAssertTrue(f.reads.isEmpty)
            st.now+=1;c.tick();XCTAssertEqual(f.reads.count,1)
            f.readReply(v6_ack);XCTAssertEqual(f.writes.last?.1,v6_confirm)
            f.written();st.now+=50;c.tick();XCTAssertEqual(f.reads.count,2)
            f.readReply(v6_finish);XCTAssertEqual(f.writes.last?.1,v6_finishAck)
            f.written();XCTAssertTrue(c.ready)
        }
        return(c,f,st)
    }
    func testV6DomainsAndTypedSeed()throws{
        XCTAssertEqual(Dex5PollSession.serviceUUID,"7D9E5F20-4C1B-4A38-91E8-68B5A10FD601")
        XCTAssertEqual(Dex5PollSession.wakeUUID,"7D9E5F20-4C1B-4A38-91E8-68B5A10FD604")
        var wrong=Data(repeating:0,count:16)
        XCTAssertThrowsError(try Dex6Enrollment.derive(seed:&wrong));XCTAssertTrue(wrong.isEmpty)
        var raw=Data((1...16).map(UInt8.init))
        XCTAssertEqual(try Dex6Enrollment.derive(seed:&raw),v6_secret);XCTAssertTrue(raw.isEmpty)
        XCTAssertNil(profile6(limit:248).limit);XCTAssertNil(profile6(read:248).limit)
        XCTAssertNil(profile6(notifyOnly:false).limit);XCTAssertEqual(profile6().limit,249)
    }
    func testBackgroundOpaqueHintNoTimerAndDuplicateDelivery()throws{
        let(c,f,st)=try setup6()
        var delivered:[Data]=[];c.onWatchData={_,d in delivered.append(d)}
        st.foreground=false;c.didEnterBackground()
        let prior=f.reads.count
        st.now=100;c.tick();XCTAssertEqual(f.reads.count,prior)
        f.hint();XCTAssertEqual(st.leases,1);XCTAssertEqual(f.reads.count,prior+1)
        f.hint();f.hint();XCTAssertEqual(f.reads.count,prior+1)
        XCTAssertTrue(delivered.isEmpty)
        f.readReply(v6_data);XCTAssertEqual(f.writes.last?.1,v6_dataAck);XCTAssertTrue(delivered.isEmpty)
        f.written();XCTAssertEqual(delivered,[Data([1,2,3])])
        XCTAssertEqual(f.reads.count,prior+2)
        f.readReply(v6_data);XCTAssertEqual(f.writes.last?.1,v6_dataAck)
        f.written();XCTAssertEqual(delivered.count,1);XCTAssertEqual(st.ends,1)
        let reads=f.reads.count;st.now+=100;c.tick();XCTAssertEqual(f.reads.count,reads)
        c.close();XCTAssertEqual(f.stops,1)
    }
    func testBackgroundLeaseDenialExpiryAndRevocation()throws{
        let(c,f,st)=try setup6();st.foreground=false;c.didEnterBackground();st.leasePermit=false
        let n=f.reads.count;f.hint();XCTAssertFalse(c.ready);XCTAssertEqual(f.reads.count,n)
        let(d,g,t)=try setup6();t.foreground=false;d.didEnterBackground();g.hint()
        let saved=g.sink;d.expiration();XCTAssertEqual(t.ends,1);XCTAssertFalse(d.ready)
        saved?(.read(g.reads.last!,v6_data));XCTAssertEqual(g.stops,1)
        let(e,h,x)=try setup6();x.foreground=false;e.didEnterBackground();h.hint();h.sink?(.revoked)
        XCTAssertFalse(e.ready);XCTAssertEqual(x.ends,1)
    }
    func testBackgroundConsentFreshSessionAndExpiredSuspension()throws{
        let(c,f,st)=try setup6(background:false)
        st.foreground=false;c.didEnterBackground();XCTAssertFalse(c.ready);XCTAssertEqual(f.stops,1)
        let(d,g,t)=try setup6(handshake:false)
        t.foreground=false;d.didEnterBackground();XCTAssertFalse(d.ready);XCTAssertEqual(g.stops,1)
        let(e,h,x)=try setup6();x.foreground=false;e.didEnterBackground()
        let n=h.reads.count;x.now += 120000;h.hint()
        XCTAssertFalse(e.ready);XCTAssertEqual(h.reads.count,n)
    }
    func testBadHintAndUnauthenticatedDataNeverDelivered()throws{
        let(c,f,st)=try setup6();var outputs=0;c.onWatchData={_,_ in outputs+=1}
        st.foreground=false;c.didEnterBackground();let n=f.reads.count
        f.hint(Data([2]));XCTAssertEqual(f.reads.count,n);XCTAssertFalse(c.ready);XCTAssertEqual(outputs,0)
        let(d,g,t)=try setup6();d.onWatchData={_,_ in outputs+=1}
        t.foreground=false;d.didEnterBackground();g.hint()
        var bad=v6_data;bad[bad.count-1]^=1;g.readReply(bad)
        XCTAssertFalse(d.ready);XCTAssertEqual(outputs,0);XCTAssertEqual(t.ends,1)
    }

    func testTwoPhaseNoSecretOrCCCBeforeLocalSubmitAndNoReconnect()throws{
        let f=WakeMockLink(),st=WakeState(),peer=UUID()
        let c=Dex6WakeController(transport:f,clock:{st.now},foreground:{st.foreground},
            beginWakeLease:{true},endWakeLease:{})
        try c.connect(selected:peer,ownerConfirmed:true,boardQualified:true,backgroundConfirmed:true)
        f.sink?(.discovered(peer,profile6()))
        XCTAssertTrue(c.canArm);XCTAssertEqual(f.subscriptions,0);XCTAssertTrue(f.writes.isEmpty)
        var seed=v6_secret
        XCTAssertThrowsError(try c.arm(secret:&seed,localSubmitConfirmed:false))
        XCTAssertTrue(seed.isEmpty);XCTAssertFalse(c.canArm);XCTAssertEqual(f.subscriptions,0)
        let g=WakeMockLink()
        let d=Dex6WakeController(transport:g,clock:{st.now},foreground:{st.foreground},beginWakeLease:{true},endWakeLease:{})
        try d.connect(selected:peer,ownerConfirmed:true,boardQualified:true,backgroundConfirmed:true)
        g.sink?(.discovered(peer,profile6()));g.sink?(.revoked)
        var other=v6_secret
        XCTAssertThrowsError(try d.arm(secret:&other,localSubmitConfirmed:true))
        XCTAssertTrue(other.isEmpty);XCTAssertEqual(g.subscriptions,0)
        let h=WakeMockLink()
        let e=Dex6WakeController(transport:h,clock:{st.now},foreground:{st.foreground},beginWakeLease:{true},endWakeLease:{})
        try e.connect(selected:peer,ownerConfirmed:true,boardQualified:true,backgroundConfirmed:true)
        h.sink?(.discovered(peer,profile6()))
        var third=v6_secret;try e.arm(secret:&third,localSubmitConfirmed:true)
        h.sink?(.discovered(peer,profile6())) // reconnect/discovery invalidates armed session
        h.sink?(.subscribed)
        XCTAssertEqual(h.stops,1);XCTAssertTrue(h.writes.isEmpty)
    }
    func testTwoPhaseArmTimeoutAndBackgroundNoSubscription()throws{
        let f=WakeMockLink(),st=WakeState(),peer=UUID()
        let c=Dex6WakeController(transport:f,clock:{st.now},foreground:{st.foreground},beginWakeLease:{true},endWakeLease:{})
        try c.connect(selected:peer,ownerConfirmed:true,boardQualified:true,backgroundConfirmed:true)
        f.sink?(.discovered(peer,profile6()));st.now=60000;c.tick()
        XCTAssertFalse(c.canArm);XCTAssertEqual(f.subscriptions,0)
        let g=WakeMockLink()
        let d=Dex6WakeController(transport:g,clock:{st.now},foreground:{st.foreground},beginWakeLease:{true},endWakeLease:{})
        try d.connect(selected:peer,ownerConfirmed:true,boardQualified:true,backgroundConfirmed:true)
        g.sink?(.discovered(peer,profile6()));st.foreground=false;d.didEnterBackground()
        XCTAssertFalse(d.canArm);XCTAssertEqual(g.subscriptions,0)
    }

    func testHandshakeForegroundPollWithoutAnyWakeAndNoEstablishedTimerPoll()throws{
        let(c,f,st)=try setup6()
        XCTAssertTrue(c.ready);XCTAssertEqual(f.reads.count,2)
        st.now+=50;c.tick();st.now+=50;c.tick()
        XCTAssertEqual(f.reads.count,2)
        f.hint();XCTAssertEqual(f.reads.count,3)
        f.readReply(Data());st.now+=100;c.tick();XCTAssertEqual(f.reads.count,3)
        c.close()
    }
    func testAuthenticatedGrantIDAndCommitOnlyAfterFinalAckResponse()throws{
        let(c,f,st)=try setup6()
        var offeredIDs:[UInt64]=[],commits:[UInt64]=[]
        c.prepareWindow={id,count,budget,limit in
            offeredIDs.append(id);XCTAssertEqual(count,1);XCTAssertEqual(budget,29);XCTAssertEqual(limit,249)
            return [.init(kind:.data,data:Data([66]))]
        }
        c.onWindowCommitted={commits.append($0)}
        st.foreground=false;c.didEnterBackground()
        f.hint();f.readReply(v6_grant)
        XCTAssertEqual(offeredIDs,[2]);XCTAssertEqual(f.writes.last?.1,v6_grantAck)
        f.written();XCTAssertEqual(f.writes.last?.1,v6_phone);f.written()
        XCTAssertTrue(commits.isEmpty)
        f.hint();f.readReply(v6_receipt);XCTAssertEqual(f.writes.last?.1,v6_receiptAck)
        XCTAssertTrue(commits.isEmpty);f.written();XCTAssertEqual(commits,[2])
        f.hint();f.readReply(v6_receipt);f.written();XCTAssertEqual(commits,[2])
        XCTAssertEqual(offeredIDs,[2])
        let(d,g,_)=try setup6()
        d.prepareWindow={_,_,_,_ in [.init(kind:.data,data:Data([66]))]}
        d.onWindowCommitted={_ in XCTFail("commit after write failure")}
        g.hint();g.readReply(v6_grant);g.written();g.written()
        g.hint();g.readReply(v6_receipt);g.sink?(.revoked)
        XCTAssertFalse(d.ready)
    }
}
