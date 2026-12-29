import Foundation
import CryptoKit

/// Separate application-level Dex channel, never authenticates OEM/OTA.
/// New visual secret only; no storage or reuse. Caller must abort on BLE send failure,
/// disconnect, app cancellation, or session timeout. Calls serialized by owner task.
final class Dex3Session {
    static let serviceUUID = "7D9E5F20-4C1B-4A38-91E8-68B5A10FDE01"
    static let rxUUID = "7D9E5F20-4C1B-4A38-91E8-68B5A10FDE02"
    static let txUUID = "7D9E5F20-4C1B-4A38-91E8-68B5A10FDE03"
    static let minFrame = 92
    static let maxFrame = 249
    enum FrameKind: UInt8 { case hello = 1, ack, confirm, finish, data, batch }
    enum ProtocolError: Error { case rejected }
    private var txKey: SymmetricKey?
    private var rxKey: SymmetricKey?
    private var txSeq: UInt64 = 0, rxSeq: UInt64 = 0
    private var stage: UInt8 = 0
    private var transportClaimed = false
    private let started: UInt32
    private var lastActivity: UInt32

    init(secret: inout Data, now: UInt32) throws {
        defer { secret.resetBytes(in: secret.startIndex..<secret.endIndex); secret.removeAll(keepingCapacity: false) }
        guard secret.count == 32, secret.contains(where: { $0 != 0 }) else { throw ProtocolError.rejected }
        let material = SymmetricKey(data: secret)
        let salt = Data("DexLink-v3 ephemeral visual PSK".utf8)
        txKey = HKDF<SHA256>.deriveKey(inputKeyMaterial: material, salt: salt,
            info: Data("DexLink-v3 phone-to-watch".utf8), outputByteCount: 32)
        rxKey = HKDF<SHA256>.deriveKey(inputKeyMaterial: material, salt: salt,
            info: Data("DexLink-v3 watch-to-phone".utf8), outputByteCount: 32)
        started = now; lastActivity = now
    }

    // The existing object can be handed to precisely one adapter. Never release the claim.
    func claimTransport(now: UInt32) throws {
        guard !transportClaimed, stage == 0, tick(now) else { throw ProtocolError.rejected }
        transportClaimed = true
    }

    var ready: Bool { txKey != nil && rxKey != nil && stage == 4 }
    func close() { txKey = nil; rxKey = nil; txSeq = 0; rxSeq = 0; stage = 0 }
    func tick(_ now: UInt32) -> Bool {
        guard txKey != nil && rxKey != nil else { return false }
        if now &- started >= 600_000 || now &- lastActivity >= 120_000 ||
            (stage < 4 && now &- started >= 30_000) {
            close(); return false
        }
        return true
    }
    private func allowed(_ kind: FrameKind, count: Int, send: Bool) -> Bool {
        if kind == .data { return stage == 4 && count > 0 && count <= 64 }
        if kind == .batch { return stage == 4 && [111,166,221].contains(count) }
        guard count == 0, stage < 4, kind.rawValue == stage + 1 else { return false }
        return send == ((stage & 1) == 0)
    }
    private static func sequence(_ n: UInt64) -> [UInt8] {
        (0..<8).map { UInt8(truncatingIfNeeded: n >> (56 - 8 * $0)) }
    }
    private static func nonce(_ n: UInt64) throws -> ChaChaPoly.Nonce {
        try ChaChaPoly.Nonce(data: Data([0, 0, 0, 0] + sequence(n)))
    }
    func seal(kind: FrameKind, payload: Data = Data(), now: UInt32) throws -> Data {
        guard tick(now), let key = txKey, txSeq < UInt64.max,
            allowed(kind, count: payload.count, send: true) else { close(); throw ProtocolError.rejected }
        let header = Data([3, kind.rawValue, UInt8(payload.count >> 8), UInt8(payload.count & 255)] + Self.sequence(txSeq))
        do {
            let box = try ChaChaPoly.seal(payload, using: key, nonce: Self.nonce(txSeq), authenticating: header)
            txSeq += 1
            if kind != .data && kind != .batch { stage += 1 }
            lastActivity = now
            return header + box.ciphertext + box.tag
        } catch { close(); throw ProtocolError.rejected }
    }
    func open(_ frame: Data, now: UInt32) throws -> (FrameKind, Data) {
        let bytes = Array(frame)
        guard tick(now), let key = rxKey, bytes.count >= 28,
            bytes.count <= Self.maxFrame, bytes[0] == 3,
            let kind = FrameKind(rawValue: bytes[1]) else { close(); throw ProtocolError.rejected }
        let count = Int(bytes[2]) * 256 + Int(bytes[3])
        let seq = bytes[4..<12].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        guard count <= 221, bytes.count == 28 + count, seq == rxSeq, seq < UInt64.max,
            allowed(kind, count: count, send: false) else { close(); throw ProtocolError.rejected }
        do {
            let box = try ChaChaPoly.SealedBox(nonce: Self.nonce(seq),
                ciphertext: Data(bytes[12..<12+count]), tag: Data(bytes.suffix(16)))
            let plain = try ChaChaPoly.open(box, using: key, authenticating: Data(bytes.prefix(12)))
            rxSeq += 1
            if kind != .data && kind != .batch { stage += 1 }
            lastActivity = now
            return (kind, plain)
        } catch { close(); throw ProtocolError.rejected }
    }
}
