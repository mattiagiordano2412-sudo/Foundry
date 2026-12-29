import Foundation

struct Dex5Profile: Equatable {
    let service: String, rx: String, tx: String
    let rxWriteOnly: Bool, txReadOnly: Bool
    let writeValueLimit: Int
    /// CoreBluetooth exposes write maximum, not long-read MTU or ATT handles.
    /// This user/board-qualified value is additional, never inferred from writes.
    let qualifiedReadValueLimit: Int
    var limit: Int? {
        guard service == Dex5PollSession.serviceUUID, rx == Dex5PollSession.rxUUID,
            tx == Dex5PollSession.txUUID, rxWriteOnly, txReadOnly else { return nil }
        let n = min(249, min(writeValueLimit,qualifiedReadValueLimit))
        return n >= 92 ? n : nil
    }
}

enum Dex5PeerResolution:Equatable {
    case connected,known,scan,reject
    static func select(_ id:UUID,connected:[UUID],known:[UUID])->Self {
        let c=connected.filter{$0==id}.count
        if c>1{return .reject};if c==1{return .connected}
        let k=known.filter{$0==id}.count
        if k>1{return .reject};return k==1 ? .known:.scan
    }
}

protocol Dex5Transport: AnyObject {
    var sink: ((Dex5TransportEvent) -> Void)? { get set }
    func begin(selected: UUID)
    func read(id: UUID)
    func write(_ value: Data, id: UUID)
    func stop()
}
enum Dex5TransportEvent {
    case discovered(UUID,Dex5Profile)
    case read(UUID,Data)
    case written(UUID)
    case revoked
}
/// One serial operation at a time; no packet-notification assumption.
/// Mock tests share this state with the held CoreBluetooth adapter.
final class Dex5Controller {
    struct Outgoing { let kind: Dex5PollSession.Kind; let data: Data }
    private enum After {
        case hello, finish, received(Dex5PollSession.Kind,Data), grant(Int), next(Int), duplicate, retryWindow, committed(UInt64), idle
    }
    private enum Phase { case fresh, connecting(UInt32), idle, read(UUID,UInt32), write(UUID,UInt32,After), closed }
    private let transport: Dex5Transport
    private let clock: () -> UInt32
    private let available: () -> Bool
    private var phase = Phase.fresh
    private var session: Dex5PollSession?
    private var peer: UUID?
    private var limit = 0
    private var lastPoll: UInt32 = 0
    private var windowCount = 0
    private var activeGrant:UInt64?
    private var replayedWindow = false
    private var lastSnapshotKind: Dex5PollSession.Kind?
    private(set) var ready = false
    var onClosed: (() -> Void)?
    var onWatchData: ((Dex5PollSession.Kind,Data) -> Void)?
    /// Caller supplies exactly count validated, locally authorized outgoing records;
    /// no engine/network/audio execution performed by this controller.
    var prepareWindow: ((Int,Int,Int) -> [Outgoing]?)?
    var prepareAuthenticatedWindow: ((UInt64,Int,Int,Int)->[Outgoing]?)?
    var onWindowCommitted: ((UInt64)->Void)?
    init(transport:Dex5Transport,clock:@escaping ()->UInt32,available:@escaping ()->Bool) {
        self.transport=transport;self.clock=clock;self.available=available
    }
    func begin(selected:UUID,secret:inout Data,ownerConfirmed:Bool,boardQualified:Bool) throws {
        defer { secret.resetBytes(in:secret.startIndex..<secret.endIndex);secret.removeAll() }
        guard case .fresh=phase, ownerConfirmed,boardQualified,available() else { close();throw Dex5PollSession.Rejected.invalid }
        do { session=try Dex5PollSession(freshSecret:&secret,now:clock()) }
        catch { close();throw error }
        peer=selected;phase = .connecting(clock())
        transport.sink={ [weak self] event in self?.receive(event) }
        transport.begin(selected:selected)
    }
    func close() {
        if case .closed=phase { return }
        phase = .closed;ready=false
        session?.close();session=nil;peer=nil;limit=0;windowCount=0;activeGrant=nil;lastSnapshotKind=nil
        transport.sink=nil;transport.stop()
        prepareWindow=nil;prepareAuthenticatedWindow=nil;onWindowCommitted=nil;onWatchData=nil
        let callback=onClosed;onClosed=nil;callback?()
    }
    private func live() -> Bool {
        guard available(),session?.tick(clock()) == true else { close();return false }
        return true
    }
    func tick() {
        if case .fresh=phase { return }
        if case .closed=phase { return }
        guard live() else { return }
        let now=clock()
        switch phase {
        case .connecting(let began) where now &- began >= 15_000: close()
        case .read(_,let began) where now &- began >= 3_000: close()
        case .write(_,let began,_) where now &- began >= 3_000: close()
        case .idle where now &- lastPoll >= 50:
            let id=UUID();phase = .read(id,now)
            transport.read(id:id)
        default: break
        }
    }
    private func write(_ b:Data,after:After) throws {
        guard live(),b.count <= limit,(28...249).contains(b.count) else { throw Dex5PollSession.Rejected.invalid }
        let id=UUID();phase = .write(id,clock(),after)
        transport.write(b,id:id)
    }
    private func idle() { phase = .idle;lastPoll=clock() }
    private func receive(_ event:Dex5TransportEvent) {
        if case .closed=phase { return }
        guard live(),let s=session else { return }
        let now=clock()
        switch phase {
        case .connecting(let began) where now &- began >= 15_000: close();return
        case .read(_,let began) where now &- began >= 3_000: close();return
        case .write(_,let began,_) where now &- began >= 3_000: close();return
        default: break
        }
        do {
            switch event {
            case .revoked: close()
            case let .discovered(id,profile):
                guard case .connecting=phase,id==peer,let bound=profile.limit else { throw Dex5PollSession.Rejected.invalid }
                limit=bound;try write(s.start(now:clock()),after:.hello)
            case let .read(id,data):
                guard case .read(let expected,_) = phase,id==expected else { throw Dex5PollSession.Rejected.invalid }
                guard data.count <= limit else { throw Dex5PollSession.Rejected.invalid }
                if data.isEmpty { idle();return }
                switch try s.receive(data,now:clock()) {
                case .stale: idle()
                case .duplicate(let reply):
                    let retry = lastSnapshotKind == .turnGrant && windowCount > 0
                    if retry {
                        guard !replayedWindow else { throw Dex5PollSession.Rejected.invalid }
                        replayedWindow=true
                    }
                    try write(reply,after:retry ? .retryWindow : .duplicate)
                case .accepted(let kind,let payload,let reply):
                    lastSnapshotKind=kind
                    switch kind {
                    case .ack: try write(reply,after:.idle)
                    case .finish: try write(reply,after:.finish)
                    case .data,.batch:
                        guard ready else { throw Dex5PollSession.Rejected.invalid }
                        try write(reply,after:.received(kind,payload))
                    case .turnGrant:
                        guard ready,activeGrant==nil,let grant=s.grant,let records=(prepareAuthenticatedWindow != nil ? prepareAuthenticatedWindow?(grant.id,grant.count,grant.budget,limit) : prepareWindow?(grant.count,grant.budget,limit)),
                            records.count==grant.count else { throw Dex5PollSession.Rejected.invalid }
                        // Bind each actual ciphertext length to qualified profile and aggregate bound.
                        for record in records {
                            guard record.data.count+28 <= limit else { throw Dex5PollSession.Rejected.invalid }
                            try s.offer(record.kind,payload:record.data,now:clock())
                        }
                        windowCount=grant.count;activeGrant=grant.id;replayedWindow=false
                        try write(reply,after:.grant(grant.count))
                    case .rxAck:
                        guard windowCount>0,let grantID=activeGrant else { throw Dex5PollSession.Rejected.invalid }
                        windowCount=0;try write(reply,after:.committed(grantID))
                    default: throw Dex5PollSession.Rejected.invalid
                    }
                }
            case .written(let id):
                guard case .write(let expected,_,let after)=phase,id==expected else { throw Dex5PollSession.Rejected.invalid }
                switch after {
                case .hello,.idle,.duplicate: idle()
                case .committed(let grantID):
                    guard activeGrant==grantID else {throw Dex5PollSession.Rejected.invalid}
                    activeGrant=nil;idle();onWindowCommitted?(grantID)
                case .finish:
                    guard s.ready else { throw Dex5PollSession.Rejected.invalid };ready=true;idle()
                case .received(let kind,let payload):
                    // Exactly one application event after local ACK-write completion.
                    // This is not a claim that the peer committed or played audio.
                    idle();onWatchData?(kind,payload)
                case .grant(let count):
                    guard count==windowCount else { throw Dex5PollSession.Rejected.invalid }
                    try write(s.wire(index:0,now:clock()),after:.next(1))
                case .next(let index):
                    if index < windowCount { try write(s.wire(index:index,now:clock()),after:.next(index+1)) }
                    else { idle() }
                case .retryWindow:
                    try s.restartWrites(now:clock())
                    try write(s.wire(index:0,now:clock()),after:.next(1))
                }
            }
        } catch { close() }
    }
}
