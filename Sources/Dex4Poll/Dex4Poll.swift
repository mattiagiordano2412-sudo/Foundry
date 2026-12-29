import Foundation
import CryptoKit

/// Held protocol reference. Must be used by a single serialized owner.
/// No Bluetooth operations, credentials, or persistent secrets.
final class Dex4PollSession {
    static let serviceUUID = "7D9E5F20-4C1B-4A38-91E8-68B5A10FDF01"
    static let rxUUID = "7D9E5F20-4C1B-4A38-91E8-68B5A10FDF02"
    static let txUUID = "7D9E5F20-4C1B-4A38-91E8-68B5A10FDF03"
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
    private var grantReady = false
    private var pendingWire: Data?
    private var grantSince: UInt32?
    private static let digestKey = SymmetricKey(data: Data("DexLink-v4 poll snapshot digest".utf8))
    init(freshSecret: inout Data, now: UInt32) throws {
        defer { freshSecret.resetBytes(in: freshSecret.startIndex..<freshSecret.endIndex); freshSecret.removeAll() }
        guard freshSecret.count == 32, freshSecret.contains(where: { $0 != 0 }) else { throw Rejected.invalid }
        let material = SymmetricKey(data: freshSecret)
        let salt = Data("DexLink-v4 poll ephemeral visual PSK".utf8)
        txKey = HKDF<SHA256>.deriveKey(inputKeyMaterial: material, salt: salt, info: Data("DexLink-v4 poll phone-to-watch".utf8), outputByteCount: 32)
        rxKey = HKDF<SHA256>.deriveKey(inputKeyMaterial: material, salt: salt, info: Data("DexLink-v4 poll watch-to-phone".utf8), outputByteCount: 32)
        started = now; lastActivity = now
    }
    var ready: Bool { txKey != nil && rxKey != nil && stage == 4 }
    var active: Bool { txKey != nil && rxKey != nil }
    func close() { txKey = nil; rxKey = nil; lastWire = nil; lastReply = nil; tx = 0; rx = 0; stage = 0; grantReady = false; pendingWire = nil; grantSince = nil }
    func tick(_ now: UInt32) -> Bool {
        guard active else { return false }
        if now &- started >= 600_000 || now &- lastActivity >= 120_000 ||
            (stage < 4 && now &- started >= 30_000) ||
            (grantSince.map { now &- $0 >= 10_000 } ?? false) { close(); return false }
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
        let head = Data([4,kind.rawValue,UInt8(plain.count >> 8),UInt8(plain.count & 255)] + Self.sequence(tx))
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
    /// Exactly one outgoing envelope after an authenticated turn grant.
    /// No grant, already pending, or explicit wrong kind is nonconsuming.
    /// An invalid envelope after grant revokes the session as the C phone does.
    func send(_ kind: Kind, payload: Data, now: UInt32) throws -> Data {
        guard grantReady, pendingWire == nil, kind == .data || kind == .batch,
            !payload.isEmpty, payload.count <= 221 else { throw Rejected.invalid }
        let wire = try seal(kind,payload,now:now)
        pendingWire = wire
        return wire
    }
    func retryData(now: UInt32) throws -> Data {
        guard let wire = pendingWire, tick(now) else { throw Rejected.invalid }
        return wire
    }
    func receive(_ wire: Data, now: UInt32) throws -> Receipt {
        guard tick(now), let key = rxKey, (28...249).contains(wire.count) else { close(); throw Rejected.invalid }
        let b = Array(wire)
        let count = Int(b[2]) * 256 + Int(b[3])
        let seq = b[4..<12].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
        guard b[0] == 4, count <= 221, b.count == count + 28 else { close(); throw Rejected.invalid }
        // Exactly the most recently accepted wire is replay-eligible; never reseal.
        if seq < rx {
            if wire == lastWire, let reply = lastReply { return .duplicate(reply: reply) }
            return .stale
        }
        guard seq == rx, seq < UInt64.max, let kind = Kind(rawValue: b[1]),
            (kind == .ack && stage == 1 && count == 0) ||
            (kind == .finish && stage == 3 && count == 0) ||
            (kind == .data && stage == 4 && (1...64).contains(count)) ||
            (kind == .batch && stage == 4 && [111,166,221].contains(count)) ||
            (kind == .turnGrant && stage == 4 && count == 0) ||
            (kind == .rxAck && stage == 4 && count == 40)
        else { close(); throw Rejected.invalid }
        do {
            let box = try ChaChaPoly.SealedBox(nonce: Self.nonce(seq), ciphertext: Data(b[12..<12+count]), tag: Data(b.suffix(16)))
            let plain = try ChaChaPoly.open(box, using: key, authenticating: Data(b.prefix(12)))
            guard kind != .batch || Self.validBatch(plain) else { throw Rejected.invalid }
            if kind == .turnGrant && (grantReady || pendingWire != nil) { throw Rejected.invalid }
            if (kind == .data || kind == .batch) && (grantReady || pendingWire != nil) { throw Rejected.invalid }
            if kind == .rxAck {
                guard let pending = pendingWire, plain.count == 40,
                    plain.prefix(8) == pending.dropFirst(4).prefix(8),
                    HMAC<SHA256>.isValidAuthenticationCode(plain.suffix(32), authenticating: pending, using: Self.digestKey)
                    else { throw Rejected.invalid }
            }
            rx += 1
            if kind.rawValue < Kind.data.rawValue { stage += 1 }
            lastActivity = now
            let digest = HMAC<SHA256>.authenticationCode(for: wire, using: Self.digestKey)
            let proof = Data(b[4..<12]) + Data(digest)
            let reply = try seal(kind == .ack ? .confirm : .pollAck, proof, now: now)
            if kind == .turnGrant { grantReady = true; grantSince = now }
            if kind == .rxAck { grantReady = false; pendingWire = nil; grantSince = nil }
            lastWire = wire; lastReply = reply
            return .accepted(kind, plain, reply: reply)
        } catch { close(); throw Rejected.invalid }
    }
}

/// A mock callback owner: external adapter not provided. Never writes to BLE.
/// Exact request identifier prevents stale CoreBluetooth read callbacks from crossing polls.
/// A lost ACK is recovered by another explicit poll, not by resealing or implicit retries.
final class Dex4ReadPoll {
    static let transportQualified = false
    enum Outcome: Equatable { case empty, ignoredCallback, received(Dex4PollSession.Receipt) }
    private let session: Dex4PollSession
    private var pending: (UUID, UInt32)?
    private var started = false
    init(session: Dex4PollSession) { self.session = session }
    func start(now: UInt32) throws -> Data {
        guard !started else { cancel(); throw Dex4PollSession.Rejected.invalid }
        started = true
        return try session.start(now: now)
    }
    func requestRead(now: UInt32) throws -> UUID {
        guard started, tick(now), pending == nil else { throw Dex4PollSession.Rejected.invalid }
        let id = UUID(); pending = (id, now); return id
    }
    func tick(_ now: UInt32) -> Bool {
        if let (_,begin) = pending, now &- begin >= 10_000 { cancel(); return false }
        if !session.tick(now) { cancel(); return false }
        return true
    }
    func didRead(id: UUID, characteristic: String, snapshot: Data?, failed: Bool, now: UInt32) throws -> Outcome {
        guard tick(now) else { throw Dex4PollSession.Rejected.invalid }
        guard let (wanted,_) = pending, wanted == id else { return .ignoredCallback }
        pending = nil
        guard !failed, characteristic.uppercased() == Dex4PollSession.txUUID,
            let value = snapshot else { cancel(); throw Dex4PollSession.Rejected.invalid }
        if value.isEmpty { return .empty }
        return .received(try session.receive(value, now: now))
    }
    func outgoing(_ kind: Dex4PollSession.Kind, payload: Data, now: UInt32) throws -> Data {
        guard started, tick(now), pending == nil else { throw Dex4PollSession.Rejected.invalid }
        return try session.send(kind, payload: payload, now: now)
    }
    func retryOutgoing(now: UInt32) throws -> Data {
        guard started, tick(now), pending == nil else { throw Dex4PollSession.Rejected.invalid }
        return try session.retryData(now: now)
    }
    func cancel() { pending = nil; session.close() }
}
