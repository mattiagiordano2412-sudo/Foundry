import XCTest
import Foundation
@testable import DexLinkCore
#if canImport(CryptoKit) && canImport(Security)
@testable import DexLinkBluetooth
#endif

final class DexLinkTests: XCTestCase {
    struct AudioVector: Decodable { let pcm, adpcm, decoded: String }
    struct PacketVector: Decodable { let kind: UInt8; let session, sequence: UInt16; let payload, packet: String }
    struct Vectors: Decodable { let audio: [AudioVector]; let packets:[PacketVector] }
    private func bytes(_ hex:String) -> Data {
        let c = Array(hex); precondition(c.count%2==0)
        return Data(stride(from:0,to:c.count,by:2).map {UInt8(String(c[$0...($0+1)]),radix:16)!})
    }
    private func frame() -> Data { DexADPCM.pcmData((0..<80).map { Int16($0*100-4000) }) }
    private func packet(_ kind:DexKind,_ sequence:UInt16,_ payload:Data=Data(),session:UInt16=1) -> Data {
        try! DexPacket(kind:kind,session:session,sequence:sequence,payload:payload).packed()
    }
    private func controls(_ effects:[DexEffect]) -> [DexPacket] {
        effects.compactMap { if case let .send(data) = $0 { return try? DexPacket.unpack(data) }; return nil }
    }
    func testCParity() throws {
        let url = try XCTUnwrap(Bundle.module.url(forResource:"c_vectors",withExtension:"json"))
        let vectors = try JSONDecoder().decode(Vectors.self,from:Data(contentsOf:url))
        XCTAssertEqual(vectors.audio.count,106)
        for v in vectors.audio {
            XCTAssertEqual(try DexADPCM.encode(bytes(v.pcm)),bytes(v.adpcm))
            XCTAssertEqual(try DexADPCM.decode(bytes(v.adpcm)),bytes(v.decoded))
        }
        XCTAssertEqual(vectors.packets.count,110)
        for v in vectors.packets {
            let p = try DexPacket(kind:XCTUnwrap(DexKind(rawValue:v.kind)),session:v.session,sequence:v.sequence,payload:bytes(v.payload))
            XCTAssertEqual(p.packed(),bytes(v.packet));XCTAssertEqual(try DexPacket.unpack(bytes(v.packet)),p)
        }
    }
    func testMalformedFrames() throws {
        let p=packet(.start,0)
        for i in 0..<p.count { var b=p;b[i]^=1;XCTAssertThrowsError(try DexPacket.unpack(b)) }
        XCTAssertThrowsError(try DexPacket.unpack(p.dropLast()))
        XCTAssertThrowsError(try DexPacket(kind:.start,session:0,sequence:0))
        XCTAssertThrowsError(try DexPacket(kind:.audio,session:1,sequence:1,payload:Data(repeating:0,count:43)))
        var a=try DexADPCM.encode(frame());a[2]=89;XCTAssertThrowsError(try DexADPCM.decode(a))
        a[2]=0;a[3]=1;XCTAssertThrowsError(try DexADPCM.decode(a));XCTAssertThrowsError(try DexADPCM.encode(Data()))
    }
    func testAuthenticationAndSuccessfulTurn() throws {
        let s=DexSession(); let audio=try DexADPCM.encode(frame())
        XCTAssertFalse(s.receive(packet(.start,0),now:0).accepted)
        XCTAssertEqual(s.link(true),[.phase(.idle)])
        let started=s.receive(packet(.start,0),now:0)
        XCTAssertTrue(started.accepted); XCTAssertEqual(controls(started.effects).first?.payload,Data([2,0]))
        for i in 1...20 { XCTAssertTrue(s.receive(packet(.audio,UInt16(i),audio),now:Double(i)*0.005).accepted) }
        let ended=s.receive(packet(.end,21),now:0.11)
        XCTAssertTrue(ended.accepted)
        let ticket=try XCTUnwrap(s.ticket)
        let decoded = try DexADPCM.decode(audio)
        var expected = Data(); for _ in 0..<20 { expected.append(decoded) }
        XCTAssertEqual(ended.effects.last,.answer(ticket,expected))
        let effects=s.answered(ticket,pcm:frame()+Data([1,0]),now:0.2)
        XCTAssertEqual(controls(effects).first?.payload,Data([4,0]))
        XCTAssertTrue(s.tick(now:0.23,writable:true).isEmpty)
        XCTAssertTrue(s.tick(now:0.25,writable:false).isEmpty)
        var playback:[DexPacket]=[]
        playback += controls(s.tick(now:0.251,writable:true))
        playback += controls(s.tick(now:0.256,writable:true))
        playback += controls(s.tick(now:0.261,writable:true))
        XCTAssertEqual(playback.filter{$0.kind == .playback}.count,2)
        XCTAssertEqual(playback.last?.payload,Data([1,0])); XCTAssertEqual(s.phase,.idle)
        XCTAssertNil(s.ticket); XCTAssertTrue(s.answered(ticket,pcm:frame(),now:1).isEmpty)
        XCTAssertFalse(s.receive(packet(.start,0),now:1).accepted)
        XCTAssertTrue(s.receive(packet(.start,0,session:2),now:1).accepted)
    }
    func testDroppedPacketReplayAndCancel() throws {
        let s=DexSession(), audio=try DexADPCM.encode(frame()); _=s.link(true)
        XCTAssertTrue(s.receive(packet(.start,0),now:0).accepted)
        XCTAssertFalse(s.receive(packet(.start,0),now:0).accepted)
        XCTAssertTrue(s.receive(packet(.audio,1,audio),now:0.01).accepted)
        XCTAssertFalse(s.receive(packet(.audio,1,audio),now:0.01).accepted); XCTAssertEqual(s.phase,.listen)
        let gap=s.receive(packet(.audio,3,audio),now:0.02)
        XCTAssertFalse(gap.accepted); XCTAssertEqual(s.phase,.idle); XCTAssertEqual(controls(gap.effects).first?.kind,.cancel)
        XCTAssertFalse(s.receive(packet(.start,0),now:0.03).accepted)
        XCTAssertTrue(s.receive(packet(.start,0,session:2),now:0.04).accepted)
        let cancel=s.receive(packet(.cancel,5,session:2),now:0.05)
        XCTAssertTrue(cancel.accepted); XCTAssertNil(s.ticket)
    }
    func testTimeoutAndReconnectRejectStaleWorker() throws {
        let s=DexSession(), audio=try DexADPCM.encode(frame()); _=s.link(true)
        _=s.receive(packet(.start,0),now:0)
        for i in 1...20 { _=s.receive(packet(.audio,UInt16(i),audio),now:0.1) }
        _=s.receive(packet(.end,21),now:0.2)
        let old=try XCTUnwrap(s.ticket)
        XCTAssertTrue(s.link(false).contains(.cancelAnswer)); XCTAssertFalse(s.authenticated)
        XCTAssertTrue(s.answered(old,pcm:frame(),now:0.3).isEmpty)
        _=s.link(true); _=s.receive(packet(.start,0),now:0.4)
        XCTAssertNotEqual(s.ticket,old)
        XCTAssertTrue(s.answered(old,pcm:frame(),now:0.5).isEmpty)
        XCTAssertTrue(s.tick(now:32,writable:true).contains(.cancelAnswer));XCTAssertEqual(s.phase,.idle)
    }
    func testSequenceWrapAndTooShortCapture() {
        let s=DexSession();_=s.link(true)
        XCTAssertTrue(s.receive(packet(.start,0,session:65535),now:0).accepted)
        XCTAssertFalse(s.receive(packet(.end,1,session:65535),now:0.01).accepted)
        XCTAssertTrue(s.receive(packet(.start,0,session:1),now:0.02).accepted)
        XCTAssertFalse(s.receive(packet(.start,0,session:65535),now:0.03).accepted)
    }
    func testPlaybackBackpressureFailsClosed() throws {
        let s=DexSession(maxPlaybackLag:0.1),audio=try DexADPCM.encode(frame());_=s.link(true)
        _=s.receive(packet(.start,0),now:0)
        for i in 1...20 { _=s.receive(packet(.audio,UInt16(i),audio),now:0.1) }
        _=s.receive(packet(.end,21),now:0.2);_=s.answered(try XCTUnwrap(s.ticket),pcm:frame(),now:0.3)
        XCTAssertTrue(s.tick(now:0.4,writable:false).isEmpty)
        XCTAssertTrue(s.tick(now:0.6,writable:false).contains(.resetTransport)); XCTAssertFalse(s.authenticated)
    }
    func testMaximumCaptureAndReplyLimits() throws {
        let s=DexSession(), audio=try DexADPCM.encode(frame());_=s.link(true)
        _=s.receive(packet(.start,0),now:0)
        for i in 1...DexSession.maxCaptureFrames {
            XCTAssertTrue(s.receive(packet(.audio,UInt16(i),audio),now:Double(i)*0.005).accepted)
        }
        let excess=s.receive(packet(.audio,UInt16(DexSession.maxCaptureFrames+1),audio),now:30.005)
        XCTAssertFalse(excess.accepted); XCTAssertNil(s.ticket); XCTAssertTrue(excess.effects.contains(.cancelAnswer))
        _=s.receive(packet(.start,0,session:2),now:31)
        for i in 1...20 { _=s.receive(packet(.audio,UInt16(i),audio,session:2),now:31.1) }
        _=s.receive(packet(.end,21,session:2),now:31.2)
        let ticket=try XCTUnwrap(s.ticket)
        let tooLong=Data(repeating:0,count:DexSession.maxPlaybackFrames*DexADPCM.pcmBytes+2)
        XCTAssertTrue(s.answered(ticket,pcm:tooLong,now:31.3).contains(.cancelAnswer)); XCTAssertNil(s.ticket)
    }
    func testWrongDirectionFailsClosed() {
        let s=DexSession();_=s.link(true)
        _=s.receive(packet(.start,0),now:0)
        let invalid=s.receive(packet(.status,1,Data([3,0])),now:0.1)
        XCTAssertFalse(invalid.accepted);XCTAssertEqual(s.phase,.idle)
        XCTAssertEqual(controls(invalid.effects).first?.kind,.cancel)
    }
    #if canImport(CryptoKit) && canImport(Security)
    func testMutualAuthenticationCVector() throws {
        let key=Data((0..<32).map { UInt8($0) }), c=bytes("101112131415161718191a1b1c1d1e1f")
        let watch=bytes("44410102a0a1a2a3a4a5a6a7a8a9aaabacadaeaff7584610324c7055303ead4bd57180766f31f791472bbaac30683a8554364ef7")
        let phone=bytes("44410103b10335292bdb22a2fac70a4e120ef51d17adca193f9003630196fe4c543acef5")
        let ack=bytes("4441010482c3105f5b9cf2642c3845ef04c60032cfcd528bb61f97c3052c76468093bf07")
        let h=try DexAuthHandshake(testKey:key,testNonce:c)
        XCTAssertFalse(h.authenticated);XCTAssertEqual(try h.start(),Data([0x44,0x41,1,1])+c)
        XCTAssertEqual(try h.receive(watch),phone);XCTAssertFalse(h.authenticated)
        XCTAssertNil(try h.receive(ack));XCTAssertTrue(h.authenticated)
        XCTAssertThrowsError(try h.receive(ack));XCTAssertFalse(h.authenticated)
        let wrong=try DexAuthHandshake(testKey:key,testNonce:c);_=try wrong.start()
        var corrupted=watch;corrupted[51]^=1;XCTAssertThrowsError(try wrong.receive(corrupted));XCTAssertFalse(wrong.authenticated)
    }
    #endif
}
