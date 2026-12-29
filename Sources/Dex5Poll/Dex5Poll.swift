import Foundation
import CryptoKit

/// Held v5 bidirectional reference: normal watch mailbox plus explicit phone window. Must be used by a single serialized owner.
/// No Bluetooth operations, credentials, or persistent secrets.
final class Dex5PollSession {
    static let serviceUUID = "7D9E5F20-4C1B-4A38-91E8-68B5A10FD601"
    static let rxUUID = "7D9E5F20-4C1B-4A38-91E8-68B5A10FD602"
    static let wakeUUID = "7D9E5F20-4C1B-4A38-91E8-68B5A10FD604"
    static let txUUID = "7D9E5F20-4C1B-4A38-91E8-68B5A10FD603"
    enum Kind: UInt8 { case hello = 1, ack, confirm, finish, data, batch, pollAck, rxAck, turnGrant }
    enum Rejected: Error { case invalid }
    enum Receipt: Equatable {
        case accepted(Kind, Data, reply: Data)
        case duplicate(reply: Data)
        case stale
    }
    private var txKey: SymmetricKey?, rxKey: SymmetricKey?
    private var tx: UInt64 = 0, rx: UInt64 = 0
    private var stage: UInt8 = 0
    private let started: UInt32
    private var lastActivity: UInt32
    private var lastWire: Data?, lastReply: Data?
    private struct Window {
        let grantSeq: UInt64
        let first: UInt64
        let count: Int
        let limit: Int
        let since: UInt32
        var transcript: Data
        var records: [Data] = []
        var bytes = 0
        var next = 0
    }
    private var window: Window?
    private static let seedKey = SymmetricKey(data: Data("DexLink-v5 window transcript seed".utf8))
    private static let stepKey = SymmetricKey(data: Data("DexLink-v5 window transcript step".utf8))
    private static let digestKey = SymmetricKey(data: Data("DexLink-v5 window snapshot digest".utf8))
    init(freshSecret: inout Data, now: UInt32) throws {
        defer { freshSecret.resetBytes(in: freshSecret.startIndex..<freshSecret.endIndex); freshSecret.removeAll() }
        guard freshSecret.count == 32, freshSecret.contains(where: { $0 != 0 }) else { throw Rejected.invalid }
        let material = SymmetricKey(data: freshSecret)
        let salt = Data("DexLink-v5 window ephemeral visual PSK".utf8)
        txKey = HKDF<SHA256>.deriveKey(inputKeyMaterial: material, salt: salt, info: Data("DexLink-v5 window phone-to-watch".utf8), outputByteCount: 32)
        rxKey = HKDF<SHA256>.deriveKey(inputKeyMaterial: material, salt: salt, info: Data("DexLink-v5 window watch-to-phone".utf8), outputByteCount: 32)
        started = now; lastActivity = now
    }
    var ready: Bool { txKey != nil && rxKey != nil && stage == 4 }
    var active: Bool { txKey != nil && rxKey != nil }
    var grant: (id:UInt64,count:Int,budget:Int)? { window.map { ($0.grantSeq,$0.count,$0.limit) } }

    func close() { txKey = nil; rxKey = nil; lastWire = nil; lastReply = nil; tx = 0; rx = 0; stage = 0; window = nil }
    func tick(_ now: UInt32) -> Bool {
        guard active else { return false }
        if now &- started >= 600_000 || now &- lastActivity >= 120_000 ||
            (stage < 4 && now &- started >= 30_000) ||
            (window.map { now &- $0.since >= 10_000 } ?? false) { close(); return false }
        return true
    }
    private static func sequence(_ n: UInt64) -> [UInt8] {
        (0..<8).map { UInt8(truncatingIfNeeded: n >> (56 - 8 * $0)) }
    }
    private static func nonce(_ n: UInt64) throws -> ChaChaPoly.Nonce {
        try ChaChaPoly.Nonce(data: Data([0,0,0,0] + sequence(n)))
    }
    private func seal(_ kind: Kind, _ plain: Data, now: UInt32) throws -> Data {
        guard tick(now), let key = txKey, tx < UInt64.max,
            (kind == .hello && stage == 0 && plain.isEmpty) ||
            (kind == .confirm && stage == 2 && plain.count == 40) ||
            (kind == .pollAck && stage == 4 && plain.count == 40) ||
            (kind == .data && stage == 4 && (1...64).contains(plain.count)) ||
            (kind == .batch && stage == 4 && Self.validBatch(plain, expectedKind: 6)) else { close(); throw Rejected.invalid }
        let head = Data([5,kind.rawValue,UInt8(plain.count >> 8),UInt8(plain.count & 255)] + Self.sequence(tx))
        do {
            let box = try ChaChaPoly.seal(plain, using: key, nonce: Self.nonce(tx), authenticating: head)
            tx += 1
            if kind.rawValue < Kind.data.rawValue { stage += 1 }
            lastActivity = now
            return head + box.ciphertext + box.tag
        } catch { close(); throw Rejected.invalid }
    }
    func start(now: UInt32) throws -> Data { try seal(.hello, Data(), now: now) }
    private static func crc(_ bytes: ArraySlice<UInt8>) -> UInt8 {
        var c: UInt8 = 0
        for b in bytes { c ^= b; for _ in 0..<8 { c = (c << 1) ^ ((c & 0x80) != 0 ? 7 : 0) } }
        return c
    }
    /// Matches dex3_batch_parse(..., DL_AUDIO or DL_PLAYBACK), including wrap.
    static func validBatch(_ plain: Data, expectedKind: UInt8 = 2) -> Bool {
        guard expectedKind == 2 || expectedKind == 6 else { return false }
        let p = Array(plain)
        guard let rawCount = p.first else { return false }
        let count = Int(rawCount)
        guard (2...4).contains(count), p.count == 1 + count * 55 else { return false }
        var previous: UInt16 = 0, session: UInt16 = 0
        for i in 0..<count {
            let off = 1 + i * 55
            guard p[off] == 54 else { return false }
            let a = Array(p[(off+1)..<(off+55)])
            let s = UInt16(a[4]) | UInt16(a[5]) << 8
            let q = UInt16(a[6]) | UInt16(a[7]) << 8
            guard a[0] == 68, a[1] == 88, a[2] == 2, a[3] == expectedKind, s != 0, a[8] == 44,
                a[11] <= 88, a[12] == 0, crc(a.prefix(53)) == a[53],
                i == 0 || (s == session && q == previous &+ 1) else { return false }
            session = s; previous = q
        }
        return true
    }
    private static func uint64(_ bytes: ArraySlice<UInt8>) -> UInt64 {
        bytes.reduce(0) { ($0 << 8) | UInt64($1) }
    }
    private static func sizeBytes(_ n: Int) -> Data { Data([UInt8(n >> 8),UInt8(n & 255)]) }
    private static func step(_ transcript: Data, wire: Data) -> Data {
        Data(HMAC<SHA256>.authenticationCode(for: transcript + sizeBytes(wire.count) + wire, using: stepKey))
    }
    /// Offer a bounded plaintext record. Never expose a partial window.
    /// No grant, exhausted count or budget, or wrong kind is nonconsuming.
    /// Invalid crypto/packet shape after a valid offer revokes the session.
    func offer(_ kind: Kind, payload: Data, now: UInt32) throws {
        guard tick(now), var w = window, w.records.count < w.count,
            kind == .data || kind == .batch, !payload.isEmpty, payload.count <= 221,
            payload.count + 28 <= w.limit - w.bytes else { throw Rejected.invalid }
        guard tx == w.first + UInt64(w.records.count) else { close(); throw Rejected.invalid }
        let wire = try seal(kind,payload,now:now)
        w.transcript = Self.step(w.transcript,wire:wire)
        w.records.append(wire); w.bytes += wire.count
        window = w
    }
    /// Explicit sequential byte output, not BLE writes or an application ACK.
    /// Re-request the current previous record exactly; never reseal.
    func wire(index: Int, now: UInt32) throws -> Data {
        guard tick(now), var w = window, w.records.count == w.count,
            index >= 0, index < w.count, (index == w.next || index == w.next - 1)
            else { throw Rejected.invalid }
        let data = w.records[index]
        if index == w.next { w.next += 1; window = w }
        return data
    }
    /// Caller may restart delivery from record zero after loss/BUSY.
    /// All ciphertext is preserved verbatim; no sequence or activity advance.
    func restartWrites(now: UInt32) throws {
        guard tick(now), var w = window, w.records.count == w.count else { throw Rejected.invalid }
        w.next = 0; window = w
    }
    private static func receipt(_ w: Window) -> Data {
        Data(sequence(w.grantSeq) + sequence(w.first) + [UInt8(w.count)]) + sizeBytes(w.bytes) + w.transcript
    }
    func receive(_ wire: Data, now: UInt32) throws -> Receipt {
        guard tick(now), let key = rxKey, (28...249).contains(wire.count) else { close(); throw Rejected.invalid }
        let b = Array(wire)
        let count = Int(b[2]) * 256 + Int(b[3])
        let seq = b[4..<12].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        guard b[0] == 5, count <= 221, b.count == count + 28 else { close(); throw Rejected.invalid }
        // Exactly the most recently accepted wire is replay-eligible; never reseal.
        if seq < rx {
            if wire == lastWire, let reply = lastReply { return .duplicate(reply: reply) }
            return .stale
        }
        guard seq == rx, seq < UInt64.max, let kind = Kind(rawValue: b[1]),
            (kind == .ack && stage == 1 && count == 0) ||
            (kind == .finish && stage == 3 && count == 0) ||
            (kind == .turnGrant && stage == 4 && count == 11) ||
            (kind == .rxAck && stage == 4 && count == 51) ||
            (kind == .data && stage == 4 && (1...64).contains(count)) ||
            (kind == .batch && stage == 4 && [111,166,221].contains(count))
        else { close(); throw Rejected.invalid }
        do {
            let box = try ChaChaPoly.SealedBox(nonce: Self.nonce(seq), ciphertext: Data(b[12..<12+count]), tag: Data(b.suffix(16)))
            let plain = try ChaChaPoly.open(box, using: key, authenticating: Data(b.prefix(12)))
            if kind == .data || kind == .batch {
                guard window == nil, kind != .batch || Self.validBatch(plain,expectedKind:2) else { throw Rejected.invalid }
            }
            if kind == .turnGrant {
                let p = Array(plain)
                let first = Self.uint64(p[0..<8]), n = Int(p[8]), budget = Int(p[9])*256+Int(p[10])
                guard window == nil, (1...8).contains(n), budget >= n*29, budget <= n*249,
                    tx <= UInt64.max - UInt64(n+2), first == tx+1 else { throw Rejected.invalid }
                let digest = Data(HMAC<SHA256>.authenticationCode(for: wire, using: Self.seedKey))
                window = Window(grantSeq:seq,first:first,count:n,limit:budget,since:now,transcript:digest)
            } else if kind == .rxAck {
                guard let w = window, w.records.count == w.count, w.next == w.count,
                   plain.count == 51 else { throw Rejected.invalid }
                let expected = Array(Self.receipt(w))
                let actual = Array(plain)
                var diff: UInt8 = 0
                for i in 0..<51 { diff |= actual[i] ^ expected[i] }
                guard diff == 0 else { throw Rejected.invalid }
            }
            rx += 1
            if kind.rawValue < Kind.data.rawValue { stage += 1 }
            lastActivity = now
            let digest = HMAC<SHA256>.authenticationCode(for: wire, using: Self.digestKey)
            let proof = Data(b[4..<12]) + Data(digest)
            let reply = try seal(kind == .ack ? .confirm : .pollAck, proof, now: now)
            if kind == .rxAck { window = nil }
            lastWire = wire; lastReply = reply
            // Like dex5_transport_phone_poll, grant/receipt plaintext is internal control only.
            return .accepted(kind, (kind == .turnGrant || kind == .rxAck) ? Data() : plain, reply: reply)
        } catch { close(); throw Rejected.invalid }
    }
}

