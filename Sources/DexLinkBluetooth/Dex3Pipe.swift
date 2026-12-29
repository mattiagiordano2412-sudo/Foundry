import Foundation

final class Dex3Pipe {
    private let adapter: Dex3PacketAdapter
    private var pending: UInt32?
    private var early: Data?
    private var step = 0
    private var closed = false
    private(set) var limit = 92
    func configure(_ measured: Int) throws {
        guard !closed, step == 0, measured >= 92 else { close(); throw Dex3Session.ProtocolError.rejected }
        limit = min(249, measured)
    }
    var ready: Bool { !closed && step == 3 && adapter.ready }
    var free: Bool { ready && pending == nil }
    init(_ secret: inout Data, now: UInt32) throws {
        adapter = try Dex3PacketAdapter(secret: &secret, now: now)
    }
    init(session: Dex3Session, now: UInt32) throws {
        adapter = try Dex3PacketAdapter(session: session, now: now)
    }
    func close() { closed = true; pending = nil; early = nil; adapter.close() }
    func tick(_ now: UInt32) -> Bool {
        guard !closed, adapter.tick(now), pending.map({ now &- $0 < 5000 }) ?? true else {
            close(); return false
        }
        return true
    }
    enum Output: Equatable { case write(Data), packet(Data), batch(Data), none }
    enum Input { case subscribed, written, notified(Data), send(Data), sendBatch(Data) }
    func handle(_ input: Input, now: UInt32) throws -> Output {
        do {
            guard tick(now) else { throw Dex3Session.ProtocolError.rejected }
            switch input {
            case .subscribed where step == 0:
                step = 1; pending = now
                return .write(try adapter.hello(now: now))
            case .written where pending != nil:
                pending = nil
                if let frame = early {
                    early = nil
                    return try handle(.notified(frame), now: now)
                }
                return .none
            case .notified(let frame) where frame.count <= limit && step != 0:
                if ready {
                    let (batch, bytes) = try adapter.receive(frame, now: now)
                    return batch ? .batch(bytes) : .packet(bytes)
                }
                if pending != nil {
                    guard early == nil else { throw Dex3Session.ProtocolError.rejected }
                    early = frame
                    return .none
                }
                if step == 1 {
                    step = 2; pending = now
                    return .write(try adapter.confirmAfterAck(frame, now: now))
                }
                try adapter.acceptFinish(frame, now: now)
                step = 3
                return .none
            case .sendBatch(let b) where free && b.count <= limit - 28:
                pending = now
                return .write(try adapter.sendBatch(b, now: now))
            case .send(let packet) where free:
                pending = now
                return .write(try adapter.send(packet, now: now))
            default: throw Dex3Session.ProtocolError.rejected
            }
        } catch { close(); throw error }
    }
}
