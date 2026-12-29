#if os(iOS)
import Foundation
import CoreBluetooth
import UIKit

/// Actual CoreBluetooth adapter, used only by the explicitly held facade.
/// No stock services, no notify/subscribe, no restoration or auto-reconnect.
final class Dex5CoreBluetooth: NSObject,Dex5Transport,CBCentralManagerDelegate,CBPeripheralDelegate {
    var sink: ((Dex5TransportEvent)->Void)?
    private var central: CBCentralManager?
    private var peer: CBPeripheral?
    private var selected: UUID?
    private var service: CBService?
    private var rx: CBCharacteristic?,tx: CBCharacteristic?
    private var pendingRead: UUID?,pendingWrite: UUID?
    private var connectRequested=false,radioReady=false,closed=false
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
        central?.delegate=nil;central=nil;peer=nil;selected=nil;service=nil;rx=nil;tx=nil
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
            let list=s.characteristics,list.count==2,
            let r=list.first(where:{$0.uuid==CBUUID(string:Dex5PollSession.rxUUID)}),
            let t=list.first(where:{$0.uuid==CBUUID(string:Dex5PollSession.txUUID)}),
            r.properties == .write,t.properties == .read,!t.isNotifying else{revoke();return}
        let profile=Dex5Profile(service:s.uuid.uuidString,rx:r.uuid.uuidString,tx:t.uuid.uuidString,
             rxWriteOnly:true,txReadOnly:true,writeValueLimit:p.maximumWriteValueLength(for:.withResponse),
             qualifiedReadValueLimit:qualifiedReadValueLimit)
        guard profile.limit != nil else{revoke();return}
        rx=r;tx=t;sink?(.discovered(p.identifier,profile))
    }
    func read(id:UUID){
        dispatchPrecondition(condition:.onQueue(.main))
        guard !closed,let p=peer,p.state == .connected,let c=tx,!c.isNotifying,pendingRead==nil,pendingWrite==nil else{revoke();return}
        pendingRead=id;p.readValue(for:c)
    }
    func write(_ value:Data,id:UUID){
        dispatchPrecondition(condition:.onQueue(.main))
        guard !closed,let p=peer,p.state == .connected,let c=rx,
            pendingRead==nil,pendingWrite==nil,value.count<=p.maximumWriteValueLength(for:.withResponse),
            value.count<=qualifiedReadValueLimit,value.count<=249 else{revoke();return}
        pendingWrite=id;p.writeValue(value,for:c,type:.withResponse)
    }
    func peripheral(_ p:CBPeripheral,didUpdateValueFor c:CBCharacteristic,error:Error?){
        guard !closed,p===peer,c===tx,error==nil,!c.isNotifying,let id=pendingRead,let b=c.value else{revoke();return}
        pendingRead=nil;sink?(.read(id,b))
    }
    func peripheral(_ p:CBPeripheral,didWriteValueFor c:CBCharacteristic,error:Error?){
        guard !closed,p===peer,c===rx,error==nil,let id=pendingWrite else{revoke();return}
        pendingWrite=nil;sink?(.written(id))
    }
    func peripheral(_ p:CBPeripheral,didUpdateNotificationStateFor c:CBCharacteristic,error:Error?){if p===peer{revoke()}}
}

/// Public iOS shell. Build-time gate is deliberately false: board/native callback
/// qualification and real peripheral long-read semantics are still unproven.
/// Public app cannot inject a test transport or override that gate.
public final class Dex5HeldPhone:NSObject {
    public static let nativeProfileQualified=false
    private var controller:Dex5Controller?
    private var timer:Timer?
    private var used=false
    private var foreground:Bool {UIApplication.shared.applicationState == .active && !UIScreen.main.isCaptured}
    public var onClosed:(()->Void)?
    public var ready:Bool {controller?.ready == true}
    public var onWatchData:((UInt8,Data)->Void)?
    /// Explicit local-media callback; returns wire kinds 5 or 6 and payloads.
    /// No API engine or microphone activation here.
    public var prepareLocalWindow:((Int,Int,Int)->[(UInt8,Data)]?)?
    public var prepareAuthenticatedWindow:((UInt64,Int,Int,Int)->[(UInt8,Data)]?)?
    public var onWindowCommitted:((UInt64)->Void)?
    public func begin(selected:UUID,secret:inout Data,ownerConfirmed:Bool,qualifiedReadValueLimit:Int) throws{
        dispatchPrecondition(condition:.onQueue(.main))
        defer{secret.resetBytes(in:secret.startIndex..<secret.endIndex);secret.removeAll()}
        guard !used,Self.nativeProfileQualified,ownerConfirmed,foreground,qualifiedReadValueLimit==249 else{
            stop();throw Dex5SessionGateError.held
        }
        used=true
        let link=Dex5CoreBluetooth(qualifiedReadValueLimit:qualifiedReadValueLimit)
        let c=Dex5Controller(transport:link,clock:{UInt32(truncatingIfNeeded:DispatchTime.now().uptimeNanoseconds/1_000_000)},available:{[weak self] in self?.foreground == true})
        controller=c
        c.onClosed={[weak self] in self?.stop()}
        c.onWatchData={[weak self] kind,data in self?.onWatchData?(kind.rawValue,data)}
        c.onWindowCommitted={[weak self] id in self?.onWindowCommitted?(id)}
        c.prepareAuthenticatedWindow={[weak self] id,count,budget,limit in
            guard limit==249,let self=self else{return nil}
            let records=self.prepareAuthenticatedWindow != nil ? self.prepareAuthenticatedWindow?(id,count,budget,limit) : self.prepareLocalWindow?(count,budget,limit)
            guard let raw=records,raw.count==count else{return nil}
            let valid=raw.compactMap{ pair -> Dex5Controller.Outgoing? in
                guard let k=Dex5PollSession.Kind(rawValue:pair.0),k == .data || k == .batch else{return nil}
                return .init(kind:k,data:pair.1)
            }
            return valid.count==count ? valid:nil
        }
        for name in [UIApplication.willResignActiveNotification,UIApplication.didEnterBackgroundNotification,
                     UIScreen.capturedDidChangeNotification,UIApplication.userDidTakeScreenshotNotification] {
            NotificationCenter.default.addObserver(self,selector:#selector(interrupted),name:name,object:nil)
        }
        do{try c.begin(selected:selected,secret:&secret,ownerConfirmed:ownerConfirmed,boardQualified:Self.nativeProfileQualified)}
        catch{stop();throw error}
        guard controller != nil else{return}
        let t=Timer(timeInterval:0.05,repeats:true){[weak self] _ in self?.controller?.tick()}
        timer=t;RunLoop.main.add(t,forMode:.common)
    }
    @objc private func interrupted(){stop()}
    public func stop(){
        dispatchPrecondition(condition:.onQueue(.main))
        used=true;timer?.invalidate();timer=nil;NotificationCenter.default.removeObserver(self)
        let c=controller;controller=nil;c?.onClosed=nil;c?.close()
        onWatchData=nil;prepareLocalWindow=nil;prepareAuthenticatedWindow=nil;onWindowCommitted=nil
        let done=onClosed;onClosed=nil;done?()
    }
    deinit{
        timer?.invalidate();NotificationCenter.default.removeObserver(self)
        if let c=controller {
            if Thread.isMainThread { c.onClosed=nil;c.close() }
            else { DispatchQueue.main.async { c.onClosed=nil;c.close() } }
        }
    }
    public enum Dex5SessionGateError:Error {case held}
}
#endif
