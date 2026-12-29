import Foundation
import CryptoKit
import Security

/// One ephemeral 16-byte phone-generated seed for the exact V5 typed
/// enrollment derivation. No storage, no logging, no automatic reuse.
/// The user locally enters the 32 hex digits once on the qualified watch.
public final class Dex5TypedSeed {
    private var seed:Data
    public enum Failure:Error {case random,consumed,invalid}
    public init() throws {
        var b=[UInt8](repeating:0,count:16)
        let result=b.withUnsafeMutableBytes { raw in
            SecRandomCopyBytes(kSecRandomDefault,raw.count,raw.baseAddress!)
        }
        guard result==errSecSuccess,b.contains(where:{$0 != 0}) else {throw Failure.random}
        seed=Data(b)
        for i in b.indices {b[i]=0}
    }
    init(testSeed:Data) throws {
        guard testSeed.count==16,testSeed.contains(where:{$0 != 0}) else{throw Failure.invalid}
        seed=testSeed
    }
    public var displayCode:String? {
        guard seed.count==16 else{return nil}
        return seed.map{String(format:"%02X",$0)}.joined()
    }
    public func consume() throws -> Data {
        guard seed.count==16 else{throw Failure.consumed}
        defer {clear()}
        var prk=Data(HMAC<SHA256>.authenticationCode(for:seed,using:SymmetricKey(data:Data("DexLink-v5 typed phone enrollment v1".utf8))))
        defer {prk.resetBytes(in:prk.startIndex..<prk.endIndex);prk.removeAll()}
        return Data(HMAC<SHA256>.authenticationCode(for:Data("ephemeral session secret".utf8)+Data([1]),using:SymmetricKey(data:prk)))
    }
    public func clear(){seed.resetBytes(in:seed.startIndex..<seed.endIndex);seed.removeAll(keepingCapacity:false)}
    deinit{clear()}
}
