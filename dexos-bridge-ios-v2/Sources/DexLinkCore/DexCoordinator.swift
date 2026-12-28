import Foundation

/// Worker must use authenticated watch PCM16LE (16 kHz, mono) only.
/// Implement with DexSpeech -> approved text provider -> DexSpeech; no credentials here.
public protocol DexSpeechProvider: AnyObject {
    func answer(_ pcm: Data, completion: @escaping (Result<Data, Error>) -> Void)
    func cancel()
}
/// A full DexPacket per write, acknowledged by the actual transport. The wire
/// must deliver readiness again after that acknowledgement; false is a hard fault.
public protocol DexLinkWire: AnyObject {
    var writable: Bool { get }
    func send(_ packet: Data) -> Bool
    func resetConnection()
}

/// Bind all calls and transport callbacks to DispatchQueue.main. Worker completions
/// can arrive from any thread. Bounded queue, one acknowledged write in flight.
public final class DexCoordinator {
    private weak var wire: DexLinkWire?
    private let provider: DexSpeechProvider
    public let session: DexSession
    private var queue: [Data] = []
    private var timer: DispatchSourceTimer?
    public var onPhase: ((DexPhase) -> Void)?
    public init(wire: DexLinkWire, provider: DexSpeechProvider, session: DexSession = DexSession()) {
        self.wire = wire; self.provider = provider; self.session = session
    }
    deinit { timer?.cancel(); provider.cancel() }
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }
    public func authenticatedLink(_ verified: Bool) {
        dispatchPrecondition(condition: .onQueue(.main))
        if !verified || !session.authenticated { queue.removeAll(keepingCapacity: false) }
        apply(session.link(verified))
        if verified && timer == nil {
            let t = DispatchSource.makeTimerSource(queue: .main)
            t.schedule(deadline: .now(), repeating: .microseconds(2500), leeway: .milliseconds(1))
            t.setEventHandler { [weak self] in self?.poll() }; timer = t; t.resume()
        } else if !verified { timer?.cancel(); timer = nil }
    }
    @discardableResult public func receive(_ data: Data) -> Bool {
        dispatchPrecondition(condition: .onQueue(.main))
        let result = session.receive(data, now: now); apply(result.effects); return result.accepted
    }
    public func writeAcknowledged() { dispatchPrecondition(condition: .onQueue(.main)); poll() }
    public func cancelTurn() { dispatchPrecondition(condition: .onQueue(.main)); apply(session.cancel()) }
    private func poll() {
        pump()
        apply(session.tick(now: now, writable: queue.isEmpty && (wire?.writable ?? false)))
    }
    private func apply(_ effects: [DexEffect]) {
        for effect in effects {
            switch effect {
            case let .send(data):
                // No unbounded queue and no silent loss when backpressured.
                guard queue.count < 4 else { apply(session.transportFailed()); return }
                queue.append(data)
            case let .phase(phase): onPhase?(phase)
            case .cancelAnswer:
                provider.cancel(); queue.removeAll(keepingCapacity: false)
            case .resetTransport:
                timer?.cancel(); timer = nil; queue.removeAll(keepingCapacity: false); wire?.resetConnection()
            case let .answer(ticket, pcm):
                provider.answer(pcm) { [weak self] result in
                    DispatchQueue.main.async { [weak self] in
                        guard let self = self else { return }
                        switch result {
                        case let .success(pcm): self.apply(self.session.answered(ticket, pcm: pcm, now: self.now))
                        case .failure: self.apply(self.session.answerFailed(ticket))
                        }
                    }
                }
            }
        }
        pump()
    }
    private func pump() {
        guard !queue.isEmpty, let wire = wire, wire.writable else { return }
        let next = queue.removeFirst()
        if !wire.send(next) { apply(session.transportFailed()) }
    }
}
