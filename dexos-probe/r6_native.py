#!/usr/bin/env python3
"""Patch the pinned public Flutter wrapper only; no framework binary changes."""
import pathlib, sys
p=pathlib.Path(sys.argv[1])
s=p.read_text()
class_anchor='public class MYScanPlugin: NSObject {'
scan_anchor='        case "startScan":'
assert s.count(class_anchor)==1 and s.count(scan_anchor)==1
fields=r'''
    // DexOS R6: own-P114 diagnostics only. System BLE transport is not app readiness.
    private var dexCandidates: [String: CRPDiscovery] = [:]
    private var dexRaw: [String: CBPeripheral] = [:]
    private var dexConflicts = Set<String>()
    private var dexSelected: String? = nil
    private var dexMac: String? = nil
    private var dexVerified = false
    private var dexEpoch = 0
    private var dexFinding = false
    private var dexSystemIDs = Set<String>()
    private var dexLookup: DexSystemLookup? = nil
    private var dexVerifying = false
'''
cases=r'''
        case "dexFindP114":
            self.dexFind(result)
        case "dexConnectP114":
            self.dexConnect(receivedDic["uuid"] as? String, result)
        case "dexReadyP114":
            result(self.dexCurrentMatches())
        case "dexVerifyP114":
            self.dexVerify(result)
        case "dexIsP114Link":
            result(self.dexVerified && self.deviceState == .connected && self.dexCurrentMatches())
        case "dexEndP114Session":
            self.dexEpoch += 1
            self.dexVerified = false
            self.dexSelected = nil
            self.dexMac = nil
            self.autoConnect = false
            // Logical app session only. Never disconnect the system's existing link.
            result(true)
'''
helpers=r'''
// CoreBluetooth lookup uses vendor-exported service constants, not HFP or guessed UUIDs.
private final class DexSystemLookup: NSObject, CBCentralManagerDelegate {
    private var manager: CBCentralManager?
    private var completion: (([CBPeripheral])->Void)?
    func read(_ callback: @escaping ([CBPeripheral])->Void) {
        completion=callback
        manager=CBCentralManager(delegate:self,queue:DispatchQueue.main,options:[CBCentralManagerOptionShowPowerAlertKey:false])
        DispatchQueue.main.asyncAfter(deadline:.now()+2.0) { [weak self] in self?.finish([]) }
    }
    private func finish(_ values:[CBPeripheral]) {
        guard let callback=completion else { return }
        completion=nil
        callback(values)
    }
    func centralManagerDidUpdateState(_ central:CBCentralManager) {
        if central.state == .poweredOn {
            let values=central.retrieveConnectedPeripherals(withServices:[
                CRPBle.wechatServiceUUID, CRPBle.enServiceUUID, CRPBle.ttServiceUUID, CRPBle.mh08ServiceUUID])
            finish(values)
        } else if central.state != .unknown && central.state != .resetting { finish([]) }
    }
}
// DexOS R6 extension within this same public Swift wrapper.
extension MYScanPlugin {
    private func dexName(_ name: String?) -> Bool {
        return name?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "P114"
    }
    private func dexAccept(_ d: CRPDiscovery) {
        guard dexName(d.localName) || dexName(d.remotePeripheral.name),
              let mac = d.mac, !mac.isEmpty else { return }
        let uuid = d.remotePeripheral.identifier.uuidString
        // Reject inconsistent identity rather than overwrite a different SDK address.
        if dexConflicts.contains(uuid) { return }
        if let prior = dexCandidates[uuid], prior.mac != mac {
            dexCandidates.removeValue(forKey: uuid)
            dexConflicts.insert(uuid)
            return
        }
        dexCandidates[uuid] = d
        dexRaw[uuid] = d.remotePeripheral
    }
    private func dexSnapshot() -> [[String: Any]] {
        let sdk = CRPSmartBandSDK.sharedInstance
        if let current = sdk.currentCRPDiscovery, current.remotePeripheral.state == .connected { dexAccept(current) }
        var systemConnected = sdk.connectedPeripherial()
        // Rehydrate from SDK-owned handles, never pass a peripheral object from another manager.
        for id in dexSystemIDs {
            if let uuid=UUID(uuidString:id), let p=sdk.retrievePeripherals(identifier:uuid).first(where: { $0.identifier == uuid }) {
                systemConnected.append(p)
            }
        }
        let connectedIDs = Set(systemConnected.filter { $0.state == .connected }.map { $0.identifier.uuidString }).union(dexSystemIDs)
        for peripheral in systemConnected {
            let uuid = peripheral.identifier.uuidString
            guard dexName(peripheral.name) || dexCandidates[uuid] != nil else { continue }
            dexRaw[uuid] = peripheral
            // Reuse only a previously verified SDK address bound to this exact identifier.
            if !dexConflicts.contains(uuid), dexCandidates[uuid] == nil,
               let saved = UserDefaults.standard.dictionary(forKey: "dex.P114.binding"),
               saved["uuid"] as? String == uuid,
               saved["firmware"] as? String == "MOY-7114-2.0.4",
               let mac = saved["mac"] as? String, !mac.isEmpty,
               let raw = saved["platform"] as? Int,
               let platform = CRPPlatform(rawValue: raw) {
                let d = CRPDiscovery(remotePeripheral: peripheral, mac: mac)
                d.platform = platform
                d.kCABAdvidataLocalName = peripheral.name
                dexAccept(d)
            }
        }
        return dexRaw.keys.sorted().map { uuid in
            let d = dexCandidates[uuid]
            let peripheral = dexRaw[uuid]!
            return ["uuid": uuid, "address": d?.mac ?? "",
                    "platform": d?.platform.rawValue ?? -1,
                    "rssi": d?.RSSI ?? 0,
                    "systemConnected": connectedIDs.contains(uuid) || peripheral.state == .connected,
                    "canAttach": d != nil]
        }
    }
    private func dexFind(_ result: @escaping FlutterResult) {
        guard bluetoothState == .poweredOn, !dexFinding, dexSelected == nil else {
            result(FlutterError(code: "UNAVAILABLE", message: "Bluetooth non disponibile o sessione attiva", details: nil)); return
        }
        dexFinding = true
        dexEpoch += 1
        let epoch = dexEpoch
        dexCandidates.removeAll(); dexRaw.removeAll(); dexConflicts.removeAll(); dexSystemIDs.removeAll()
        _ = dexSnapshot()
        var finished = false
        let finish: () -> Void = { [weak self] in
            guard let self = self, !finished else { return }
            finished = true
            self.dexFinding = false
            guard self.dexEpoch == epoch else {
                result(FlutterError(code: "STALE", message: "Ricerca scaduta", details: nil)); return
            }
            result(self.dexSnapshot())
        }
        let scan: () -> Void = { [weak self] in
          guard let self=self, !finished, self.dexEpoch == epoch else { return }
          CRPSmartBandSDK.sharedInstance.scan(7.0, progressHandler: { [weak self] discoveries in
            DispatchQueue.main.async {
                guard let self = self, !finished, self.dexEpoch == epoch else { return }
                discoveries.forEach { self.dexAccept($0) }
            }
        }, completionHandler: { [weak self] discoveries, _ in
            DispatchQueue.main.async {
                guard let self = self, !finished, self.dexEpoch == epoch else { return }
                discoveries?.forEach { self.dexAccept($0) }
                finish()
            }
        })
        }
        let lookup = DexSystemLookup()
        dexLookup = lookup
        lookup.read { [weak self] peripherals in
            guard let self=self, !finished, self.dexEpoch == epoch else { return }
            for p in peripherals where self.dexName(p.name) {
                let id=p.identifier.uuidString
                self.dexSystemIDs.insert(id)
                // Raw display only until vendor SDK retrieves its own handle.
                if self.dexRaw[id] == nil { self.dexRaw[id] = p }
            }
            _ = self.dexSnapshot()
            self.dexLookup=nil
            scan()
        }
        DispatchQueue.main.asyncAfter(deadline: .now()+11.0) {
            guard !finished else { return }
            CRPSmartBandSDK.sharedInstance.interruptScan()
            finish()
        }
    }
    private func dexConnect(_ uuid: String?, _ result: @escaping FlutterResult) {
        guard bluetoothState == .poweredOn, !dexFinding, dexSelected == nil,
              let uuid = uuid, dexRaw.count == 1, let d = dexCandidates[uuid],
              let mac = d.mac, !mac.isEmpty, d.remotePeripheral.identifier.uuidString == uuid,
              dexName(d.localName) || dexName(d.remotePeripheral.name) else {
            result(FlutterError(code: "UNBOUND", message: "Identità P114 non ancora confermata", details: nil)); return
        }
        let sdk = CRPSmartBandSDK.sharedInstance
        if let current = sdk.currentCRPDiscovery, current.remotePeripheral.state == .connected,
           current.remotePeripheral.identifier.uuidString != uuid {
            result(FlutterError(code: "OTHER_LINK", message: "Altra connessione SDK attiva", details: nil)); return
        }
        dexEpoch += 1; dexSelected = uuid; dexMac = mac; dexVerified = false
        autoConnect = false
        myDiscovery = d
        hardWareType = d.platform
        UserDefaults.standard.setValue(d.platform.rawValue, forKey: "hardWareType")
        // Reuse an existing SDK identity when it matches the selection. Otherwise
        // ask the vendor SDK to establish its application link; never use HFP alone.
        if !dexCurrentMatches() || self.deviceState != .connected { sdk.connet(d) }
        result(true)
    }
    private func dexCurrentMatches() -> Bool {
        guard bluetoothState == .poweredOn, let uuid = dexSelected, let mac = dexMac,
              let current = CRPSmartBandSDK.sharedInstance.currentCRPDiscovery else { return false }
        return current.remotePeripheral.state == .connected &&
          current.remotePeripheral.identifier.uuidString == uuid && current.mac == mac &&
          (dexName(current.localName) || dexName(current.remotePeripheral.name))
    }
    private func dexVerify(_ result: @escaping FlutterResult) {
        guard !dexVerifying, dexCurrentMatches(),
              let uuid = dexSelected, let mac = dexMac else {
            result(["ok": false]); return
        }
        let epoch = dexEpoch
        dexVerifying = true
        var finished = false
        let finish: ([String:Any]) -> Void = { [weak self] value in
            guard !finished else { return }
            finished = true
            self?.dexVerifying = false
            result(value)
        }
        CRPSmartBandSDK.sharedInstance.getSoftver { [weak self] version, error in
            DispatchQueue.main.async {
                guard let self = self, !finished else { return }
                guard epoch == self.dexEpoch, self.dexCurrentMatches(),
                      error.rawValue == 0, version == "MOY-7114-2.0.4",
                      let current = CRPSmartBandSDK.sharedInstance.currentCRPDiscovery else {
                    finish(["ok": false]); return
                }
                // A fresh device query, not cached CoreBluetooth connected state.
                self.dexVerified = true
                self.myDiscovery = current
                self.deviceState = .connected
                self.deviceCurrentVersion = version
                let platform = current.platform.rawValue != 0 ? current.platform.rawValue : self.hardWareType.rawValue
                if let p = CRPPlatform(rawValue: platform) { self.hardWareType = p }
                UserDefaults.standard.setValue(platform, forKey: "hardWareType")
                UserDefaults.standard.set(["uuid": uuid,"mac": mac,"firmware": version,"platform": platform],forKey: "dex.P114.binding")
                finish(["ok": true,"firmware":version,"address":mac,"platform":platform])
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now()+7.0) {
            guard !finished else { return }
            self.dexVerified = false
            finish(["ok": false,"reason":"timeout"])
        }
    }
}
'''
state_anchor='    public func didState(_ state: CRPState) {'
assert s.count(state_anchor)==1
s=s.replace(class_anchor,class_anchor+fields,1).replace(scan_anchor,cases+scan_anchor,1)
s=s.replace(state_anchor,state_anchor+'\n        if state == .disconnected || state == .unbind || state == .disconnecting { self.dexVerified = false; self.dexEpoch += 1 }',1)
p.write_text(s+"\n"+helpers)
