import Foundation
import Security
import CoreBluetooth
import DexLinkBluetooth
import Combine

enum PairingStore {
    enum Failure: Error { case invalidKey, keychain(OSStatus), missing }
    private static let service = "org.dexos.prototype.bridge.pair"
    private static func query(_ identifier: UUID) -> [String:Any] {
        [kSecClass as String:kSecClassGenericPassword,
         kSecAttrService as String:service, kSecAttrAccount as String:identifier.uuidString]
    }
    static func parse(_ hex: String) throws -> Data {
        guard hex.utf8.count == 64, hex.utf8.allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }) else { throw Failure.invalidKey }
        var result = Data(); var i = hex.startIndex
        while i < hex.endIndex {
            let end = hex.index(i, offsetBy:2)
            guard let byte = UInt8(hex[i..<end], radix:16) else { throw Failure.invalidKey }
            result.append(byte); i = end
        }
        guard result.count == 32, Set(result).count > 1, result != Data((0..<32).map(UInt8.init)) else { throw Failure.invalidKey }
        return result
    }
    static func save(_ key: Data, for id: UUID) throws {
        guard key.count == 32 else { throw Failure.invalidKey }
        let q = query(id)
        let updated = SecItemUpdate(q as CFDictionary,[kSecValueData as String:key] as CFDictionary)
        if updated == errSecSuccess { return }
        guard updated == errSecItemNotFound else { throw Failure.keychain(updated) }
        var item = q; item[kSecValueData as String] = key
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary,nil)
        guard status == errSecSuccess else { throw Failure.keychain(status) }
    }
    static func load(_ id: UUID) throws -> Data {
        var q = query(id); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let status = SecItemCopyMatching(q as CFDictionary,&item)
        guard status != errSecItemNotFound else { throw Failure.missing }
        guard status == errSecSuccess, let key = item as? Data, key.count == 32 else { throw Failure.keychain(status) }
        return key
    }
    static func delete(_ id: UUID) throws {
        let status = SecItemDelete(query(id) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw Failure.keychain(status) }
    }
}

final class AccessoryScanner: NSObject, ObservableObject, CBCentralManagerDelegate {
    struct Choice: Identifiable {
        let id: UUID, name: String, rssi: Int
    }
    @Published private(set) var choices: [Choice] = []
    @Published private(set) var status = "Pronto"
    private var central: CBCentralManager?
    private var scanRequested = false
    func start() {
        choices = []; scanRequested = true
        if let c = central { update(c) }
        else { central = CBCentralManager(delegate:self, queue:.main) }
    }
    func stop() { scanRequested = false; central?.stopScan(); status = "Ricerca ferma" }
    func centralManagerDidUpdateState(_ central: CBCentralManager) { update(central) }
    private func update(_ c: CBCentralManager) {
        guard scanRequested else { return }
        guard c.state == .poweredOn else { status = "Bluetooth non disponibile (\(c.state.rawValue))"; return }
        status = "Ricerca DexOS"
        c.scanForPeripherals(withServices:[DexGATT.service],options:[CBCentralManagerScanOptionAllowDuplicatesKey:false])
    }
    func centralManager(_ central: CBCentralManager, didDiscover p: CBPeripheral, advertisementData: [String:Any], rssi RSSI: NSNumber) {
        guard scanRequested else { return }
        let item = Choice(id:p.identifier,name:p.name ?? "DexOS",rssi:RSSI.intValue)
        choices.removeAll { $0.id == item.id }; choices.append(item)
    }
}
