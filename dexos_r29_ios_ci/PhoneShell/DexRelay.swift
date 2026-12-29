import UIKit
import Combine
import SwiftUI
import CoreBluetooth
import AVFoundation
import Speech
import DexLinkBluetooth

// Explicitly local diagnostic. No transcript, account or token leaves the phone.
private final class LocalLoop: DexAnswerEngine {
    private var stopped = false
    func answer(_ transcript: String, completion: @escaping (Result<String, Error>) -> Void) {
        guard !stopped else { completion(.failure(CancellationError())); return }
        completion(.success("Prova locale. Ho sentito " + String(transcript.prefix(150))))
    }
    func cancel() { stopped = true }
}

// Serial camera ownership. Only one QR metadata delivery. No preview or recording.
private final class Reader: NSObject, AVCaptureMetadataOutputObjectsDelegate {
    let queue = DispatchQueue(label: "DexRelay.camera")
    private let session = AVCaptureSession()
    private let output = AVCaptureMetadataOutput()
    var receive: (([AVMetadataObject]) -> Void)?
    func start() {
        queue.async { [self] in
            guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                  let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) else {
                fail(); return
            }
            session.addInput(input)
            guard session.canAddOutput(output) else { fail(); return }
            session.addOutput(output)
            guard output.availableMetadataObjectTypes.contains(.qr) else { fail(); return }
            output.setMetadataObjectsDelegate(self, queue: .main)
            output.metadataObjectTypes = [.qr]
            session.startRunning()
            if !session.isRunning { fail() }
        }
    }
    private func fail() { DispatchQueue.main.async { [weak self] in self?.deliver([]) } }
    private func deliver(_ values: [AVMetadataObject]) {
        let callback = receive
        stop()
        callback?(values)
    }
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject],
                        from connection: AVCaptureConnection) {
        guard !objects.isEmpty, receive != nil else { return }
        deliver(objects)
    }
    func stop() {
        receive = nil
        queue.async { [self] in
            output.setMetadataObjectsDelegate(nil, queue: nil)
            if session.isRunning { session.stopRunning() }
        }
    }
}

private final class Owner: NSObject, ObservableObject, CBCentralManagerDelegate {
    enum Stage { case off, consent, finding, chosen, reading, linking, live }
    @Published private(set) var stage = Stage.off
    @Published private(set) var status = "Disconnesso"
    @Published private(set) var peers: [UUID] = []
    @Published private(set) var selected: UUID?
    private var scanner: CBCentralManager?
    private var reader: Reader?
    private var bridge: Dex3Phone?
    private var timer: Timer?
    private var generation = UUID()
    private let service = CBUUID(string: "7D9E5F20-4C1B-4A38-91E8-68B5A10FDE01")
    private var privateScreen: Bool {
        UIApplication.shared.applicationState == .active && !UIScreen.main.isCaptured
    }
    func begin() {
        guard stage == .off, privateScreen else { return }
        stage = .consent
        status = "Autorizza voce locale, fotocamera e Bluetooth."
        let token = generation
        Dex3Phone.authorizeSpeech { [weak self] allowed in
            guard let s = self, s.generation == token else { return }
            guard allowed else { s.stop("Riconoscimento vocale non autorizzato."); return }
            AVCaptureDevice.requestAccess(for: .video) { ok in
                DispatchQueue.main.async {
                    guard s.generation == token else { return }
                    guard ok else { s.stop("Fotocamera non autorizzata."); return }
                    s.scanner = CBCentralManager(delegate: s, queue: .main)
                }
            }
        }
    }
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard central === scanner else { return }
        if central.state == .unknown && stage == .consent { return }
        guard central.state == .poweredOn else { stop("Bluetooth non disponibile."); return }
        stage = .finding
        status = "Cerco il servizio DexLink v3. Seleziona il tuo orologio."
        central.scanForPeripherals(withServices: [service])
        deadline(30, "Ricerca terminata.")
    }
    func centralManager(_ central: CBCentralManager, didDiscover p: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard central === scanner, stage == .finding, p.state == .disconnected,
              !peers.contains(p.identifier), peers.count < 16 else { return }
        // Filtered CoreBluetooth scan. Never infer identity from a device name.
        peers.append(p.identifier)
    }
    private func stopScan() {
        if scanner?.isScanning == true { scanner?.stopScan() }
        scanner?.delegate = nil
        scanner = nil
    }
    func choose(_ id: UUID) {
        guard stage == .finding, peers.contains(id), privateScreen else { return }
        stopScan()
        selected = id
        peers = []
        stage = .chosen
        status = "Conferma sul P114. Tieni il codice privato davanti alla fotocamera posteriore."
        deadline(60, "Selezione scaduta.")
    }
    func confirm() {
        guard stage == .chosen, let id = selected, privateScreen else { stop(); return }
        stage = .reading
        status = "Lettura privata in corso. Mantieni il QR al centro, senza mostrarlo ad altri."
        let camera = Reader()
        reader = camera
        let token = generation
        camera.receive = { [weak self] objects in
            guard let s = self, token == s.generation, s.stage == .reading else { return }
            s.reader = nil
            guard s.privateScreen, objects.count == 1 else { s.stop("Lettura interrotta."); return }
            s.link(id, objects)
        }
        deadline(20, "Lettura scaduta. Genera un nuovo QR.")
        camera.start()
    }
    private func link(_ id: UUID, _ objects: [AVMetadataObject]) {
        timer?.invalidate()
        let phone = Dex3Phone()
        bridge = phone
        stage = .linking
        status = "Verifica cifrata in corso…"
        phone.onClosed = { [weak self] in self?.stop("Sessione chiusa. Serve un nuovo QR.") }
        do {
            try phone.consumeVisual(selectedPeer: id, ownerConfirmed: true, objects: objects, engine: LocalLoop())
        } catch { stop("Impossibile collegarsi. Genera un nuovo QR."); return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] t in
            guard let s = self, s.stage == .linking else { t.invalidate(); return }
            if s.bridge?.ready == true {
                t.invalidate()
                s.stage = .live
                s.status = "Canale autenticato. Tocca il quadrante Dex e parla."
            }
        }
    }
    private func deadline(_ seconds: TimeInterval, _ message: String) {
        timer?.invalidate()
        let token = generation
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            guard let s = self, token == s.generation else { return }
            s.stop(message)
        }
    }
    func stop(_ message: String = "Disconnesso") {
        generation = UUID()
        timer?.invalidate(); timer = nil
        stopScan()
        reader?.stop(); reader = nil
        bridge?.onClosed = nil
        bridge?.stop(); bridge = nil
        selected = nil
        peers = []
        stage = .off
        status = message
    }
}

@main
struct DexRelayApp: App {
    @StateObject private var owner = Owner()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                List {
                    Section("Prova vocale locale") {
                        Text("Il telefono ripete sul P114 ciò che ha riconosciuto. Nessun servizio AI collegato.")
                        Text("Mantieni questa app aperta e lo schermo sbloccato.")
                    }
                    Section("Connessione") {
                        Text(owner.status).accessibilityIdentifier("status")
                        if owner.stage == .off {
                            Button("Cerca DexLink v3") { owner.begin() }
                        }
                        ForEach(owner.peers, id: \.self) { id in
                            Button("DexLink · " + String(id.uuidString.prefix(8))) { owner.choose(id) }
                        }
                        if let id = owner.selected {
                            Text("Scelto · " + String(id.uuidString.prefix(8)))
                        }
                        if owner.stage == .chosen {
                            Button("Confermo e autorizzo la lettura QR") { owner.confirm() }
                        }
                    }
                }
                .navigationTitle("Dex Relay")
                .safeAreaInset(edge: .bottom) {
                    Button(role: .destructive) { owner.stop() } label: {
                        Text("STOP").bold().frame(maxWidth: .infinity)
                    }.buttonStyle(.borderedProminent).tint(.red).padding().disabled(owner.stage == .off)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIScreen.capturedDidChangeNotification)) { _ in owner.stop() }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in owner.stop() }
            }
        }.onChange(of: phase) { state in
            if state == .background || (state == .inactive && owner.stage != .consent) { owner.stop() }
        }
    }
}
