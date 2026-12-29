#!/usr/bin/env python3
"""Original add-on to exact R8 generated GPL wrapper. No download, no transfer."""
from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text();anchor='    private var dexGPTPending: UUID? = nil'
assert s.count(anchor)==1 and 'dexReleasePending' not in s
s=s.replace(anchor,'''    // Explicit, one-shot OEM release metadata query; main queue only.
    private var dexReleasePending: UUID? = nil
    private var dexReleaseQueryStarted = false
    private var dexReleaseFinish: FlutterResult? = nil
    private var dexReleaseBlockedEpoch: Int? = nil
    private func dexFinishRelease(_ ticket: UUID, _ data: [String: Any]) {
        guard self.dexReleasePending == ticket else { return }
        let callback = self.dexReleaseFinish
        self.dexReleasePending = nil
        self.dexReleaseQueryStarted = false
        self.dexReleaseFinish = nil
        callback?(data)
    }
    private func dexReleaseIdentity(_ expected: String, _ epoch: Int) -> Bool {
        return self.dexEpoch == epoch && self.dexGPTMatches(expected) && self.deviceCurrentVersion == "MOY-7114-2.0.4"
    }
    private func dexSafeReleaseString(_ raw: String?) -> String {
        guard let raw = raw, raw.count <= 80,
              raw.range(of: "^[A-Za-z0-9_.+ -]+$", options: .regularExpression) != nil else { return "" }
        return raw
    }
'''+anchor,1)
start=s.index('        case "dexReadAi":')
s=s[:start]+'''        case "dexReadOEMRelease":
            // Caller must have confirmed the per-request MAC-to-OEM disclosure.
            let expected = receivedDic["address"] as? String ?? ""
            let consent = receivedDic["consent"] as? Bool ?? false
            DispatchQueue.main.async { [weak self] in
                guard consent else { result(["state":"consentRequired"]); return }
                guard let self = self else { result(["state":"stale"]); return }
                let epoch = self.dexEpoch
                guard self.dexReleaseIdentity(expected, epoch) else { result(["state":"stale"]); return }
                guard self.dexReleasePending == nil, self.dexGPTPending == nil,
                      self.dexReleaseBlockedEpoch != epoch, self.dexGPTBlockedEpoch != epoch else { result(["state":"blocked"]); return }
                let ticket = UUID()
                self.dexReleasePending = ticket
                self.dexReleaseQueryStarted = false
                self.dexReleaseFinish = result
                DispatchQueue.main.asyncAfter(deadline: .now()+15) { [weak self] in
                    guard let self = self, self.dexReleasePending == ticket else { return }
                    self.dexReleaseBlockedEpoch = epoch
                    self.dexFinishRelease(ticket, ["state":"timeout"])
                }
                // Fresh, successful firmware query from this exact verified P114 first.
                CRPSmartBandSDK.sharedInstance.getSoftver { [weak self] version, error in
                    DispatchQueue.main.async { [weak self] in
                        guard let self = self, self.dexReleasePending == ticket, !self.dexReleaseQueryStarted else { return }
                        guard self.dexReleaseIdentity(expected, epoch) else { self.dexFinishRelease(ticket, ["state":"stale"]); return }
                        guard error.rawValue == 0, version == "MOY-7114-2.0.4", let mac = self.dexMac, mac == expected else {
                            self.dexFinishRelease(ticket, ["state":"firmwareUnconfirmed", "error":error.rawValue]); return
                        }
                        self.dexReleaseQueryStarted = true
                        // Official SDK query only; no file API, no raw URL/address returned.
                        CRPSmartBandSDK.sharedInstance.checkLatest(version, mac) { [weak self] info, tp, error in
                            DispatchQueue.main.async { [weak self] in
                                guard let self = self, self.dexReleasePending == ticket else { return }
                                guard self.dexReleaseIdentity(expected, epoch) else { self.dexFinishRelease(ticket, ["state":"stale"]); return }
                                guard error.rawValue == 0 else { self.dexFinishRelease(ticket, ["state":"sdkError", "error":error.rawValue]); return }
                                guard let info = info else { self.dexFinishRelease(ticket, ["state":"noReleaseReturned", "error":0, "tpMetadataPresent":tp != nil]); return }
                                let rawMD5 = info.md5 ?? ""
                                let md5 = rawMD5.range(of:"^[a-fA-F0-9]{32}$",options:.regularExpression) == nil ? "" : rawMD5.lowercased()
                                self.dexFinishRelease(ticket, ["state":"releaseReturned", "error":0,
                                    "type":info.type.rawValue, "mcu":info.mcu,
                                    "version":self.dexSafeReleaseString(info.version), "uiVersion":self.dexSafeReleaseString(info.uiVersion), "md5":md5,
                                    "packageURLPresent":!(info.fileUrl ?? "").isEmpty,
                                    "releaseNotesPresent":!(info.log ?? "").isEmpty || !(info.logEN ?? "").isEmpty,
                                    "tpMetadataPresent":tp != nil])
                            }
                        }
                    }
                }
            }
'''+s[start:]
anchor='        if let ticket = self.dexGPTPending { self.dexGPTFinish(ticket, ["state":"stale"]) }'
assert s.count(anchor)==1
s=s.replace(anchor,anchor+'\n        if let ticket = self.dexReleasePending { self.dexFinishRelease(ticket, ["state":"stale"]) }\n        self.dexReleaseBlockedEpoch = nil',1)
# The original Flutter update check loses errors and lacks explicit consent. Hold that entry point in this diagnostic.
start=s.index('        case "checkFirmwareVersion":');end=s.index('        case "',start+15)
s=s[:start]+'''        case "checkFirmwareVersion":
            result(FlutterError(code: "HELD", message: "Use the explicit OEM metadata consent action", details: nil))
'''+s[end:]
# Avoid overlap of the two new native diagnostics, even if caller misbehaves.
anchor='guard self.dexGPTPending == nil, self.dexGPTBlockedEpoch != epoch else'
assert s.count(anchor)==1;s=s.replace(anchor,'guard self.dexGPTPending == nil, self.dexReleasePending == nil, self.dexGPTBlockedEpoch != epoch, self.dexReleaseBlockedEpoch != epoch else',1)
p.write_text(s)
