import Foundation

/// Firmware numeric values are fixed by dexcore.h. A session will not accept
/// data until its underlying custom transport has completed mutual authentication.
public enum DexPhase: UInt8, Equatable { case offline = 0, idle, listen, think, speak, error }
public struct DexTicket: Equatable { public let epoch: UInt64; public let session: UInt16 }
public enum DexEffect: Equatable {
    case send(Data), answer(DexTicket, Data), cancelAnswer, resetTransport, phase(DexPhase)
}
public struct DexReception: Equatable {
    public let accepted: Bool
    public let effects: [DexEffect]
}

/// Pure deterministic session. `now` must be monotonic seconds (systemUptime).
/// Call on one serial executor. Only the authenticated transport may call link(true).
public final class DexSession {
    public static let maxCaptureFrames = 6000, minCaptureFrames = 20, maxPlaybackFrames = 12000
    public static let frameInterval = 0.005
    public private(set) var phase: DexPhase = .offline
    public private(set) var authenticated = false
    public private(set) var session: UInt16 = 0
    private var epoch: UInt64 = 0, lastSession: UInt16 = 0, tx: UInt16 = 0, rx: UInt16 = 0
    private var capture = Data(), playback = Data()
    private var playbackOffset = 0, nextAudioAt: TimeInterval = 0, deadline: TimeInterval = 0
    private let maxPlaybackLag: TimeInterval
    public init(maxPlaybackLag: TimeInterval = 0.4) { self.maxPlaybackLag = max(0.1, maxPlaybackLag) }
    public var ticket: DexTicket? { session == 0 ? nil : DexTicket(epoch: epoch, session: session) }
    private func mode(_ value: DexPhase) -> [DexEffect] {
        guard phase != value else { return [] }; phase = value; return [.phase(value)]
    }
    private func packet(_ kind: DexKind, _ payload: Data = Data()) -> DexEffect? {
        guard authenticated, session != 0, let p = try? DexPacket(kind: kind, session: session, sequence: tx, payload: payload) else { return nil }
        tx &+= 1; return .send(p.packed())
    }
    private func status(_ value: DexPhase, level: UInt8 = 0) -> [DexEffect] {
        packet(.status, Data([value.rawValue, level])).map { [$0] } ?? []
    }
    private func clear() {
        epoch &+= 1; session = 0; deadline = 0; capture.removeAll(keepingCapacity: false)
        playback.removeAll(keepingCapacity: false); playbackOffset = 0; nextAudioAt = 0; tx = 0; rx = 0
    }
    /// A physical disconnect or failed handshake invalidates old provider work.
    public func link(_ verified: Bool) -> [DexEffect] {
        if verified && authenticated { return [] }
        let active = session != 0; clear(); lastSession = 0; authenticated = verified
        var e: [DexEffect] = active ? [.cancelAnswer] : []
        e += mode(verified ? .idle : .offline); return e
    }
    private func abort(notify: Bool, failure: Bool = false) -> [DexEffect] {
        guard session != 0 else { return [] }
        var e: [DexEffect] = [.cancelAnswer]
        if notify {
            if failure { e += status(.error) }
            else if let p = packet(.cancel) { e.append(p) }
        }
        clear(); e += mode(authenticated ? .idle : .offline); return e
    }
    public func cancel() -> [DexEffect] { abort(notify: true) }
    /// Urgent transport faults must drop all queued bytes and reauthenticate.
    public func transportFailed() -> [DexEffect] {
        var e = link(false); e.append(.resetTransport); return e
    }
    public func receive(_ raw: Data, now: TimeInterval) -> DexReception {
        guard authenticated else { return DexReception(accepted: false, effects: []) }
        guard let p = try? DexPacket.unpack(raw) else {
            // Corrupt authenticated stream: fail closed rather than submit a truncated recording.
            return DexReception(accepted: false, effects: abort(notify: true))
        }
        if p.kind == .start {
            guard session == 0, p.sequence == 0 else { return DexReception(accepted: false, effects: []) }
            if lastSession != 0 {
                let delta = p.session &- lastSession
                guard delta > 0 && delta < 0x8000 else { return DexReception(accepted: false, effects: []) }
            }
            clear(); session = p.session; lastSession = p.session; deadline = now + 31
            return DexReception(accepted: true, effects: mode(.listen) + status(.listen))
        }
        guard session != 0, p.session == session else { return DexReception(accepted: false, effects: []) }
        let delta = p.sequence &- rx
        guard delta != 0, delta < 0x8000 else { return DexReception(accepted: false, effects: []) }
        // Cancellation is always honored for a fresh in-session control packet, even if prior audio was missing.
        if p.kind == .cancel { return DexReception(accepted: true, effects: abort(notify: false)) }
        guard delta == 1, now < deadline else { return DexReception(accepted: false, effects: abort(notify: true)) }
        switch p.kind {
        case .audio where phase == .listen:
            guard capture.count < Self.maxCaptureFrames * DexADPCM.pcmBytes,
                  let pcm = try? DexADPCM.decode(p.payload) else { return DexReception(accepted: false, effects: abort(notify: true)) }
            rx = p.sequence; capture.append(pcm); return DexReception(accepted: true, effects: [])
        case .end where phase == .listen:
            rx = p.sequence
            guard capture.count >= Self.minCaptureFrames * DexADPCM.pcmBytes, let ticket = ticket else {
                return DexReception(accepted: false, effects: abort(notify: true))
            }
            let pcm = capture; capture.removeAll(keepingCapacity: false); deadline = now + 35
            return DexReception(accepted: true, effects: mode(.think) + status(.think) + [.answer(ticket, pcm)])
        default: return DexReception(accepted: false, effects: abort(notify: true))
        }
    }
    /// Worker completion may arrive after cancellation/reconnection; ticket prevents that reply leaking into a new turn.
    public func answered(_ ticket: DexTicket, pcm: Data, now: TimeInterval) -> [DexEffect] {
        guard self.ticket == ticket, authenticated, phase == .think else { return [] }
        guard now < deadline, !pcm.isEmpty, pcm.count % 2 == 0,
              pcm.count <= Self.maxPlaybackFrames * DexADPCM.pcmBytes else { return abort(notify: true, failure: true) }
        playback = pcm
        let padding = (DexADPCM.pcmBytes - playback.count % DexADPCM.pcmBytes) % DexADPCM.pcmBytes
        playback.append(Data(repeating: 0, count: padding)); playbackOffset = 0
        // Fixed clock (not accumulated 5 ms sleeps): fail closed on sustained BLE backpressure.
        nextAudioAt = now + 0.050; deadline = now + min(115, Double(playback.count / DexADPCM.pcmBytes) * Self.frameInterval + 5)
        return mode(.speak) + status(.speak)
    }
    public func answerFailed(_ ticket: DexTicket) -> [DexEffect] {
        guard self.ticket == ticket, phase == .think else { return [] }; return abort(notify: true, failure: true)
    }
    /// At most one audio packet per tick. `writable` means no unacknowledged or queued writes.
    /// This does not claim that the hardware supports 200+ GATT writes/sec.
    public func tick(now: TimeInterval, writable: Bool) -> [DexEffect] {
        guard authenticated, session != 0 else { return [] }
        guard now < deadline else { return abort(notify: true, failure: true) }
        guard phase == .speak, now >= nextAudioAt else { return [] }
        guard now - nextAudioAt <= maxPlaybackLag else { return transportFailed() }
        guard writable else { return [] }
        if playbackOffset == playback.count {
            let e = status(.idle); clear(); return e + mode(.idle)
        }
        let frame = playback.subdata(in: playbackOffset..<(playbackOffset + DexADPCM.pcmBytes))
        guard let adpcm = try? DexADPCM.encode(frame) else { return abort(notify: true, failure: true) }
        var e: [DexEffect] = []
        // 10 Hz mouth energy: separate protocol packet, same sequence space as all data writes.
        if playbackOffset % (20 * DexADPCM.pcmBytes) == 0 {
            e += status(.speak, level: (try? DexADPCM.energy(frame)) ?? 0)
        }
        if let p = packet(.playback, adpcm) { e.append(p) }
        playbackOffset += DexADPCM.pcmBytes; nextAudioAt += Self.frameInterval
        return e
    }
}
