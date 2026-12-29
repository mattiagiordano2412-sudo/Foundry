#if os(iOS)
import Foundation
import CoreBluetooth
import UIKit

/// Actual CoreBluetooth adapter, used only by the explicitly held facade.
/// No stock services, notify-only wake hint, no restoration or auto-reconnect.
final class Dex6CoreBluetooth: NSObject,Dex5Transport,CBCentralManagerDelegate,CBPeripheralDelegate {
    var sink: ((Dex5TransportEvent)->Void)?
    private var central: CBCentralManager?
    private var peer: CBPeripheral?
    private var selected: UUID?
    private var service: CBService?
    private var rx: CBCharacteristic?,tx: CBCharacteristic?,wake:CBCharacteristic?
    private var pendingRead: UUID?,pendingWrite: UUID?
    private var connectRequested=false,radioReady=false,closed=false,subscriptionRequested=false
    private let qualifiedReadValueLimit:Int
    init(qualifiedReadValueLimit:Int){self.qualifiedReadValueLimit=qualifiedReadValueLimit}
    private func revoke(){let sent=sink;stop();sent?(.revoked)}
    func begin(selected:UUID){
        dispatchPrecondition(condition:.onQueue(.main))
        guard central==nil,!closed else{revoke();return}
        self.selected=selected
        central=CBCentralManager(delegate:self,queue:.main)
    }
    func stop(){
        dispatchPrecondition(condition:.onQueue(.main))
        guard !closed else{return};closed=true
        central?.stopScan();peer?.delegate=nil
        if let p=peer,connectRequested {central?.cancelPeripheralConnection(p)}
        central?.delegate=nil;central=nil;peer=nil;selected=nil;service=nil;rx=nil;tx=nil;wake=nil
        pendingRead=nil;pendingWrite=nil;sink=nil
    }
    private func attach(_ p:CBPeripheral,_ manager:CBCentralManager){
        guard p.identifier==selected,peer==nil,p.delegate==nil,!connectRequested else{revoke();return}
        manager.stopScan();peer=p;p.delegate=self;connectRequested=true
        // Even a peripheral already system-connected by another app needs this
        // local app connection. Never adopt an unrelated selected ID.
        manager.connect(p,options:nil)
    }
    func centralManagerDidUpdateState(_ manager:CBCentralManager){
        guard !closed,manager===central else{return}
        if manager.state == .unknown || manager.state == .resetting {
            if radioReady {revoke()}
            return
        }
        guard manager.state == .poweredOn,let id=selected else{revoke();return}
        if radioReady{return};radioReady=true
        let connected=manager.retrieveConnectedPeripherals(withServices:[CBUUID(string:Dex5PollSession.serviceUUID)])
        let known=manager.retrievePeripherals(withIdentifiers:[id])
        switch Dex5PeerResolution.select(id,connected:connected.map(\.identifier),known:known.map(\.identifier)){
        case .connected: if let p=connected.first(where:{$0.identifier==id}){attach(p,manager)}else{revoke()}
        case .known: if let p=known.first(where:{$0.identifier==id}){attach(p,manager)}else{revoke()}
        case .scan: manager.scanForPeripherals(withServices:[CBUUID(string:Dex5PollSession.serviceUUID)],options:[CBCentralManagerScanOptionAllowDuplicatesKey:false])
        case .reject: revoke()
        }
    }
    func centralManager(_ manager:CBCentralManager,didDiscover p:CBPeripheral,advertisementData:[String:Any],rssi RSSI:NSNumber){
        guard !closed,manager===central,p.identifier==selected,peer==nil else{return}
        attach(p,manager)
    }
    func centralManager(_ manager:CBCentralManager,didConnect p:CBPeripheral){
        guard !closed,manager===central,p===peer,connectRequested,service==nil else{revoke();return}
        p.discoverServices([CBUUID(string:Dex5PollSession.serviceUUID)])
    }
    func centralManager(_ manager:CBCentralManager,didDisconnectPeripheral p:CBPeripheral,error:Error?){
        if p===peer {revoke()}
    }
    func centralManager(_ manager:CBCentralManager,didFailToConnect p:CBPeripheral,error:Error?){
        if p===peer {revoke()}
    }
    func peripheral(_ p:CBPeripheral,didModifyServices invalidatedServices:[CBService]){if p===peer{revoke()}}
    func peripheral(_ p:CBPeripheral,didDiscoverServices error:Error?){
        guard !closed,p===peer,error==nil,service==nil,
            let list=p.services?.filter({$0.uuid==CBUUID(string:Dex5PollSession.serviceUUID)}),
            list.count==1,let s=list.first,s.isPrimary else{revoke();return}
        service=s;p.discoverCharacteristics(nil,for:s)
    }
    func peripheral(_ p:CBPeripheral,didDiscoverCharacteristicsFor s:CBService,error:Error?){
        guard !closed,p===peer,s===service,error==nil,rx==nil,tx==nil,
            let list=s.characteristics,list.count==3,
            let r=list.first(where:{$0.uuid==CBUUID(string:Dex5PollSession.rxUUID)}),
            let t=list.first(where:{$0.uuid==CBUUID(string:Dex5PollSession.txUUID)}),
            let h=list.first(where:{$0.uuid==CBUUID(string:Dex5PollSession.wakeUUID)}),
            r.properties == .write,t.properties == .read,h.properties == .notify,!t.isNotifying,!h.isNotifying else{revoke();return}
        let profile=Dex5Profile(service:s.uuid.uuidString,rx:r.uuid.uuidString,tx:t.uuid.uuidString,wake:h.uuid.uuidString,
             rxWriteOnly:true,txReadOnly:true,wakeNotifyOnly:true,writeValueLimit:p.maximumWriteValueLength(for:.withResponse),
             qualifiedReadValueLimit:qualifiedReadValueLimit)
        guard profile.limit != nil else{revoke();return}
        rx=r;tx=t;wake=h;sink?(.discovered(p.identifier,profile))
    }
    func subscribeWake(){
        dispatchPrecondition(condition:.onQueue(.main))
        guard !closed,!subscriptionRequested,let p=peer,p.state == .connected,
              let h=wake,!h.isNotifying,pendingRead==nil,pendingWrite==nil else{revoke();return}
        subscriptionRequested=true;p.setNotifyValue(true,for:h)
    }
    func read(id:UUID){
        dispatchPrecondition(condition:.onQueue(.main))
        guard !closed,let p=peer,p.state == .connected,let c=tx,!c.isNotifying,wake?.isNotifying == true,pendingRead==nil,pendingWrite==nil else{revoke();return}
        pendingRead=id;p.readValue(for:c)
    }
    func write(_ value:Data,id:UUID){
        dispatchPrecondition(condition:.onQueue(.main))
        guard !closed,let p=peer,p.state == .connected,let c=rx,wake?.isNotifying == true,
            pendingRead==nil,pendingWrite==nil,value.count<=p.maximumWriteValueLength(for:.withResponse),
            value.count<=qualifiedReadValueLimit,value.count<=249 else{revoke();return}
        pendingWrite=id;p.writeValue(value,for:c,type:.withResponse)
    }
    func peripheral(_ p:CBPeripheral,didUpdateValueFor c:CBCharacteristic,error:Error?){
        if p===peer,c===wake {
            guard !closed,error==nil,c.isNotifying,let b=c.value else{revoke();return}
            sink?(.hint(b));return
        }
        guard !closed,p===peer,c===tx,error==nil,!c.isNotifying,let id=pendingRead,let b=c.value else{revoke();return}
        pendingRead=nil;sink?(.read(id,b))
    }
    func peripheral(_ p:CBPeripheral,didWriteValueFor c:CBCharacteristic,error:Error?){
        guard !closed,p===peer,c===rx,error==nil,let id=pendingWrite else{revoke();return}
        pendingWrite=nil;sink?(.written(id))
    }
    func peripheral(_ p:CBPeripheral,didUpdateNotificationStateFor c:CBCharacteristic,error:Error?){
        guard !closed,p===peer,c===wake,subscriptionRequested,error==nil,c.isNotifying,
             let s=service,let r=rx,let t=tx else{revoke();return}
        let profile=Dex5Profile(service:s.uuid.uuidString,rx:r.uuid.uuidString,tx:t.uuid.uuidString,wake:c.uuid.uuidString,
             rxWriteOnly:true,txReadOnly:true,wakeNotifyOnly:true,writeValueLimit:p.maximumWriteValueLength(for:.withResponse),qualifiedReadValueLimit:qualifiedReadValueLimit)
        guard profile.limit==249 else{revoke();return}
        sink?(.subscribed)
    }
}

/// Held wake-only public iOS shell. Native qualification remains false.
/// Fresh typed seed is consumed only in foreground with explicit owner consent.
public final class Dex6HeldWakePhone:NSObject {
    public static let nativeProfileQualified=false
    private var controller:Dex6WakeController?
    private var timer:Timer?
    private var task:UIBackgroundTaskIdentifier = .invalid
    private var used=false
    private var foreground:Bool {UIApplication.shared.applicationState == .active && !UIScreen.main.isCaptured}
    public var onClosed:(()->Void)?
    public var onArmReady:(()->Void)?
    public var ready:Bool {controller?.ready == true}
    // Check monotonic expiry now, not a stale ready flag after iOS suspension.
    // Already-established tick never starts a new poll; it may revoke.
    func hasCurrentAuthority()->Bool{
        dispatchPrecondition(condition:.onQueue(.main))
        guard ready else{return false}
        controller?.tick()
        return ready
    }
    public var canArm:Bool {controller?.canArm == true}
    public var onWatchData:((UInt8,Data)->Void)?
    public var prepareLocalWindow:((UInt64,Int,Int,Int)->[(UInt8,Data)]?)?
    public var onWindowCommitted:((UInt64)->Void)?
    private func acquireTask()->Bool{
        if task != .invalid{return true}
        let acquired=UIApplication.shared.beginBackgroundTask(withName:"Dex mailbox wake"){[weak self] in self?.controller?.expiration();self?.endTask()}
        task=acquired
        return task != .invalid
    }
    private func endTask(){if task != .invalid{let id=task;task = .invalid;UIApplication.shared.endBackgroundTask(id)}}
    /// Discover the exact selected device before entering or deriving any seed.
    public func connect(selected:UUID,ownerConfirmed:Bool,backgroundConfirmed:Bool,qualifiedReadValueLimit:Int)throws{
        dispatchPrecondition(condition:.onQueue(.main))
        guard !used,Self.nativeProfileQualified,ownerConfirmed,foreground,qualifiedReadValueLimit==249 else{
            stop();throw Dex6SessionGateError.held
        }
        used=true
        let link=Dex6CoreBluetooth(qualifiedReadValueLimit:qualifiedReadValueLimit)
        let c=Dex6WakeController(transport:link,clock:{UInt32(truncatingIfNeeded:DispatchTime.now().uptimeNanoseconds/1_000_000)},foreground:{[weak self] in self?.foreground == true},
            beginWakeLease:{[weak self] in self?.acquireTask() == true},endWakeLease:{[weak self] in self?.endTask()})
        controller=c;c.onClosed={[weak self] in self?.stop()}
        c.onArmReady={[weak self] in self?.onArmReady?()}
        c.onWatchData={[weak self] kind,data in self?.onWatchData?(kind.rawValue,data)}
        c.onWindowCommitted={[weak self] id in self?.onWindowCommitted?(id)}
        c.prepareWindow={[weak self] id,count,budget,limit in
            guard let raw=self?.prepareLocalWindow?(id,count,budget,limit),raw.count==count else{return nil}
            let valid=raw.compactMap{ pair -> Dex6WakeController.Outgoing? in
                guard let k=Dex5PollSession.Kind(rawValue:pair.0),k == .data || k == .batch else{return nil}
                return .init(kind:k,data:pair.1)
            }
            return valid.count==count ? valid:nil
        }
        NotificationCenter.default.addObserver(self,selector:#selector(enteredBackground),name:UIApplication.didEnterBackgroundNotification,object:nil)
        NotificationCenter.default.addObserver(self,selector:#selector(resigned),name:UIApplication.willResignActiveNotification,object:nil)
        NotificationCenter.default.addObserver(self,selector:#selector(active),name:UIApplication.didBecomeActiveNotification,object:nil)
        for name in [UIScreen.capturedDidChangeNotification,UIApplication.userDidTakeScreenshotNotification,UIApplication.willTerminateNotification]{
            NotificationCenter.default.addObserver(self,selector:#selector(interrupted),name:name,object:nil)
        }
        do{try c.connect(selected:selected,ownerConfirmed:ownerConfirmed,boardQualified:Self.nativeProfileQualified,backgroundConfirmed:backgroundConfirmed)}
        catch{stop();throw error}
        active()
    }
    /// Local watch must have accepted / submitted the same fresh seed after
    /// discovery, on this exact connection. Only then derive and subscribe.
    public func arm(typedSeed:inout Data,localSubmitConfirmed:Bool)throws{
        dispatchPrecondition(condition:.onQueue(.main))
        defer{typedSeed.resetBytes(in:typedSeed.startIndex..<typedSeed.endIndex);typedSeed.removeAll()}
        guard Self.nativeProfileQualified,foreground,localSubmitConfirmed,let c=controller,c.canArm else{
            stop();throw Dex6SessionGateError.held
        }
        var secret:Data
        do{secret=try Dex6Enrollment.derive(seed:&typedSeed)}catch{stop();throw error}
        defer{secret.resetBytes(in:secret.startIndex..<secret.endIndex);secret.removeAll()}
        do{try c.arm(secret:&secret,localSubmitConfirmed:true)}catch{stop();throw error}
    }
    @objc private func resigned(){timer?.invalidate();timer=nil;controller?.didEnterBackground()}
    @objc private func enteredBackground(){timer?.invalidate();timer=nil;controller?.didEnterBackground()}
    @objc private func active(){
        guard foreground,controller != nil else{return}
        controller?.tick()
        guard controller != nil,timer==nil else{return}
        // Foreground bounded handshake poll; established flow is hint-driven.
        let t=Timer(timeInterval:0.05,repeats:true){[weak self] _ in self?.controller?.tick()}
        timer=t;RunLoop.main.add(t,forMode:.common)
    }
    @objc private func interrupted(){stop()}
    public func stop(){
        dispatchPrecondition(condition:.onQueue(.main));used=true
        timer?.invalidate();timer=nil;NotificationCenter.default.removeObserver(self)
        let c=controller;controller=nil;c?.onClosed=nil;c?.close();endTask()
        onWatchData=nil;prepareLocalWindow=nil;onArmReady=nil;onWindowCommitted=nil
        let done=onClosed;onClosed=nil;done?()
    }
    deinit{
        timer?.invalidate();NotificationCenter.default.removeObserver(self)
        let c=controller,id=task
        if Thread.isMainThread {c?.onClosed=nil;c?.close();if id != .invalid{UIApplication.shared.endBackgroundTask(id)}}
        else {DispatchQueue.main.async{c?.onClosed=nil;c?.close();if id != .invalid{UIApplication.shared.endBackgroundTask(id)}}}
    }
    public enum Dex6SessionGateError:Error {case held}
}
#endif
