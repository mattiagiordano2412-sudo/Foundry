import Foundation
import CoreBluetooth
import UIKit
import Speech

/// Retain one instance per physical consent. All calls and BLE delegates on main.
public final class Dex3Phone: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    private enum Phase { case fresh, awaitingRadio, connecting, services, chars, subscribe, live, closed }
    private var phase = Phase.fresh
    private var central: CBCentralManager?
    private var watch: CBPeripheral?
    private var selected: UUID?
    private var service: CBService?
    private var rx: CBCharacteristic?, tx: CBCharacteristic?
    private var timer: Timer?
    private var qualifiedLimit = 92
    private var pipe: Dex3Pipe?
    private var turn: DexWatchTurn?
    private let uuid = CBUUID(string: Dex3Session.serviceUUID)
    private let rxID = CBUUID(string: Dex3Session.rxUUID)
    private let txID = CBUUID(string: Dex3Session.txUUID)
    private var now: UInt32 { UInt32(truncatingIfNeeded: DispatchTime.now().uptimeNanoseconds / 1000000) }
    private var foreground: Bool {
        UIApplication.shared.applicationState == .active && !UIScreen.main.isCaptured &&
        SFSpeechRecognizer.authorizationStatus() == .authorized
    }
    public var ready: Bool { phase == .live && pipe?.ready == true }
    public var onClosed: (() -> Void)?
    public static func authorizeSpeech(_ completion: @escaping (Bool) -> Void) { DexSpeech.authorize(completion) }

    // Supply only freshly acquired bytes from the local private visual provider.
    private func begin(selectedPeer: UUID, ownerConfirmed: Bool, visualSecret: inout Data,
                      engine: DexAnswerEngine) throws {
        dispatchPrecondition(condition: .onQueue(.main))
        defer {
            visualSecret.resetBytes(in: visualSecret.startIndex..<visualSecret.endIndex)
            visualSecret.removeAll()
        }
        guard phase == .fresh, ownerConfirmed, foreground else { stop(); throw Dex3Session.ProtocolError.rejected }
        do { pipe = try Dex3Pipe(&visualSecret, now: now) } catch { stop(); throw error }
        try startSelectedPeer(selectedPeer, engine: engine)
    }

    // Typed route receives the one already-created session, not a second key.
    // It is internal and only reachable through the qualification-gated enrollment.
    func beginTyped(selectedPeer: UUID, ownerConfirmed: Bool, session: Dex3Session,
                    engine: DexAnswerEngine) throws {
        dispatchPrecondition(condition: .onQueue(.main))
        guard phase == .fresh, ownerConfirmed, foreground, DexTypedEnrollment.transportQualified else {
            session.close(); stop(); throw Dex3Session.ProtocolError.rejected
        }
        do { pipe = try Dex3Pipe(session: session, now: now) } catch { stop(); throw error }
        try startSelectedPeer(selectedPeer, engine: engine)
    }

    private func startSelectedPeer(_ selectedPeer: UUID, engine: DexAnswerEngine) throws {
        guard phase == .fresh, foreground, pipe != nil else { stop(); throw Dex3Session.ProtocolError.rejected }
        selected = selectedPeer
        turn = DexWatchTurn(engine)
        turn?.revoke = { [weak self] in self?.stop() }
        turn?.authorized = { [weak self] in
            guard let s = self else { return false }
            return s.foreground && s.ready && s.watch?.state == .connected && s.pipe?.tick(s.now) == true
        }
        turn?.onReply = { [weak self] in self?.pump() }
        for name in [UIApplication.willResignActiveNotification, UIApplication.didEnterBackgroundNotification,
                     UIScreen.capturedDidChangeNotification, UIApplication.userDidTakeScreenshotNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(interrupted(_:)), name: name, object: nil)
        }
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let s = self else { return }
            if !s.foreground || s.pipe?.tick(s.now) != true { s.stop() }
        }
        timer = t
        RunLoop.main.add(t, forMode: .common)
        phase = .awaitingRadio
        central = CBCentralManager(delegate: self, queue: .main)
    }
    @objc private func interrupted(_ notification: Notification) { stop() }
    public func stop() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard phase != .closed else { return }
        phase = .closed
        NotificationCenter.default.removeObserver(self)
        timer?.invalidate(); timer = nil
        pipe?.close(); pipe = nil
        turn?.close(); turn = nil
        watch?.delegate = nil
        central?.delegate = nil
        if let p = watch { central?.cancelPeripheralConnection(p) }
        central = nil; watch = nil; rx = nil; tx = nil; service = nil; selected = nil
        let done = onClosed; onClosed = nil; done?()
    }
    deinit { onClosed = nil; stop() }
    public func centralManagerDidUpdateState(_ manager: CBCentralManager) {
        guard manager === central, phase == .awaitingRadio, manager.state == .poweredOn, let id = selected,
              foreground else { stop(); return }
        let peers = manager.retrievePeripherals(withIdentifiers: [id])
        guard peers.count == 1, let p = peers.first, p.identifier == id, p.delegate == nil,
              p.state == .disconnected else { stop(); return }
        watch = p; phase = .connecting; manager.connect(p)
    }
    public func centralManager(_ manager: CBCentralManager, didConnect p: CBPeripheral) {
        guard manager === central, watch === p, phase == .connecting else { stop(); return }
        phase = .services; p.delegate = self; p.discoverServices([uuid])
    }
    public func centralManager(_ manager: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) { stop() }
    public func centralManager(_ manager: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) { stop() }
    public func peripheral(_ p: CBPeripheral, didModifyServices invalidatedServices: [CBService]) { stop() }
    public func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        guard p === watch, phase == .services, error == nil,
              let list = p.services?.filter({ $0.uuid == uuid }), list.count == 1, let s = list.first,
              s.isPrimary else { stop(); return }
        service = s; phase = .chars; p.discoverCharacteristics(nil, for: s)
    }
    private func measured(_ p: CBPeripheral) -> Int {
        min(p.maximumWriteValueLength(for: .withResponse), p.maximumWriteValueLength(for: .withoutResponse))
    }
    private func fits(_ p: CBPeripheral) -> Bool {
        measured(p) >= (pipe?.limit ?? 92)
    }
    public func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        guard p === watch, phase == .chars, s === service, error == nil, fits(p),
              let list = s.characteristics, list.count == 2,
              let r = list.first(where: { $0.uuid == rxID }), r.properties.contains(.write),
              let t = list.first(where: { $0.uuid == txID }), t.properties.contains(.notify), !t.isNotifying
              else { stop(); return }
        rx = r; tx = t; phase = .subscribe; p.setNotifyValue(true, for: t)
    }
    public func peripheral(_ p: CBPeripheral, didUpdateNotificationStateFor c: CBCharacteristic, error: Error?) {
        guard phase == .subscribe, p === watch, c === tx, c.isNotifying, error == nil else { stop(); return }
        do { try pipe?.configure(min(qualifiedLimit, measured(p))) }
        catch { stop(); return }
        phase = .live; route(.subscribed)
    }
    public func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        guard p === watch, c === tx, error == nil, let data = c.value else { stop(); return }
        route(.notified(data))
    }
    public func peripheral(_ p: CBPeripheral, didWriteValueFor c: CBCharacteristic, error: Error?) {
        guard p === watch, c === rx, error == nil else { stop(); return }
        route(.written); pump()
    }
    private func pump() {
        guard let channel = pipe, channel.free else { return }
        do { if let input = try turn?.next(limit: channel.limit) { route(input) } } catch { stop() }
    }
    private func route(_ event: Dex3Pipe.Input) {
        guard phase == .live, foreground, let p = watch, p.state == .connected, fits(p),
              let r = rx, tx?.isNotifying == true, let channel = pipe else { stop(); return }
        do {
            switch try channel.handle(event, now: now) {
            case .write(let b): p.writeValue(b, for: r, type: .withResponse)
            case .batch(let b): turn?.inputBatch(b)
            case .packet(let b): turn?.input(b)
            case .none: break
            }
        } catch { stop() }
    }
}

import AVFoundation
import CDexVoice

extension Dex3Phone {
    // Call once on main from the live AVFoundation metadata delegate, after
    // owner approval. Stop camera delivery immediately. No image or text UI.
    public func consumeVisual(selectedPeer: UUID, ownerConfirmed: Bool,
                              objects: [AVMetadataObject], engine: DexAnswerEngine,
                              qualifiedR29ValueBytes: Int? = nil) throws {
        dispatchPrecondition(condition: .onQueue(.main))
        guard phase == .fresh, foreground, ownerConfirmed, objects.count == 1,
              let symbol = objects.first as? AVMetadataMachineReadableCodeObject,
              symbol.type == .qr, let value = symbol.stringValue, value.utf8.count == 69 else {
            stop(); throw Dex3Session.ProtocolError.rejected
        }
        var raw = Data(value.utf8)
        var secret = Data(count: 32)
        defer {
            raw.resetBytes(in: raw.startIndex..<raw.endIndex)
            secret.resetBytes(in: secret.startIndex..<secret.endIndex)
        }
        let ok = raw.withUnsafeBytes { source in
            secret.withUnsafeMutableBytes { dest in
                dx_visual(source.bindMemory(to: UInt8.self).baseAddress, source.count, dest.bindMemory(to: UInt8.self).baseAddress)
            }
        }
        guard ok else { stop(); throw Dex3Session.ProtocolError.rejected }
        // Only an explicitly qualified R29 peer and measured bidirectional
        // characteristic value size can opt in. The handshake does not negotiate.
        qualifiedLimit = qualifiedR29ValueBytes ?? 92
        guard qualifiedLimit >= 92 else { stop(); throw Dex3Session.ProtocolError.rejected }
        try begin(selectedPeer: selectedPeer, ownerConfirmed: true, visualSecret: &secret, engine: engine)
    }
}
