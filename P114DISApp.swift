import SwiftUI
import CoreBluetooth
import Foundation

struct DISCandidate: Identifiable {
    let id: UUID
    let peripheral: CBPeripheral
    var label: String { "P114 · " + String(id.uuidString.suffix(4)) }
}
struct DISValue {
    static func decodeFresh(_ data: Data?) -> String {
        guard let data = data, !data.isEmpty, data.count <= 128,
              let s = String(data:data,encoding:.utf8), !s.isEmpty,
              !s.unicodeScalars.contains(where: { CharacterSet.controlCharacters.contains($0) }) else { return "Risposta non valida o vuota" }
        return "Letto ora: " + s
    }
}
final class DISModel: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published private(set) var rows: [DISCandidate] = []
    @Published private(set) var state = "Pronto. Nessun dispositivo contattato."
    @Published private(set) var report: [String:String] = [:]
    @Published private(set) var busy = false
    @Published var selected: UUID?
    private var central: CBCentralManager?
    private var p: CBPeripheral?
    private var service: CBService?
    private var pending: CBCharacteristic?
    private var index = 0
    private let sid = CBUUID(string:"180A")
    private let ids = ["2A27","2A24","2A26","2A29"]
    private enum Phase { case idle, waitingRadio, scan, connect, services, chars, read, closing }
    private var phase: Phase = .idle
    private var ticket: UInt64 = 0
    private var broad = false
    private func exact(_ name: String?) -> Bool { name?.trimmingCharacters(in:.whitespacesAndNewlines).uppercased() == "P114" }
    private func arm(_ seconds: Double, _ action: @escaping () -> Void) {
        ticket &+= 1; let t = ticket
        DispatchQueue.main.asyncAfter(deadline:.now()+seconds) { [weak self] in
            guard let self = self, self.ticket == t else { return }; action()
        }
    }
    func scan(allowGeneric: Bool) {
        guard phase == .idle else { return }
        report = [:]; rows = []; selected = nil; broad = allowGeneric
        busy = true; phase = .waitingRadio; state = "Attendo Bluetooth…"
        arm(5) { [weak self] in self?.finish("Bluetooth non disponibile") }
        if let c = central { centralManagerDidUpdateState(c) }
        else { central = CBCentralManager(delegate:self,queue:.main,options:[CBCentralManagerOptionShowPowerAlertKey:false]) }
    }
    private func add(_ candidate: CBPeripheral, name: String?) {
        guard exact(name), !rows.contains(where: { $0.id == candidate.identifier }) else { return }
        rows.append(DISCandidate(id:candidate.identifier,peripheral:candidate))
    }
    private func scanDone() {
        central?.stopScan(); ticket &+= 1; phase = .idle; busy = false
        state = rows.isEmpty ? "P114 non rilevato. Puoi provare la ricerca per nome." : "Seleziona il tuo P114. Nessuna connessione avviata."
    }
    func centralManagerDidUpdateState(_ c: CBCentralManager) {
        if phase == .waitingRadio {
            if c.state == .poweredOn {
                phase = .scan; state = "Ricerca P114 (5 secondi)…"
                for peer in c.retrieveConnectedPeripherals(withServices:[sid]) { add(peer,name:peer.name) }
                c.scanForPeripherals(withServices:broad ? nil : [sid],options:[CBCentralManagerScanOptionAllowDuplicatesKey:false])
                arm(5) { [weak self] in self?.scanDone() }
            } else if c.state != .unknown && c.state != .resetting { finish("Bluetooth non disponibile") }
        } else if phase != .idle && c.state != .poweredOn { finish("Bluetooth interrotto") }
    }
    func centralManager(_ c:CBCentralManager,didDiscover peer:CBPeripheral,advertisementData:[String:Any],rssi:NSNumber) {
        guard phase == .scan else { return }
        add(peer,name:(advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peer.name)
    }
    // Called only by the explicit confirmation dialog.
    func confirmRead() {
        guard phase == .idle, let id = selected, let c = central, c.state == .poweredOn,
              let row = rows.first(where: {$0.id == id}) else { return }
        report = Dictionary(uniqueKeysWithValues:ids.map { ($0,"Non letto") }); busy = true
        p = row.peripheral; p?.delegate = self; phase = .connect; index = 0
        state = "Connessione esplicita al P114 selezionato…"
        arm(8) { [weak self] in self?.finish("Timeout connessione") }
        c.connect(row.peripheral,options:nil)
    }
    private func valid(_ peer:CBPeripheral) -> Bool { p === peer && selected == peer.identifier && peer.state == .connected }
    func centralManager(_ c:CBCentralManager,didConnect peer:CBPeripheral) {
        guard phase == .connect, p === peer else {
            if phase == .closing && p === peer { c.cancelPeripheralConnection(peer) }; return
        }
        guard valid(peer) else { finish("Identità/sessione cambiata"); return }
        phase = .services; state = "Ricerca solo servizio 180A…"; deadline(); peer.discoverServices([sid])
    }
    func centralManager(_ c:CBCentralManager,didFailToConnect peer:CBPeripheral,error:Error?) {
        guard p === peer else { return }; let closing = phase == .closing; cleanup(); if !closing { state = "Connessione non riuscita" }
    }
    func centralManager(_ c:CBCentralManager,didDisconnectPeripheral peer:CBPeripheral,error:Error?) {
        guard p === peer else { return }; let closing = phase == .closing; cleanup(); if !closing { state = "Connessione interrotta; letture parziali" }
    }
    private func deadline() { arm(4) { [weak self] in self?.finish("Timeout lettura; risultati parziali") } }
    func peripheral(_ peer:CBPeripheral,didDiscoverServices error:Error?) {
        guard phase == .services, valid(peer) else { return }
        guard error == nil else { finish("Scoperta servizio fallita"); return }
        guard let s = peer.services?.first(where: {$0.uuid == sid}) else {
            for id in ids { report[id] = "Servizio 180A non esposto" }; finish("Servizio non esposto"); return
        }
        service = s; phase = .chars; deadline(); peer.discoverCharacteristics(ids.map { CBUUID(string:$0) },for:s)
    }
    func peripheral(_ peer:CBPeripheral,didDiscoverCharacteristicsFor s:CBService,error:Error?) {
        guard phase == .chars, valid(peer), s === service else { return }
        guard error == nil else { finish("Scoperta caratteristiche fallita"); return }; next(peer)
    }
    private func next(_ peer:CBPeripheral) {
        guard valid(peer) else { finish("Sessione cambiata"); return }
        while index < ids.count {
            let id = ids[index]
            guard let ch = service?.characteristics?.first(where: {$0.uuid == CBUUID(string:id)}) else {
                report[id] = "Non esposta nella scoperta"; index += 1; continue
            }
            guard ch.properties.contains(.read) else { report[id] = "Lettura non esposta"; index += 1; continue }
            phase = .read; pending = ch; state = "Lettura standard \(id)…"; deadline(); peer.readValue(for:ch); return
        }
        finish("Letture concluse. Versione dichiarata dal dispositivo, non prova dei pin.")
    }
    func peripheral(_ peer:CBPeripheral,didUpdateValueFor ch:CBCharacteristic,error:Error?) {
        guard phase == .read, valid(peer), ch === pending, index < ids.count else { return }
        let id = ids[index]; pending = nil
        guard error == nil else { report[id] = "Errore lettura (possibile protezione ATT)"; finish("Lettura interrotta; niente nuovi tentativi"); return }
        report[id] = DISValue.decodeFresh(ch.value); index += 1; next(peer)
    }
    func cancel() { if phase == .scan { scanDone() } else if phase != .idle && phase != .closing { finish("Annullato") } }
    private func finish(_ summary:String) {
        ticket &+= 1; central?.stopScan(); state = summary
        if let peer = p, let c = central {
            phase = .closing; busy = true; c.cancelPeripheralConnection(peer)
            arm(5) { [weak self] in self?.state += " · chiusura non ancora confermata" }
        } else { cleanup() }
    }
    private func cleanup() {
        ticket &+= 1; p?.delegate = nil; p = nil; pending = nil; service = nil; phase = .idle; busy = false
    }
}
@main struct P114DISApp: App {
    var body: some Scene { WindowGroup { DISView() } }
}
struct DISView: View {
    @StateObject private var model = DISModel()
    @State private var confirm = false
    @Environment(\.scenePhase) private var scenePhase
    private let fields = ["2A27":"Revisione hardware","2A24":"Modello","2A26":"Firmware","2A29":"Produttore"]
    var body: some View {
        NavigationView {
            Form {
                Section {
                    Text(model.state)
                    Text("Se iOS chiede un nuovo abbinamento, annulla. L'app non lo richiede e non ritenta.").font(.footnote)
                }
                Section(header:Text("Ricerca")) {
                    Button("Cerca per servizio standard") { model.scan(allowGeneric:false) }.disabled(model.busy)
                    Button("Cerca per nome esatto P114") { model.scan(allowGeneric:true) }.disabled(model.busy)
                    ForEach(model.rows) { row in
                        Button { model.selected = row.id } label: {
                            HStack { Text(row.label); Spacer(); if model.selected == row.id { Image(systemName:"checkmark") } }
                        }.disabled(model.busy)
                    }
                    Button("Leggi il P114 selezionato") { confirm = true }.disabled(model.busy || model.selected == nil)
                    Button("Annulla") { model.cancel() }.disabled(!model.busy)
                }
                Section(header:Text("Risultati (solo sul telefono)")) {
                    ForEach(["2A27","2A24","2A26","2A29"],id:\.self) { id in
                        VStack(alignment:.leading) { Text(fields[id] ?? id).font(.headline); Text(model.report[id] ?? "Non letto") }
                    }
                }
            }.navigationTitle("P114 · Identità")
            .confirmationDialog("Connettere SOLO il P114 selezionato per una lettura standard? Annulla eventuale richiesta di abbinamento.",isPresented:$confirm,titleVisibility:.visible) {
                Button("Conferma lettura") { model.confirmRead() }
                Button("Annulla",role:.cancel) {}
            }
            .onChange(of:scenePhase) { phase in if phase != .active { model.cancel() } }
        }
    }
}
