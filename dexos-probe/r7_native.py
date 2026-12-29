#!/usr/bin/env python3
"""Add original read-only import to generated R6 GPL wrapper; remove firmware start/abort paths.
No vendor framework modification, no SDK execution or transfer."""
import pathlib,re,sys
p=pathlib.Path(sys.argv[1]);s=p.read_text();helper=pathlib.Path(__file__).with_name('r7_picker.swift.txt').read_text()
assert s.count('public class MYScanPlugin: NSObject {')==1
assert s.count('        case "dexFindP114":')==1, 'Expected R6 generated wrapper'
assert s.count('import Foundation')==1
# Exact source pin handled by pubspec. Replace entire firmware dispatch cases in this generated diagnostic.
for method in ('startOTA','abortOTA','sifliStartOTA','jieliStartOTA','jieliAbortOTA','enableHsOta'):
    pattern=r'(?ms)^        case "'+method+r'":\n.*?(?=^        case ")'
    s,n=re.subn(pattern,'        case "'+method+'":\n            result(FlutterError(code: "HELD", message: "Firmware update not available in diagnostic", details: nil))\n',s)
    assert n==1,method
# No runtime call to any of the superseded firmware entry points anywhere in public wrapper.
for symbol in ('startUpgradeFromFile','startUpgrede','startGoodixUpgradeFromFile','startHTXOTA','startSiFliOTAFromFile','stopUpgrade','stopHTXOTA'):
    assert not re.search(r'\b'+symbol+r'\s*\(',s),symbol
s=s.replace('import Foundation','import Foundation\nimport UIKit\nimport CryptoKit',1)
s=s.replace('public class MYScanPlugin: NSObject {','public class MYScanPlugin: NSObject {\n    private var dexR7Inspection: NSObject? = nil\n    private var dexR7InspectionTicket: Int? = nil',1)
cases='''        case "dexInspectUfw":
            if #available(iOS 13.4, *), let ticket = receivedDic["ticket"] as? Int, ticket > 0 {
                DispatchQueue.main.async { [weak self] in
                    guard let self = self, self.dexR7Inspection == nil else { result(["state":"invalid"]); return }
                    let inspection = DexR7FileInspection(result: result) { [weak self] in
                        if self?.dexR7InspectionTicket == ticket { self?.dexR7Inspection = nil; self?.dexR7InspectionTicket = nil }
                    }
                    self.dexR7InspectionTicket = ticket; self.dexR7Inspection = inspection; inspection.show()
                }
            } else { result(["state":"invalid"]) }
        case "dexCancelUfwInspection":
            if #available(iOS 13.4, *), let ticket = receivedDic["ticket"] as? Int {
                DispatchQueue.main.async { [weak self] in
                    if self?.dexR7InspectionTicket == ticket { (self?.dexR7Inspection as? DexR7FileInspection)?.cancel() }; result(true)
                }
            } else { result(false) }
'''
s=s.replace('        case "dexFindP114":',cases+'        case "dexFindP114":',1)
p.write_text(s+'\n'+helper+'\n')
