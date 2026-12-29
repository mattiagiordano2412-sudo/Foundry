import Foundation

struct Dex5Profile: Equatable {
    let service: String, rx: String, tx: String, wake: String
    let rxWriteOnly: Bool, txReadOnly: Bool, wakeNotifyOnly: Bool
    let writeValueLimit: Int
    /// CoreBluetooth exposes write maximum, not long-read MTU or ATT handles.
    /// This user/board-qualified value is additional, never inferred from writes.
    let qualifiedReadValueLimit: Int
    var limit: Int? {
        guard service == Dex5PollSession.serviceUUID, rx == Dex5PollSession.rxUUID,
            tx == Dex5PollSession.txUUID, wake == Dex5PollSession.wakeUUID, rxWriteOnly, txReadOnly, wakeNotifyOnly else { return nil }
        let n = min(249, min(writeValueLimit,qualifiedReadValueLimit))
        return n == 249 ? n : nil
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
    func subscribeWake()
    func read(id: UUID)
    func write(_ value: Data, id: UUID)
    func stop()
}
enum Dex5TransportEvent {
    case discovered(UUID,Dex5Profile)
    case read(UUID,Data)
    case written(UUID)
    case subscribed
    case hint(Data)
    case revoked
}
/// One serial operation at a time; no packet-notification assumption.
/// Mock tests share this state with the held CoreBluetooth adapter.
final class Dex6WakeController {
    struct Outgoing { let kind: Dex5PollSession.Kind; let data: Data }
    private enum After {
        case hello, finish, received(Dex5PollSession.Kind,Data), grant(Int), next(Int), duplicate, retryWindow, committed(UInt64), idle
    }
    private enum Phase { case fresh, connecting(UInt32), awaitingArm(UInt32), subscribing(UInt32), idle, read(UUID,UInt32), write(UUID,UInt32,After), closed }
    private let transport: Dex5Transport
    private let clock: () -> UInt32
    private let foreground: () -> Bool
    private let beginWakeLease: () -> Bool
    private let endWakeLease: () -> Void
    private var leased = false
    private var leaseStarted:UInt32=0
    private var backgroundAllowed = false
    private var pendingHint = false
    private var lastHandshakePoll:UInt32=0
    private var phase = Phase.fresh
    private var session: Dex5PollSession?
    private var peer: UUID?
    private var limit = 0
    
    private var windowCount = 0
    private var windowID:UInt64?
    private var replayedWindow = false
    private var lastSnapshotKind: Dex5PollSession.Kind?
    private(set) var ready = false
    var canArm:Bool {if case .awaitingArm=phase{return true};return false}
    var onClosed: (() -> Void)?
    var onArmReady: (() -> Void)?
    var onWatchData: ((Dex5PollSession.Kind,Data) -> Void)?
    var onWindowCommitted: ((UInt64) -> Void)?
    /// Caller supplies exactly count validated, locally authorized outgoing records;
    /// no engine/network/audio execution performed by this controller.
    var prepareWindow: ((UInt64,Int,Int,Int) -> [Outgoing]?)?
    init(transport:Dex5Transport,clock:@escaping ()->UInt32,foreground:@escaping ()->Bool,
         beginWakeLease:@escaping ()->Bool,endWakeLease:@escaping ()->Void) {
        self.transport=transport;self.clock=clock;self.foreground=foreground
        self.beginWakeLease=beginWakeLease;self.endWakeLease=endWakeLease
    }
    func connect(selected:UUID,ownerConfirmed:Bool,boardQualified:Bool,backgroundConfirmed:Bool) throws {
        guard case .fresh=phase, ownerConfirmed,boardQualified,foreground() else { close();throw Dex5PollSession.Rejected.invalid }
        backgroundAllowed=backgroundConfirmed;peer=selected;phase = .connecting(clock())
        transport.sink={ [weak self] event in self?.receive(event) }
        transport.begin(selected:selected)
    }
    /// Only after the owner has locally submitted the typed seed on this exact
    /// already connected watch. No phone enrollment on raw connect or wake.
    func arm(secret:inout Data,localSubmitConfirmed:Bool) throws {
        defer{secret.resetBytes(in:secret.startIndex..<secret.endIndex);secret.removeAll()}
        guard case .awaitingArm(let began)=phase,clock() &- began < 60_000,foreground(),localSubmitConfirmed,
            session==nil else {close();throw Dex5PollSession.Rejected.invalid}
        do{session=try Dex5PollSession(freshSecret:&secret,now:clock())}
        catch{close();throw error}
        phase = .subscribing(clock())
        transport.subscribeWake()
    }
    func close() {
        if case .closed=phase { return }
        phase = .closed;ready=false;pendingHint=false
        session?.close();session=nil;peer=nil;limit=0;windowCount=0;windowID=nil;lastSnapshotKind=nil
        transport.sink=nil;transport.stop();endLease()
        prepareWindow=nil;onWatchData=nil;onArmReady=nil;onWindowCommitted=nil
        let callback=onClosed;onClosed=nil;callback?()
    }
    private func live() -> Bool {
        guard (foreground() || (backgroundAllowed && ready)), (!leased || clock() &- leaseStarted < 8_000),session?.tick(clock()) == true else { close();return false }
        return true
    }
    func tick() {
        let now=clock()
        switch phase {
        case .fresh,.closed:return
        case .connecting(let began):
            if !foreground() || now &- began >= 15_000 {close()};return
        case .awaitingArm(let began):
            if !foreground() || now &- began >= 60_000 {close()};return
        case .subscribing(let began):
            if !foreground() || now &- began >= 5_000 || session?.tick(now) != true {close()};return
        default:break
        }
        guard live() else{return}
        switch phase {
        case .read(_,let began) where now &- began >= 3_000: close()
        case .write(_,let began,_) where now &- began >= 3_000: close()
        case .idle where !ready && foreground() && now &- lastHandshakePoll >= 50:
            startRead()
        default:break
        }
    }
    private func write(_ b:Data,after:After) throws {
        guard live(),ensureLease(),b.count <= limit,(28...249).contains(b.count) else { throw Dex5PollSession.Rejected.invalid }
        let id=UUID();phase = .write(id,clock(),after)
        transport.write(b,id:id)
    }
    private func endLease(){if leased{leased=false;endWakeLease()}}
    private func ensureLease(force:Bool=false)->Bool{
        if foreground() && !force{return true}
        if leased{return true}
        guard backgroundAllowed,ready,beginWakeLease() else{close();return false}
        leased=true;leaseStarted=clock();return true
    }
    private func startRead(){
        guard case .idle=phase,live(),ensureLease() else{return}
        pendingHint=false
        let id=UUID();phase = .read(id,clock());transport.read(id:id)
    }
    private func idle() {
        phase = .idle;lastHandshakePoll=clock()
        if ready && pendingHint{startRead()}else{endLease()}
    }
    /// In foreground only, timer checks deadlines; background has no timer.
    /// Lifecycle transition obtains a finite lease only for already in-flight work.
    func didEnterBackground(){
        guard backgroundAllowed,ready,live() else{close();return}
        switch phase {
        case .idle:break
        case .read,.write: _=ensureLease(force:true)
        default:close()
        }
    }
    func expiration(){close()}
    private func receive(_ event:Dex5TransportEvent) {
        if case .closed=phase{return}
        let now=clock()
        switch phase {
        case .connecting(let began):
            guard foreground(),now &- began < 15_000,
                case let .discovered(id,profile)=event,id==peer,let bound=profile.limit else{close();return}
            limit=bound;phase = .awaitingArm(now);onArmReady?();return
        case .awaitingArm:
            // No wake or other callback may enroll or re-connect.
            close();return
        case .subscribing(let began):
            guard foreground(),now &- began < 5_000,let s=session,s.tick(now) else{close();return}
            switch event {
            case .subscribed:
                do{try write(s.start(now:now),after:.hello)}catch{close()}
            case .hint(let b) where b==Data([1]):break
            default:close()
            }
            return
        default:break
        }
        guard live(),let s=session else{return}
        switch phase {
        case .read(_,let began) where now &- began >= 3_000: close();return
        case .write(_,let began,_) where now &- began >= 3_000: close();return
        default: break
        }
        do {
            switch event {
            case .revoked: close()
            case .hint(let bytes):
                // Opaque hint is never trusted as voice/tap or authorization.
                guard bytes == Data([1]) else{throw Dex5PollSession.Rejected.invalid}
                // Watch intentionally suppresses hints during unauthenticated handshake.
                // Foreground-only polling handles it; no hint is authorization.
                guard ready else{return}
                switch phase {
                case .idle:startRead()
                case .read,.write:pendingHint=true
                case .connecting:pendingHint=true
                default:break
                }
            case .discovered,.subscribed:throw Dex5PollSession.Rejected.invalid
            case let .read(id,data):
                guard case .read(let expected,_) = phase,id==expected,ensureLease() else { throw Dex5PollSession.Rejected.invalid }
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
                        guard ready,let grant=s.grant,let records=prepareWindow?(grant.id,grant.count,grant.budget,limit),
                            records.count==grant.count else { throw Dex5PollSession.Rejected.invalid }
                        // Bind each actual ciphertext length to qualified profile and aggregate bound.
                        for record in records {
                            guard record.data.count+28 <= limit else { throw Dex5PollSession.Rejected.invalid }
                            try s.offer(record.kind,payload:record.data,now:clock())
                        }
                        windowCount=grant.count;windowID=grant.id;replayedWindow=false
                        try write(reply,after:.grant(grant.count))
                    case .rxAck:
                        guard windowCount>0,let committedID=windowID else { throw Dex5PollSession.Rejected.invalid }
                        windowCount=0;windowID=nil;try write(reply,after:.committed(committedID))
                    default: throw Dex5PollSession.Rejected.invalid
                    }
                }
            case .written(let id):
                guard case .write(let expected,_,let after)=phase,id==expected,ensureLease() else { throw Dex5PollSession.Rejected.invalid }
                switch after {
                case .hello,.idle,.duplicate: idle()
                case .committed(let grantID):
                    onWindowCommitted?(grantID)
                    if case .write(let current,_,_)=phase,current==id{idle()}
                case .finish:
                    guard s.ready else { throw Dex5PollSession.Rejected.invalid };ready=true;idle()
                case .received(let kind,let payload):
                    // Exactly one application event after local ACK-write completion.
                    // This is not a claim that the peer committed or played audio.
                    onWatchData?(kind,payload)
                    if case .write(let current,_,_)=phase,current==id{idle()}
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
