#!/usr/bin/env python3
"""Harden original existing R6/R7 read-only DaGPT capability query in generated GPL wrapper.
No SDK binary edit, setters, audio payload subscription, or transfer."""
from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
anchor='public class MYScanPlugin: NSObject {'
assert s.count(anchor)==1 and 'dexGPTPending' not in s
s=s.replace(anchor,anchor+'''
    // DexGPT request state is main-queue only. Each request is unique.
    private var dexGPTPending: UUID? = nil
    private var dexGPTCompletion: FlutterResult? = nil
    private var dexGPTBlockedEpoch: Int? = nil
    private func dexGPTMatches(_ expected: String) -> Bool {
        return self.dexVerified && self.dexCurrentMatches() && self.dexMac == expected && self.bluetoothState == .poweredOn && self.deviceState == .connected && self.hardWareType.rawValue == 6 &&
            !expected.isEmpty && self.myDiscovery.mac == expected &&
            self.myDiscovery.localName?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "P114" &&
            CRPSmartBandSDK.sharedInstance.currentCRPDiscovery?.mac == expected
    }
    private func dexGPTFinish(_ ticket: UUID, _ data: [String: Any]) {
        guard self.dexGPTPending == ticket else { return }
        let completion = self.dexGPTCompletion
        self.dexGPTPending = nil
        self.dexGPTCompletion = nil
        completion?(data)
    }
    private func dexGPTLinkChanged(_ state: CRPState) {
        // Non-connected transition revokes the outstanding lease. Never replay it.
        guard state != .connected else { return }
        if let ticket = self.dexGPTPending { self.dexGPTFinish(ticket, ["state":"stale"]) }
        self.dexGPTBlockedEpoch = nil
    }
''',1)
start=s.index('        case "dexReadAi":');end=s.index('        case "',start+15)
s=s[:start]+'''        case "dexReadAi":
            let expected = receivedDic["address"] as? String ?? ""
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.dexGPTMatches(expected) else { result(["state":"stale"]); return }
                let epoch = self.dexEpoch
                guard self.dexGPTPending == nil, self.dexGPTBlockedEpoch != epoch else { result(["state":"blocked"]); return }
                let ticket = UUID()
                self.dexGPTPending = ticket
                self.dexGPTCompletion = result
                DispatchQueue.main.asyncAfter(deadline: .now()+8) { [weak self] in
                    guard let self = self, self.dexGPTPending == ticket else { return }
                    self.dexGPTBlockedEpoch = epoch
                    self.dexGPTFinish(ticket, ["state":"timeout"])
                }
                CRPSmartBandSDK.sharedInstance.getGPTSupportType { [weak self] type, stream, error in
                    DispatchQueue.main.async { [weak self] in
                        guard let self = self, self.dexGPTPending == ticket else { return }
                        guard self.dexEpoch == epoch, self.dexGPTMatches(expected) else { self.dexGPTFinish(ticket, ["state":"stale"]); return }
                        self.dexGPTFinish(ticket, ["state":"response", "type":type.rawValue, "stream":stream, "error":error.rawValue])
                    }
                }
            }
'''+s[end:]
anchor='    public func didState(_ state: CRPState) {\n        if state == .disconnected || state == .unbind || state == .disconnecting { self.dexVerified = false; self.dexEpoch += 1 }\n        self.deviceState = state'
assert s.count(anchor)==1
s=s.replace(anchor,anchor+'\n        DispatchQueue.main.async { [weak self] in self?.dexGPTLinkChanged(state) }',1)
assert s.count('getGPTSupportType {')==1
for name in ['setGPTState','setGPTAnswer','setGPTQuestion','setGPTStreamAnswer','startGPTScreen','setupGPTScreenContent','setGPTPreImage']:
    assert name+'(' not in s, name
p.write_text(s)
