from pathlib import Path
import sys
p=Path(sys.argv[1]); src=Path(sys.argv[2]); s=p.read_text()
a='public class MYScanPlugin: NSObject {'
assert s.count(a)==1
s=s.replace(a,a+'''
    private var dexTalk: P114TalkProbe?
    private var dexTalkAddress: String?
    @MainActor private func dexSelected(_ address: String) -> Bool {
        return !address.isEmpty && self.bluetoothState == .poweredOn && self.deviceState == .connected && self.hardWareType.rawValue == 6 && self.myDiscovery?.mac == address && self.myDiscovery?.localName?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "P114" && CRPSmartBandSDK.sharedInstance.currentCRPDiscovery?.mac == address
    }
    @MainActor private func dexTalkFor(_ address: String) -> P114TalkProbe? {
        guard dexSelected(address) else { dexTalk?.cancel(); return nil }
        if dexTalkAddress != address || dexTalk == nil {
            dexTalk?.dispose(); dexTalkAddress = address
            dexTalk = P114TalkProbe(selectedP114Connected: { [weak self] in self?.dexSelected(address) == true }, show: { _ in })
        }
        return dexTalk
    }
''',1)
a='        case "queryDeviceOtaStatus":';assert s.count(a)==1
s=s.replace(a,'''        case "dexTalkCancel":
            Task { @MainActor in self.dexTalk?.cancel(); result(true) }
        case "dexTalkMic", "dexTalkCandidates", "dexTalkEnroll", "dexTalkArm", "dexTalkEvent", "dexTalkStatus":
            let args = receivedDic
            Task { @MainActor in
                guard let address = args["address"] as? String, let talk = self.dexTalkFor(address) else {
                    result(FlutterError(code: "P114_IDENTITY", message: "P114 non confermato", details: nil)); return
                }
                do {
                    switch call.method {
                    case "dexTalkMic": talk.requestMic { result($0) }
                    case "dexTalkCandidates": result(try talk.candidates())
                    case "dexTalkEnroll": result(try await talk.enroll(uid: args["uid"] as? String ?? ""))
                    case "dexTalkArm":
                        talk.arm(confirmedHFPInputUID: args["inputUID"] as? String ?? "", confirmedHFPOutputUID: args["outputUID"] as? String ?? "")
                        result(talk.isArmedOrActive)
                    case "dexTalkEvent":
                        if args["find"] as? Bool == true { talk.watchFindPhone() } else { talk.watchFindPhoneComplete() }
                        result(true)
                    default: result(["text": talk.statusText, "active": talk.isArmedOrActive])
                    }
                } catch { talk.cancel(); result(FlutterError(code: "HFP", message: "Audio P114 non disponibile", details: nil)) }
            }
'''+a,1)
p.write_text(s+'\n'+src.read_text())
