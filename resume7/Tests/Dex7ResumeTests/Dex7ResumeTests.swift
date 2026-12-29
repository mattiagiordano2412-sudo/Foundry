import Foundation
import XCTest
@testable import Dex7Resume
final class Dex7ResumeTests:XCTestCase {
    final class Environment {var live=true;var gen:UInt64=9;var base:UInt8
        init(_ base:UInt8){self.base=base}
        func policy(storage:Bool=true)->Dex7Policy{
            Dex7Policy(storageQualified:storage,entropyQualified:true,ownerQualified:true,localTapQualified:true,
               alive:{self.live && $0.generation==self.gen},random:{Data((0..<32).map{self.base &+ UInt8($0)})})
        }
    }
    private func hex(_ s:String)->Data{let c=Array(s);return Data(stride(from:0,to:c.count,by:2).map{UInt8(String(c[$0...$0+1]),radix:16)!})}
    private let m1 = "0701202122232425262728292a2b2c2d2e2f404142434445464748494a4b4c4d4e4f606162636465666768696a6b6c6d6e6f0000000000000009808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f0000000000000000000000000000000000000000000000000000000000000000f310b6f267bcab30c99028857365fc012bdc7283250f982b2faa3d0c14bb37c7"
    private let m2 = "0702202122232425262728292a2b2c2d2e2f404142434445464748494a4b4c4d4e4f606162636465666768696a6b6c6d6e6f0000000000000009808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc36ee27c73a8e5d02e1434a0b0414428a4f2d4c29ff8703eb495bb9e9b258654"
    private let m3 = "0703202122232425262728292a2b2c2d2e2f404142434445464748494a4b4c4d4e4f606162636465666768696a6b6c6d6e6f0000000000000009808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebf4209c8f9d39a41b43240b07436b0c59f783be1a4705cc5b97b05cacd5d2ee70c"
    private let m4 = "0704202122232425262728292a2b2c2d2e2f404142434445464748494a4b4c4d4e4f606162636465666768696a6b6c6d6e6f0000000000000009808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebff5b19294aee14e5b4b96d389cb3a5953fa685cc62b53be027ca36cc9eaed5150"
    private let secret = "2911528a9660ae7bc1fefd7972a8d6e9e09dcb357b4c7cb8aacef694aae643b6"

    private func binding(gen:UInt64=9,phoneBase:UInt8=0x40)->Dex7Binding{
        .init(pair:Data((0x20..<0x30).map(UInt8.init)),phone:Data((0..<16).map{phoneBase+UInt8($0)}),
           watch:Data((0x60..<0x70).map(UInt8.init)),generation:gen)
    }
    private func make(_ role:Dex7Resume.Role,_ env:Environment,_ now:UInt32=0,b: Dex7Binding?=nil)throws->Dex7Resume{
        var root=Data((1...32).map(UInt8.init));let s=try Dex7Resume(root:&root,binding:b ?? binding(),policy:env.policy(),role:role,now:now)
        XCTAssertTrue(root.isEmpty);return s
    }
    func testCExactFourMessagesAndFreshSecret()throws{
        let p=try make(.phone,Environment(0x80)),w=try make(.watch,Environment(0xa0))
        XCTAssertEqual(try p.start(now:1),hex(m1))
        XCTAssertEqual(try w.receive(hex(m1),now:2),hex(m2))
        XCTAssertEqual(try p.receive(hex(m2),now:3),hex(m3))
        XCTAssertEqual(try w.receive(hex(m3),now:4),hex(m4))
        XCTAssertNil(try p.receive(hex(m4),now:5))
        XCTAssertEqual(try p.take(now:6),hex(secret));XCTAssertEqual(try w.take(now:6),hex(secret))
        XCTAssertTrue(p.closed);XCTAssertTrue(w.closed)
        XCTAssertThrowsError(try p.take(now:7))
    }
    func testReplayAndRoleReflection()throws{
        let w=try make(.watch,Environment(0xc0))
        XCTAssertNotEqual(try w.receive(hex(m1),now:1),hex(m2))
        XCTAssertThrowsError(try w.receive(hex(m3),now:2));XCTAssertTrue(w.closed)
        let p=try make(.phone,Environment(0x80));_ = try p.start(now:1)
        XCTAssertThrowsError(try p.receive(hex(m1),now:2));XCTAssertTrue(p.closed)
    }
    func testIdentityGenerationTamperAndSameNonce()throws{
        let env=Environment(0xa0)
        let wrong=try make(.watch,env,b:binding(phoneBase:0x41))
        XCTAssertThrowsError(try wrong.receive(hex(m1),now:1))
        env.gen=10;let rollback=try make(.watch,env,b:binding(gen:10))
        XCTAssertThrowsError(try rollback.receive(hex(m1),now:1))
        env.gen=9;let bad=try make(.watch,env)
        var frame=hex(m1);frame[153]^=1
        XCTAssertThrowsError(try bad.receive(frame,now:1))
        let same=try make(.watch,Environment(0x80))
        XCTAssertThrowsError(try same.receive(hex(m1),now:1))
    }
    func testTimeoutRevocationAndNoPrematureTake()throws{
        let env=Environment(0x80),p=try make(.phone,env,UInt32.max-5)
        XCTAssertTrue(p.tick(9993));XCTAssertFalse(p.tick(9994))
        let q=try make(.phone,env);env.live=false
        XCTAssertThrowsError(try q.start(now:1))
        env.live=true;let w=try make(.watch,env)
        XCTAssertThrowsError(try w.take(now:1));XCTAssertTrue(w.closed)
    }
    func testStorageGateConsumesRoot()throws{
        let env=Environment(0x80);var root=Data((1...32).map(UInt8.init))
        XCTAssertThrowsError(try Dex7Resume(root:&root,binding:binding(),policy:env.policy(storage:false),role:.phone,now:0))
        XCTAssertTrue(root.isEmpty)
    }

    final class RAMEnv{
        var live=true,tap=false,wake=false,idle=true,draws:UInt8=0
        func policy()->Dex7RAMPolicy{
            .init(ramQualified:true,ownerQualified:true,localTapQualified:true,enrollmentQualified:true,
              monotonicQualified:true,revokeBarrierQualified:true,phoneRNGQualified:true,phoneWakeQualified:true,
              ownerLive:{_ in self.live},consumeLocalTap:{_ in let t=self.tap;self.tap=false;return t},
              authorizePhoneWake:{_ in let t=self.wake;self.wake=false;return t},
              trafficIdle:{self.idle},phoneRandom:{self.draws &+= 1;return Data((0..<32).map{0x80 &+ UInt8($0) &+ self.draws})})
        }
    }
    func testRAMPairRepeatedFreshResumeAfterExpiredTrafficSession()throws{
        let pe=RAMEnv(),we=RAMEnv()
        var a=Data((1...32).map(UInt8.init)),b=a
        let p=try Dex7RAMPair(root:&a,binding:binding(),policy:pe.policy(),role:.phone,confirmed:true)
        let w=try Dex7RAMPair(root:&b,binding:binding(),policy:we.policy(),role:.watch,confirmed:true)
        XCTAssertTrue(a.isEmpty);XCTAssertTrue(b.isEmpty)
        XCTAssertThrowsError(try p.open(now:0))
        func run(_ now:UInt32)throws->(Data,Data){
            pe.wake=true;we.tap=true
            try p.open(now:now);try w.open(now:now)
            let m1=try p.start(now:now),m2=try XCTUnwrap(w.receive(m1,now:now))
            let m3=try XCTUnwrap(p.receive(m2,now:now)),m4=try XCTUnwrap(w.receive(m3,now:now))
            XCTAssertNil(try p.receive(m4,now:now));let key=try p.take(now:now)
            XCTAssertEqual(key,try w.take(now:now));return(key,m2)
        }
        let first=try run(0);let second=try run(600001)
        XCTAssertNotEqual(first.0,second.0);XCTAssertNotEqual(first.1,second.1)
        XCTAssertEqual(w.counter,2);XCTAssertEqual(we.draws,0)
        we.idle=false;we.tap=true;XCTAssertThrowsError(try w.open(now:600002))
        we.idle=true;XCTAssertThrowsError(try w.open(now:600003));try w.open(now:601001);XCTAssertEqual(w.counter,3);w.endAttempt()
        XCTAssertTrue(w.active);w.revoke();XCTAssertFalse(w.active)
        XCTAssertThrowsError(try w.open(now:601002))
        pe.live=false;XCTAssertThrowsError(try p.open(now:600005));XCTAssertFalse(p.active)
    }

    func testRAMAttemptRateAndRoleSpecificWake()throws{
        let env=RAMEnv();var root=Data((1...32).map(UInt8.init))
        let p=try Dex7RAMPair(root:&root,binding:binding(),policy:env.policy(),role:.phone,confirmed:true)
        env.tap=true;XCTAssertThrowsError(try p.open(now:0))
        for i in 0..<6{
            env.wake=true;try p.open(now:UInt32(i*1000));p.endAttempt()
        }
        env.wake=true;XCTAssertThrowsError(try p.open(now:6000));XCTAssertEqual(p.counter,6)
        try p.open(now:60000);XCTAssertEqual(p.counter,7);p.revoke()
        XCTAssertFalse(p.active)
    }
}
