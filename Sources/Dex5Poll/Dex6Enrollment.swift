import Foundation
import CryptoKit

enum Dex6Enrollment {
    /// Fresh 16-byte locally generated entropy represented by 32 uppercase hex chars.
    /// No persistence, clipboard or background enrollment. Caller/qualified provider
    /// owns display privacy and fresh seed generation.
    static func derive(seed:inout Data)throws->Data{
        defer{seed.resetBytes(in:seed.startIndex..<seed.endIndex);seed.removeAll()}
        guard seed.count==16,seed.contains(where:{$0 != 0}) else{throw Dex5PollSession.Rejected.invalid}
        let domain=SymmetricKey(data:Data("DexLink-v6 wake typed phone enrollment v1".utf8))
        let prk=HMAC<SHA256>.authenticationCode(for:seed,using:domain)
        let info=Data("ephemeral session secret".utf8)+Data([1])
        return Data(HMAC<SHA256>.authenticationCode(for:info,using:SymmetricKey(data:Data(prk))))
    }
}
