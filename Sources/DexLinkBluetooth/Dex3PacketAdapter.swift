import Foundation
import CDexVoice
#if canImport(DexLinkCore)
import DexLinkCore
#else
private enum DexPacket {
    static func unpack(_ data: Data) throws {
        guard data.withUnsafeBytes({ dx_valid($0.bindMemory(to: UInt8.self).baseAddress, $0.count) }) else { throw Dex3Session.ProtocolError.rejected }
    }
}
#endif

/// Internal bridge contract; no auto scanning, no stock service, no fallback.
/// Use only after owner chooses the separate Dex3 service and supplies a fresh
/// private visual secret. The BLE layer must enforce >=92 negotiated value bytes
/// (both CoreBluetooth write capability bounds), .write RX, .notify TX, exactly
/// one service/characteristic each; subscribe first, then send HELLO withResponse.
/// On any send failure/timeout/disconnect, close and require a new local consent.
final class Dex3PacketAdapter {
    private let session: Dex3Session
    init(secret: inout Data, now: UInt32) throws {
        session = try Dex3Session(secret: &secret, now: now)
        try session.claimTransport(now: now)
    }
    init(session: Dex3Session, now: UInt32) throws {
        try session.claimTransport(now: now)
        self.session = session
    }
    var ready: Bool { session.ready }
    func close() { session.close() }
    func tick(_ now: UInt32) -> Bool { session.tick(now) }
    func hello(now: UInt32) throws -> Data { try session.seal(kind: .hello, now: now) }
    func confirmAfterAck(_ frame: Data, now: UInt32) throws -> Data {
        guard try session.open(frame, now: now).0 == .ack else { session.close(); throw Dex3Session.ProtocolError.rejected }
        return try session.seal(kind: .confirm, now: now)
    }
    func acceptFinish(_ frame: Data, now: UInt32) throws {
        guard try session.open(frame, now: now).0 == .finish, session.ready else { session.close(); throw Dex3Session.ProtocolError.rejected }
    }
    func send(_ dexPacket: Data, now: UInt32) throws -> Data {
        guard session.ready, (try? DexPacket.unpack(dexPacket)) != nil else { session.close(); throw Dex3Session.ProtocolError.rejected }
        return try session.seal(kind: .data, payload: dexPacket, now: now)
    }
    func sendBatch(_ plain: Data, now: UInt32) throws -> Data {
        guard session.ready, plain.withUnsafeBytes({
            dx_batch_valid($0.bindMemory(to: UInt8.self).baseAddress, $0.count, 6)
        }) else { close(); throw Dex3Session.ProtocolError.rejected }
        return try session.seal(kind: .batch, payload: plain, now: now)
    }
    func receive(_ frame: Data, now: UInt32) throws -> (Bool, Data) {
        let (kind, plain) = try session.open(frame, now: now)
        if session.ready {
            if kind == .data, (try? DexPacket.unpack(plain)) != nil { return (false, plain) }
            if kind == .batch, plain.withUnsafeBytes({
                dx_batch_valid($0.bindMemory(to: UInt8.self).baseAddress, $0.count, 2)
            }) { return (true, plain) }
        }
        close()
        throw Dex3Session.ProtocolError.rejected
    }
}
