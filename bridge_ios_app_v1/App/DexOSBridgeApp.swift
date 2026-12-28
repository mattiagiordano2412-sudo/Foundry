import SwiftUI
import CoreBluetooth
import DexLinkCore
import DexLinkBluetooth
import Speech

final class BridgeModel: ObservableObject {
    @Published var link = DexBluetooth.LinkState.stopped
    @Published var phase = DexPhase.offline
    @Published var status = "Da configurare"
    @Published var speechReady = SFSpeechRecognizer.authorizationStatus() == .authorized
    @Published var selected: UUID?
    @Published var localTestEnabled = false
    private var transport: DexBluetooth?
    private var pipeline: AnswerPipeline?
    private var coordinator: DexCoordinator?
    func authorizeSpeech() { DexSpeech.authorize { [weak self] allowed in self?.speechReady = allowed } }
    func connect(id: UUID, pairingHex: String) {
        guard localTestEnabled, speechReady else { status = "Abilita esplicitamente la prova locale e la trascrizione."; return }
        guard transport == nil else { return }
        do {
            if !pairingHex.isEmpty { try PairingStore.save(PairingStore.parse(pairingHex),for:id) }
            _ = try PairingStore.load(id)
            let provider = AnswerPipeline(speech:DexSpeech(),inference:OfflineDemoInference())
            let wire = DexBluetooth(loadPairingKey:{ try PairingStore.load(id) })
            let core = DexCoordinator(wire:wire,provider:provider)
            pipeline = provider; transport = wire; coordinator = core; selected = id
            provider.onStatus = { [weak self] in self?.status = $0 }
            core.onPhase = { [weak self] in self?.phase = $0 }
            wire.onLink = { [weak core] ready in core?.authenticatedLink(ready) }
            wire.onData = { [weak core] data in _ = core?.receive(data) }
            wire.onReady = { [weak core] in core?.writeAcknowledged() }
            wire.onState = { [weak self] in self?.link = $0 }
            wire.onFault = { [weak self] in self?.status = $0 }
            status = "Connessione alla modalità di prova"
            wire.start(ownerConfirmedPeripheral:id)
        } catch { status = "Chiave di abbinamento non valida o non disponibile." }
    }
    func disconnect() {
        transport?.stop(); coordinator?.authenticatedLink(false)
        coordinator = nil; pipeline = nil; transport = nil; phase = .offline; link = .stopped
        status = "Scollegato"
    }
    func forget() {
        disconnect()
        if let id = selected {
            do { try PairingStore.delete(id); selected = nil; status = "Chiave locale rimossa" }
            catch { status = "Impossibile rimuovere la chiave locale" }
        }
    }
    func cancel() { coordinator?.cancelTurn() }
    var connectedOrConnecting: Bool { transport != nil }
}

struct BridgeHome: View {
    @StateObject private var model = BridgeModel()
    @StateObject private var scanner = AccessoryScanner()
    @State private var key = ""
    @State private var choice: AccessoryScanner.Choice?
    @Environment(\.scenePhase) private var scenePhase
    var humanPhase: String {
        switch model.phase {
        case .offline: return "Non collegato"
        case .idle: return "Pronto"
        case .listen: return "Ascolto"
        case .think: return "Elaborazione"
        case .speak: return "Risposta"
        case .error: return "Errore"
        }
    }
    var body: some View {
        NavigationView {
            Form {
                Section {
                    VStack(alignment:.leading,spacing:8) {
                        Label(humanPhase,systemImage:model.phase == .idle ? "checkmark.circle" : "waveform")
                            .font(.title2.bold())
                        Text(String(describing:model.link)).font(.caption)
                        Text(model.status)
                        Text("Una volta collegato, usa il volto dell’orologio per parlare e terminare. Nessuna chiamata telefonica.")
                            .font(.footnote).foregroundColor(.secondary)
                    }.padding(.vertical,8)
                }
                Section("Modalità di risposta") {
                    Toggle("Prova locale (senza AI)",isOn:$model.localTestEnabled)
                        .disabled(model.connectedOrConnecting)
                    Text("ChatGPT: autorizzazione non disponibile in questa build. Nessun token o password richiesto. La prova risponde soltanto con una frase diagnostica.")
                        .font(.footnote)
                    Text("Dex personale: non ancora integrato.")
                        .font(.footnote).foregroundColor(.secondary)
                }
                Section("Preparazione") {
                    Button(model.speechReady ? "Trascrizione autorizzata" : "Autorizza trascrizione locale") { model.authorizeSpeech() }
                    Text("La voce viene dall’orologio; non viene usato il microfono dell’iPhone. È necessario il riconoscimento su dispositivo in italiano.")
                        .font(.footnote).foregroundColor(.secondary)
                }
                Section("Seleziona DexOS") {
                    if !model.connectedOrConnecting {
                        Button("Cerca dispositivo DexOS") { scanner.start() }
                        Text(scanner.status).font(.caption)
                        ForEach(scanner.choices) { item in
                            Button {
                                scanner.stop(); choice = item
                            } label: {
                                HStack {
                                    VStack(alignment:.leading) {
                                        Text(item.name)
                                        Text(item.id.uuidString).font(.caption2).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    if choice?.id == item.id { Image(systemName:"checkmark.circle.fill") }
                                }
                            }
                        }
                        if let selected = choice {
                            Text("Selezionato: \(selected.name)").font(.caption)
                            SecureField("Chiave DexOS di 64 cifre esadecimali",text:$key)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                            Text("La chiave dev’essere quella casuale di 32 byte già predisposta nel firmware personalizzato; lascia vuoto per riutilizzare la chiave salvata per quel dispositivo.")
                                .font(.footnote).foregroundColor(.secondary)
                            Button("Connetti il dispositivo selezionato") {
                                scanner.stop(); model.connect(id:selected.id,pairingHex:key); key = ""
                            }.disabled(!model.localTestEnabled || !model.speechReady)
                        }
                    } else {
                        Button("Interrompi risposta") { model.cancel() }
                        Button("Scollega",role:.destructive) { model.disconnect() }
                    }
                    if model.selected != nil {
                        Button("Dimentica chiave locale",role:.destructive) { model.forget(); choice = nil; key = "" }
                    }
                }
                Section("Limiti della versione") {
                    Text("Richiede firmware DexOS con servizio Bluetooth personalizzato, pairing sicuro e audio compatibile. Non installa o modifica il firmware originale.")
                    Text("Prova prima con questa app aperta. La modalità Bluetooth in background non garantisce trascrizione o risposta a telefono bloccato; la prova fisica è ancora necessaria.")
                }.font(.footnote)
            }
            .navigationTitle("DexOS Bridge")
            .onChange(of:scenePhase) { value in if value != .active { scanner.stop(); key = "" } }
        }.navigationViewStyle(.stack)
    }
}
@main
struct DexOSBridgeApp: App {
    var body: some Scene { WindowGroup { BridgeHome() } }
}
