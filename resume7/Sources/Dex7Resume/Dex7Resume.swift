import Foundation
import CryptoKit

/// Held protocol reference only. No Keychain, flash, radio, or enrollment UI.
struct Dex7Binding:Equatable {
    let pair:Data,phone:Data,watch:Data,generation:UInt64
    var valid:Bool {generation != 0 && [pair,phone,watch].allSatisfy{$0.count==16 && $0.contains{$0 != 0}} && phone != watch}
    var wire:Data {pair+phone+watch+Data((0..<8).map{UInt8(truncatingIfNeeded:generation>>(56-8*$0))})}
}
struct Dex7Policy {
    let storageQualified:Bool,entropyQualified:Bool,ownerQualified:Bool,localTapQualified:Bool
    let alive:(Dex7Binding)->Bool
    let random:()->Data?
}
final class Dex7Resume {
    enum Role {case phone,watch}
    enum Rejected:Error{case invalid}
    private let binding:Dex7Binding,policy:Dex7Policy,role:Role,started:UInt32
    private var mac:SymmetricKey?,kdf:SymmetricKey?,secret:Data?
    private var na=Data(repeating:0,count:32),nb=Data(repeating:0,count:32)
    private var step=0
    private(set)var closed=false
    var ready:Bool{!closed && secret != nil}
    private static let macLabel=Data("DexLink-v7 owner resume mac key v1".utf8)
    private static let kdfLabel=Data("DexLink-v7 owner resume derive key v1".utf8)
    private static let frameDomain=Data("DexLink-v7 owner resume authentication v1".utf8)
    private static let sessionDomain=Data("DexLink-v7 owner resume session v1".utf8)
    private static func hmac(_ key:SymmetricKey,_ bytes:Data)->Data{
        Data(HMAC<SHA256>.authenticationCode(for:bytes,using:key))
    }
    private static func nonceOK(_ p:Data)->Bool{p.count==32 && p.contains{$0 != 0}}
    init(root:inout Data,binding:Dex7Binding,policy:Dex7Policy,role:Role,now:UInt32)throws{
        defer{root.resetBytes(in:root.startIndex..<root.endIndex);root.removeAll()}
        guard binding.valid,Self.nonceOK(root),policy.storageQualified,policy.entropyQualified,
            policy.ownerQualified,policy.localTapQualified,policy.alive(binding),
            let nonce=policy.random(),Self.nonceOK(nonce),policy.alive(binding) else{throw Rejected.invalid}
        self.binding=binding;self.policy=policy;self.role=role;self.started=now
        let key=SymmetricKey(data:root)
        mac=SymmetricKey(data:Self.hmac(key,Self.macLabel+binding.wire))
        kdf=SymmetricKey(data:Self.hmac(key,Self.kdfLabel+binding.wire))
        if role == .phone{na=nonce}else{nb=nonce}
    }
    func close(){
        closed=true;mac=nil;kdf=nil
        if let n=secret?.count {secret?.resetBytes(in:0..<n)}
        secret=nil;na.resetBytes(in:0..<na.count);nb.resetBytes(in:0..<nb.count);step=0
    }
    func tick(_ now:UInt32)->Bool{
        guard !closed,now &- started<10_000,policy.alive(binding) else{close();return false}
        return true
    }
    private func emit(_ kind:UInt8)throws->Data{
        guard let key=mac else{throw Rejected.invalid}
        let b=Data([7,kind])+binding.wire+na+nb
        return b+Self.hmac(key,Self.frameDomain+b)
    }
    private func derive()throws{
        guard let key=kdf else{throw Rejected.invalid}
        secret=Self.hmac(key,Self.sessionDomain+binding.wire+na+nb+Data([1]))
        mac=nil;kdf=nil
    }
    func start(now:UInt32)throws->Data{
        do{
            guard tick(now),role == .phone,step==0 else{throw Rejected.invalid}
            let b=try emit(1);step=1;return b
        }catch{close();throw Rejected.invalid}
    }
    /// Returns exact next handshake bytes, or nil after final confirmation.
    /// No duplicate acceptance or automatic retransmit; loss requires new nonce/attempt.
    func receive(_ frame:Data,now:UInt32)throws->Data?{
        do{
            guard tick(now),!ready,let key=mac,frame.count==154 else{throw Rejected.invalid}
            let b=Array(frame),a=Data(b[58..<90]),w=Data(b[90..<122])
            guard b[0]==7,Data(b[2..<58])==binding.wire,
                HMAC<SHA256>.isValidAuthenticationCode(Data(b[122..<154]),authenticating:Self.frameDomain+Data(b.prefix(122)),using:key) else{throw Rejected.invalid}
            let result:Data?
            switch (role,step,b[1]) {
            case (.watch,0,1) where Self.nonceOK(a) && !w.contains(where:{$0 != 0}) && a != nb:
                na=a;result=try emit(2);step=2
            case (.phone,1,2) where a==na && Self.nonceOK(w) && w != na:
                nb=w;result=try emit(3);step=3
            case (.watch,2,3) where a==na && w==nb:
                result=try emit(4);try derive();step=4
            case (.phone,3,4) where a==na && w==nb:
                try derive();step=4;result=nil
            default:throw Rejected.invalid
            }
            guard tick(now) else{throw Rejected.invalid}
            return result
        }catch{close();throw Rejected.invalid}
    }
    /// The returned secret is for a fresh, separate V7 application handshake;
    /// never install directly as existing traffic keys. Caller consumes/wipes it.
    func take(now:UInt32)throws->Data{
        guard tick(now),let value=secret else{close();throw Rejected.invalid}
        // Retained output value is intentionally handed to caller exactly once.
        close();return value
    }
}
