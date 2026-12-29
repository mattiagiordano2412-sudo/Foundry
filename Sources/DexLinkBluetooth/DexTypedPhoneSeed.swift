import Foundation
import Security
import CryptoKit

/// Held separate physical-entry workflow. Caller must present only in private
/// foreground setup, never clipboard/analytics/logs/cache/snapshot/persistence.
/// Do not integrate into visual QR route or offer fallback after failed pairing.
final class DexTypedPhoneSeed {
    enum Failure: Error { case rejected }
    private var bytes = Data()
    private var begun: UInt32?
    private var spent = false
    private var busy = false

    func begin(now: UInt32, ownerConfirmed: Bool) throws {
        dispatchPrecondition(condition: .onQueue(.main))
        guard ownerConfirmed, !spent, !busy, begun == nil else { throw Failure.rejected }
        spent = true
        bytes = Data(count: 16)
        let result = bytes.withUnsafeMutableBytes { raw -> OSStatus in
            guard let base = raw.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, raw.count, base)
        }
        guard result == errSecSuccess, bytes.contains(where: { $0 != 0 }) else {
            wipe(); throw Failure.rejected
        }
        begun = now
    }

    private func live(now: UInt32) -> Bool {
        guard let start = begun, bytes.count == 16, now &- start < 180_000 else {
            wipe(); return false
        }
        return true
    }

    /// Calls renderer one hex ASCII digit at a time; don't assemble a String,
    /// permit screenshot/share, or cache in view state. UIKit system rendering
    /// copies cannot be completely erased by Swift; private-display proof needed.
    func present(now: UInt32, renderDigit: (Int, UInt8) -> Bool) -> Bool {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !busy, live(now: now) else { return false }
        busy = true
        defer { busy = false }
        for i in 0..<32 {
            guard bytes.count == 16 else { return false }
            let byte = bytes[i / 2]
            let nibble = i % 2 == 0 ? byte >> 4 : byte & 15
            guard renderDigit(i, nibble < 10 ? 48 + nibble : 55 + nibble) else {
                wipe(); return false
            }
        }
        return bytes.count == 16 && begun != nil
    }

    /// Explicit owner confirmation after typing on watch, and qualified screen
    /// erase before unlocking transport. Returns original Dex3Session; no seed
    /// is sent on BLE, no QR conversion, no second attempt with same code.
    func finish(now: UInt32, ownerConfirmed: Bool, erase: () -> Bool) throws -> Dex3Session {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !busy, ownerConfirmed, live(now: now) else { wipe(); throw Failure.rejected }
        busy = true
        defer { busy = false; wipe() }
        guard erase(), bytes.count == 16 else { throw Failure.rejected }
        var secret = Self.derive(bytes)
        defer { secret.resetBytes(in: secret.startIndex..<secret.endIndex); secret.removeAll(keepingCapacity: false) }
        return try Dex3Session(secret: &secret, now: now)
    }

    /// Used only via fresh SecRandomCopyBytes above. Test vector verifies the
    /// same RFC5869 derivation; no production API for caller-provided seed.
    private static func derive(_ input: Data) -> Data {
        let key = HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: input),
            salt: Data("DexLink-v3 typed phone enrollment v1".utf8),
            info: Data("ephemeral session secret".utf8), outputByteCount: 32)
        return key.withUnsafeBytes { Data($0) }
    }

    /// Caller must also erase the private view on cancel/background, and stop
    /// the companion's actual transport on lifecycle changes.
    func cancel() { dispatchPrecondition(condition: .onQueue(.main)); wipe(); spent = true }
    private func wipe() {
        bytes.resetBytes(in: bytes.startIndex..<bytes.endIndex)
        bytes.removeAll(keepingCapacity: false); begun = nil
    }
}
