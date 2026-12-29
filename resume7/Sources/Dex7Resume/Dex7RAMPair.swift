import Foundation
import CryptoKit

/// Powered/process-resident pairing only. No Keychain/NVM/serialization.
/// Owner must qualify RAM privacy, fresh provisioning, local tap and revoke
/// barrier. The app cannot promise wipe once iOS suspends; next event rechecks.
struct Dex7RAMPolicy {
    let ramQualified:Bool,ownerQualified:Bool,localTapQualified:Bool,enrollmentQualified:Bool
    let monotonicQualified:Bool,revokeBarrierQualified:Bool,phoneRNGQualified:Bool,phoneWakeQualified:Bool
    let ownerLive:(Dex7Binding)->Bool
    let consumeLocalTap:(Dex7Binding)->Bool
    let authorizePhoneWake:(Dex7Binding)->Bool
    let trafficIdle:()->Bool
    let phoneRandom:()->Data?
}
final class Dex7RAMPair {
    private let binding:Dex7Binding,policy:Dex7RAMPolicy,role:Dex7Resume.Role
    private var root:SymmetricKey?
    private var attempt:Dex7Resume?
    private(set)var counter:UInt64=0
    private var lastAttempt:UInt32=0,rateStart:UInt32=0
    private var rateCount=0
    var active:Bool{root != nil}
    init(root:inout Data,binding:Dex7Binding,policy:Dex7RAMPolicy,role:Dex7Resume.Role,confirmed:Bool)throws{
        defer{root.resetBytes(in:root.startIndex..<root.endIndex);root.removeAll()}
        guard confirmed,binding.valid,root.count==32,root.contains(where:{$0 != 0}),
            policy.ramQualified,policy.ownerQualified,policy.enrollmentQualified,
            policy.monotonicQualified,policy.revokeBarrierQualified,
            ((role == .watch && policy.localTapQualified) || (role == .phone && policy.phoneRNGQualified && policy.phoneWakeQualified)),
            policy.ownerLive(binding),policy.trafficIdle() else{throw Dex7Resume.Rejected.invalid}
        self.binding=binding;self.policy=policy;self.role=role
        self.root=SymmetricKey(data:root)
    }
    private func live()->Bool{
        guard root != nil,policy.ownerLive(binding) else{revoke();return false}
        return true
    }
    private func nonce()->Data?{
        guard let key=root else{return nil}
        if role == .phone {return policy.phoneRandom()}
        guard counter != 0 else{return nil}
        let n=Data((0..<8).map{UInt8(truncatingIfNeeded:counter>>(56-8*$0))})
        return Data(HMAC<SHA256>.authenticationCode(for:Data("DexLink-v7 RAM watch challenge counter v1".utf8)+binding.wire+n,using:key))
    }
    func open(now:UInt32)throws{
        guard live(),policy.trafficIdle() else{throw Dex7Resume.Rejected.invalid}
        if let old=attempt,!old.closed,old.tick(now){throw Dex7Resume.Rejected.invalid}
        if counter != 0 && now &- lastAttempt < 1000 {throw Dex7Resume.Rejected.invalid}
        if counter == 0 || now &- rateStart >= 60_000 {rateStart=now;rateCount=0}
        guard rateCount<6,live() else{throw Dex7Resume.Rejected.invalid}
        let admitted = role == .watch ? policy.consumeLocalTap(binding) : policy.authorizePhoneWake(binding)
        guard admitted,live() else{throw Dex7Resume.Rejected.invalid}
        guard counter<UInt64.max,let key=root else{revoke();throw Dex7Resume.Rejected.invalid}
        counter+=1;lastAttempt=now;rateCount+=1 // never reset while this root survives
        attempt?.close();attempt=nil
        var temporary=key.withUnsafeBytes{Data($0)}
        defer{temporary.resetBytes(in:temporary.startIndex..<temporary.endIndex);temporary.removeAll()}
        let q=Dex7Policy(storageQualified:true,entropyQualified:true,ownerQualified:true,localTapQualified:true,
            alive:{[weak self] b in guard let s=self else{return false};return s.active && b==s.binding && s.policy.ownerLive(b)},
            random:{[weak self] in self?.nonce()})
        do{attempt=try Dex7Resume(root:&temporary,binding:binding,policy:q,role:role,now:now)}
        catch{_ = live();throw error}
        guard live() else{throw Dex7Resume.Rejected.invalid}
    }
    func start(now:UInt32)throws->Data{
        guard live(),let s=attempt else{throw Dex7Resume.Rejected.invalid}
        do{let value=try s.start(now:now);guard live() else{throw Dex7Resume.Rejected.invalid};return value}
        catch{_ = live();throw error}
    }
    func receive(_ wire:Data,now:UInt32)throws->Data?{
        guard live(),let s=attempt else{throw Dex7Resume.Rejected.invalid}
        do{let result=try s.receive(wire,now:now);guard live() else{throw Dex7Resume.Rejected.invalid};return result}
        catch{_ = live();throw error}
    }
    func take(now:UInt32)throws->Data{
        guard live(),let s=attempt else{throw Dex7Resume.Rejected.invalid}
        do{
            var key=try s.take(now:now)
            guard live() else{key.resetBytes(in:key.startIndex..<key.endIndex);throw Dex7Resume.Rejected.invalid}
            return key
        }catch{_ = live();throw error}
    }
    func endAttempt(){attempt?.close();attempt=nil}
    func revoke(){endAttempt();root=nil;counter=0;lastAttempt=0;rateStart=0;rateCount=0}
}
