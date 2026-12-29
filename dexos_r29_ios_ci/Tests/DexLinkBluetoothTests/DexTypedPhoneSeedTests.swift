import XCTest
import Foundation
import CryptoKit
@testable import DexLinkBluetooth

final class DexTypedPhoneSeedTests: XCTestCase {
    func testFreshSeedInteroperates() async throws {
        try await MainActor.run {
            let typed = DexTypedPhoneSeed()
            try typed.begin(now: 1, ownerConfirmed: true)
            var digits = Data()
            defer { digits.resetBytes(in: digits.startIndex..<digits.endIndex) }
            XCTAssertTrue(typed.present(now: 2) { index, ascii in
                guard index == digits.count, (48...57).contains(ascii) || (65...70).contains(ascii) else { return false }
                digits.append(ascii); return true
            })
            XCTAssertEqual(digits.count, 32)
            var seed = Data(count: 16)
            defer { seed.resetBytes(in: seed.startIndex..<seed.endIndex) }
            for i in 0..<16 {
                let a = digits[i*2], b = digits[i*2+1]
                func nibble(_ c:UInt8)->UInt8 { c <= 57 ? c - 48 : c - 55 }
                seed[i] = nibble(a) << 4 | nibble(b)
            }
            let reference = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: seed), salt: Data("DexLink-v3 typed phone enrollment v1".utf8), info: Data("ephemeral session secret".utf8), outputByteCount: 32)
            var secret = reference.withUnsafeBytes { Data($0) }
            defer { secret.resetBytes(in: secret.startIndex..<secret.endIndex) }
            let expected = try Dex3Session(secret: &secret, now: 3)
            let actual = try typed.finish(now: 3, ownerConfirmed: true, erase: { true })
            XCTAssertEqual(try expected.seal(kind: .hello, now: 4), try actual.seal(kind: .hello, now: 4))
            XCTAssertThrowsError(try typed.begin(now: 5, ownerConfirmed: true))
            XCTAssertFalse(typed.present(now: 5) { _,_ in true })
            expected.close(); actual.close()
        }
    }
    func testExpiryEraseAndCancellation() async throws {
        try await MainActor.run {
            let denied = DexTypedPhoneSeed(); XCTAssertThrowsError(try denied.begin(now: 0, ownerConfirmed: false))
            let expired = DexTypedPhoneSeed(); try expired.begin(now: 0, ownerConfirmed: true)
            XCTAssertFalse(expired.present(now: 180_000) { _,_ in true })
            XCTAssertThrowsError(try expired.finish(now: 180_000, ownerConfirmed: true, erase: { true }))
            let failure = DexTypedPhoneSeed(); try failure.begin(now: 0, ownerConfirmed: true)
            XCTAssertThrowsError(try failure.finish(now: 1, ownerConfirmed: true, erase: { false }))
            XCTAssertThrowsError(try failure.begin(now: 2, ownerConfirmed: true))
            let cancelled = DexTypedPhoneSeed(); try cancelled.begin(now: 0, ownerConfirmed: true)
            XCTAssertFalse(cancelled.present(now: 1) { _,_ in cancelled.cancel(); return true })
            XCTAssertThrowsError(try cancelled.finish(now: 2, ownerConfirmed: true, erase: { true }))
        }
    }
}
