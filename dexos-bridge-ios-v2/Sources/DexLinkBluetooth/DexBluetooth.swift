import Foundation
import DexLinkCore
#if canImport(CoreBluetooth) && canImport(CryptoKit) && canImport(Security)
@preconcurrency import CoreBluetooth

/// These are NEW custom DexOS UUIDs, not MoYoung stock services. They are used
/// only after a real custom firmware GATT implementation exists.
public enum DexGATT {
    public static let service = CBUUID(string:"7D9E5F10-4C1B-4A38-91E8-68B5A10FDE01")
    public static let phoneToWatch = CBUUID(string:"7D9E5F10-4C1B-4A38-91E8-68B5A10FDE02")
    public static let watchToPhone = CBUUID(string:"7D9E5F10-4C1B-4A38-91E8-68B5A10FDE03")
    public static let auth = CBUUID(string:"7D9E5F10-4C1B-4A38-91E8-68B5A10FDE04")
}

/// One explicitly selected peripheral, fresh mutual authentication every time,
/// bounded reconnect and acknowledged writes. Main queue only. This class does
/// not pair provision, flash firmware or open any stock watch service.
public final class DexBluetooth: NSObject, DexLinkWire, CBCentralManagerDelegate, CBPeripheralDelegate {
    public enum LinkState: Equatable { case stopped, scanning, connecting, discovering, subscribing, authenticating, verified, disconnecting, retrying }
    public var onLink: ((Bool) -> Void)?
    public var onData: ((Data) -> Void)?
    public var onReady: (() -> Void)?
    public var onState: ((LinkState) -> Void)?
    public var onFault: ((String) -> Void)?
    public private(set) var state: LinkState = .stopped
    private let loadPairingKey: () throws -> Data
    private var central: CBCentralManager!
    private var target: UUID?, peer: CBPeripheral?
    private var dataWrite: CBCharacteristic?, dataNotify: CBCharacteristic?, authChar: CBCharacteristic?
    private var handshake: DexAuthHandshake?
    private var pendingAuth: Data?, outstanding: CBUUID?
    private var attempt = 0, epoch: UInt64 = 0, writeSerial: UInt64 = 0
    private var stageTimer: DispatchWorkItem?, writeTimer: DispatchWorkItem?
    private var linkReady = false
    private static let maxRetries = 5

    /// Retrieve a random owner-provisioned 32-byte pairing key from secure storage.
    /// A missing key throws. Never use a default or derive it from a MAC address.
    public init(loadPairingKey: @escaping () throws -> Data) {
        self.loadPairingKey = loadPairingKey
        super.init(); central = CBCentralManager(delegate: self, queue: .main)
    }
    deinit { stageTimer?.cancel(); writeTimer?.cancel() }
    public var writable: Bool { state == .verified && linkReady && outstanding == nil && pendingAuth == nil && peer?.state == .connected && dataWrite != nil }
    private func assertMain() { dispatchPrecondition(condition: .onQueue(.main)) }
    private func transition(_ next: LinkState) {
        guard state != next else { return }; state = next; onState?(next)
    }
    private func setLink(_ ready: Bool) {
        guard linkReady != ready else { return }; linkReady = ready; onLink?(ready)
    }
    /// Invoke only from a visible owner-confirmed selection/pairing flow. The
    /// specified CoreBluetooth UUID is the locally selected accessory, not its proof of identity.
    public func start(ownerConfirmedPeripheral identifier: UUID) {
        assertMain(); target = identifier; attempt = 0
        // Never allow old callbacks or writes to bleed into a different connection.
        if peer != nil { tearDown(reconnect: true) } else { invalidate(); transition(.stopped); launch() }
    }
    public func stop() { assertMain(); target = nil; tearDown(reconnect: false) }
    public func resetConnection() { assertMain(); fault("Protocol watchdog: resetting authenticated link.") }
    @discardableResult public func send(_ packet: Data) -> Bool {
        assertMain()
        guard writable, let peer = peer, let characteristic = dataWrite,
              (try? DexPacket.unpack(packet)) != nil,
              packet.count <= peer.maximumWriteValueLength(for: .withResponse),
              packet.count <= peer.maximumWriteValueLength(for: .withoutResponse) else { return false }
        // No fragmentation: max 54-byte packet must fit the ATT value in one write.
        write(packet, characteristic: characteristic); return true
    }
    private func invalidate() {
        epoch &+= 1; stageTimer?.cancel(); stageTimer = nil; writeTimer?.cancel(); writeTimer = nil
        central?.stopScan(); handshake = nil; pendingAuth = nil; outstanding = nil
        dataWrite = nil; dataNotify = nil; authChar = nil; setLink(false)
    }
    private func timeout(_ seconds: TimeInterval, _ body: @escaping () -> Void) {
        stageTimer?.cancel(); let e = epoch
        let item = DispatchWorkItem { [weak self] in guard let self = self, self.epoch == e else { return }; body() }
        stageTimer = item; DispatchQueue.main.asyncAfter(deadline: .now()+seconds, execute:item)
    }
    private func launch() {
        guard let id = target else { transition(.stopped); return }
        guard central.state == .poweredOn else { transition(.stopped); return }
        if let match = central.retrievePeripherals(withIdentifiers:[id]).first(where:{$0.identifier == id}) {
            connect(match); return
        }
        transition(.scanning)
        central.scanForPeripherals(withServices:[DexGATT.service], options:[CBCentralManagerScanOptionAllowDuplicatesKey:false])
        timeout(12) { [weak self] in self?.fault("Custom DexOS service not found.") }
    }
    private func connect(_ device: CBPeripheral) {
        guard target == device.identifier else { return }
        central.stopScan(); peer = device; peer?.delegate = self; transition(.connecting)
        if device.state == .connected {
            discover(device)
        } else {
            central.connect(device, options:nil)
            timeout(12) { [weak self] in self?.fault("Accessory connection timed out.") }
        }
    }
    private func discover(_ device: CBPeripheral) {
        transition(.discovering); device.discoverServices([DexGATT.service])
        timeout(10) { [weak self] in self?.fault("Custom service discovery timed out.") }
    }
    private func tearDown(reconnect: Bool) {
        invalidate()
        guard let device = peer else {
            if reconnect { retry() } else { transition(.stopped) }; return
        }
        if device.state == .disconnected {
            device.delegate = nil; peer = nil
            if reconnect { retry() } else { transition(.stopped) }; return
        }
        transition(.disconnecting); central.cancelPeripheralConnection(device)
        // Do not reconnect on a timer if disconnect completion was never reported.
        timeout(5) { [weak self] in
            guard let self = self else { return }
            self.target = nil; self.onFault?("Disconnect not confirmed; manually reopen bridge.")
            // Retain peer until actual disconnect; a subsequent explicit Start tears it down again.
            self.transition(.stopped)
        }
    }
    private func fault(_ message: String) {
        onFault?(message); tearDown(reconnect: target != nil)
    }
    private func retry() {
        guard target != nil, central.state == .poweredOn else { transition(.stopped); return }
        guard attempt < Self.maxRetries else { target = nil; transition(.stopped); onFault?("Reconnect limit reached; select accessory again."); return }
        let delay = TimeInterval(1 << attempt); attempt += 1; transition(.retrying)
        timeout(min(delay, 8)) { [weak self] in self?.launch() }
    }
    public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        assertMain()
        if central.state != .poweredOn {
            invalidate(); peer?.delegate = nil; peer = nil; transition(.stopped)
            return
        }
        if target != nil && peer == nil && state == .stopped { attempt = 0; launch() }
    }
    public func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String:Any], rssi RSSI:NSNumber) {
        guard state == .scanning, target == peripheral.identifier else { return }; connect(peripheral)
    }
    public func centralManager(_ central: CBCentralManager, didConnect peripheral:CBPeripheral) {
        guard peer === peripheral else { return }
        guard state == .connecting, target == peripheral.identifier else { central.cancelPeripheralConnection(peripheral); return }
        discover(peripheral)
    }
    public func centralManager(_ central:CBCentralManager,didFailToConnect peripheral:CBPeripheral,error:Error?) {
        guard peer === peripheral else { return }; invalidate(); peripheral.delegate = nil; peer = nil; retry()
    }
    public func centralManager(_ central:CBCentralManager,didDisconnectPeripheral peripheral:CBPeripheral,error:Error?) {
        guard peer === peripheral else { return }; invalidate(); peripheral.delegate = nil; peer = nil; retry()
    }
    public func peripheral(_ peripheral:CBPeripheral,didDiscoverServices error:Error?) {
        guard peer === peripheral, state == .discovering else { return }
        guard error == nil, let services = peripheral.services,
              services.filter({$0.uuid == DexGATT.service}).count == 1,
              let service = services.first(where:{$0.uuid == DexGATT.service}) else { fault("Custom DexOS GATT service absent."); return }
        peripheral.discoverCharacteristics([DexGATT.phoneToWatch,DexGATT.watchToPhone,DexGATT.auth], for:service)
    }
    public func peripheral(_ peripheral:CBPeripheral,didDiscoverCharacteristicsFor service:CBService,error:Error?) {
        guard peer === peripheral, state == .discovering, service.uuid == DexGATT.service else { return }
        guard error == nil, let all = service.characteristics,
              all.filter({$0.uuid == DexGATT.phoneToWatch}).count == 1,
              all.filter({$0.uuid == DexGATT.watchToPhone}).count == 1,
              all.filter({$0.uuid == DexGATT.auth}).count == 1,
              let wr = all.first(where:{$0.uuid == DexGATT.phoneToWatch}), wr.properties.contains(.write),
              let nt = all.first(where:{$0.uuid == DexGATT.watchToPhone}), nt.properties.contains(.notify),
              let auth = all.first(where:{$0.uuid == DexGATT.auth}), auth.properties.contains(.write), auth.properties.contains(.notify),
              peripheral.maximumWriteValueLength(for:.withResponse) >= DexPacket.maxUsedLength,
              // .withResponse may permit prepared long writes; the no-response limit
              // gives a conservative bound on a single characteristic-value ATT payload.
              peripheral.maximumWriteValueLength(for:.withoutResponse) >= DexPacket.maxUsedLength else {
            fault("Incompatible DexOS characteristics or ATT payload below 54 bytes."); return
        }
        dataWrite = wr; dataNotify = nt; authChar = auth; transition(.subscribing)
        peripheral.setNotifyValue(true,for:nt); peripheral.setNotifyValue(true,for:auth)
        timeout(10) { [weak self] in self?.fault("DexOS subscriptions not confirmed.") }
    }
    public func peripheral(_ peripheral:CBPeripheral,didUpdateNotificationStateFor characteristic:CBCharacteristic,error:Error?) {
        guard peer === peripheral, characteristic === authChar || characteristic === dataNotify else { return }
        guard error == nil, characteristic.isNotifying else { fault("Notification subscription lost."); return }
        guard state == .subscribing, authChar?.isNotifying == true, dataNotify?.isNotifying == true else { return }
        do {
            let h = try DexAuthHandshake(keyPairingData:loadPairingKey()); handshake = h
            pendingAuth = try h.start(); transition(.authenticating)
            timeout(10) { [weak self] in self?.fault("Mutual authentication timed out.") }
            pumpAuth()
        } catch { target = nil; fault("Pairing key missing or authentication initialization failed.") }
    }
    private func write(_ data:Data,characteristic:CBCharacteristic) {
        guard let peripheral = peer else { return }; outstanding = characteristic.uuid
        writeSerial &+= 1; let e = epoch, serial = writeSerial
        writeTimer?.cancel(); let item = DispatchWorkItem { [weak self] in
            guard let self = self, self.epoch == e, self.writeSerial == serial, self.outstanding != nil else { return }; self.fault("ATT write acknowledgement timed out.")
        }
        writeTimer = item; DispatchQueue.main.asyncAfter(deadline:.now()+2,execute:item)
        peripheral.writeValue(data,for:characteristic,type:.withResponse)
    }
    private func pumpAuth() {
        guard state == .authenticating, outstanding == nil, let auth = authChar else { return }
        if let p = pendingAuth {
            pendingAuth = nil; write(p,characteristic:auth); return
        }
        // Peer proof ACK must have validated AND all preceding writes acknowledged.
        guard handshake?.authenticated == true, auth.isNotifying, dataNotify?.isNotifying == true else { return }
        stageTimer?.cancel(); stageTimer = nil; attempt = 0; transition(.verified); setLink(true); onReady?()
    }
    public func peripheral(_ peripheral:CBPeripheral,didWriteValueFor characteristic:CBCharacteristic,error:Error?) {
        guard peer === peripheral, outstanding == characteristic.uuid,
              characteristic === authChar || characteristic === dataWrite else { return }
        outstanding = nil; writeTimer?.cancel(); writeTimer = nil
        guard error == nil else { fault("ATT write rejected.");return }
        if characteristic === authChar { pumpAuth() }
        else if state == .verified { onReady?() }
    }
    public func peripheral(_ peripheral:CBPeripheral,didUpdateValueFor characteristic:CBCharacteristic,error:Error?) {
        guard peer === peripheral else { return }
        if characteristic === authChar && state == .authenticating {
            guard error == nil, let raw = characteristic.value, let h = handshake else { fault("Auth notification failed.");return }
            do {
                let next = try h.receive(raw)
                guard pendingAuth == nil else { throw DexAuthHandshake.Failure.sequence }
                pendingAuth = next; pumpAuth()
            } catch { target = nil; fault("Accessory authentication failed; no data exchanged.") }
        } else if characteristic === dataNotify && state == .verified && linkReady {
            guard error == nil, let raw = characteristic.value else { fault("Data notification failed.");return }
            onData?(raw)
        }
        // Any data notification before authentication is ignored, never passed to speech provider.
    }
}
#endif
