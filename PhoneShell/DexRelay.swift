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
    enum Stage { case off, consent, finding, chosen, reading, typedShowing, linking, live }
    enum Setup { case qr, typed }
    private var setup = Setup.qr
    private var typed: DexTypedEnrollment?
    private var typedScreen: TypedPrivateScreen?
    @Published private(set) var stage = Stage.off
    @Published private(set) var status = "Disconnesso"
    @Published private(set) var peers: [UUID] = []
    @Published private(set) var selected: UUID?
    private var scanner: CBCentralManager?
    private var reader: Reader?
    private var bridge: Dex3Phone?
    private var remoteAnswer: DexResponsesEngine?
    private var timer: Timer?
    private var generation = UUID()
    private let service = CBUUID(string: "7D9E5F20-4C1B-4A38-91E8-68B5A10FDE01")
    private var privateScreen: Bool {
        UIApplication.shared.applicationState == .active && !UIScreen.main.isCaptured
    }
    func beginAPI(endpoint: String, relayToken: String, approved: Bool) {
        guard stage == .off, privateScreen, approved, remoteAnswer == nil else { return }
        do { remoteAnswer = try DexResponsesEngine(endpoint: endpoint, relayToken: relayToken, ownerApproved: approved) }
        catch { status = "Configurazione relay non valida. Nessuna richiesta partita."; return }
        begin(.qr)
    }
    func begin(_ mode: Setup = .qr) {
        guard stage == .off, privateScreen else { return }
        setup = mode
        stage = .consent
        status = remoteAnswer != nil ? "Modalità API autorizzata. Autorizza voce locale, fotocamera e Bluetooth." : (mode == .qr ? "Autorizza voce locale, fotocamera e Bluetooth." : "Autorizza voce locale e Bluetooth. Anteprima codice privato.")
        let token = generation
        Dex3Phone.authorizeSpeech { [weak self] allowed in
            guard let s = self, s.generation == token else { return }
            guard allowed else { s.stop("Riconoscimento vocale non autorizzato."); return }
            if s.setup == .typed {
                s.scanner = CBCentralManager(delegate: s, queue: .main)
                return
            }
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
        status = setup == .qr ? "Conferma sul P114. Tieni il codice privato davanti alla fotocamera posteriore." : "Conferma sul P114 e seleziona la modalità codice privato."
        deadline(60, "Selezione scaduta.")
    }
    var isTyped: Bool { setup == .typed }
    var isAPI: Bool { remoteAnswer != nil }
    func confirm() {
        guard stage == .chosen, let id = selected, privateScreen else { stop(); return }
        if setup == .typed { beginTypedScreen(id); return }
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
    private func beginTypedScreen(_ id: UUID) {
        guard setup == .typed, selected == id, privateScreen, typed == nil, typedScreen == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState == .foregroundActive }),
              let window = scene.windows.first(where: { $0.isKeyWindow }) else { stop(); return }
        let enrollment = DexTypedEnrollment()
        let screen = TypedPrivateScreen(frame: window.bounds)
        typed = enrollment; typedScreen = screen
        stage = .typedShowing
        status = "Anteprima privata; connessione disabilitata fino a verifica fisica."
        screen.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        let token = generation
        screen.onCancel = { [weak self] in self?.stop("Codice annullato e oscurato.") }
        screen.onConfirm = { [weak self] in
            guard let s = self, s.generation == token, s.setup == .typed, s.stage == .typedShowing, s.selected == id, s.privateScreen else { return }
            s.finishTypedScreen(id)
        }
        window.addSubview(screen)
        do { try enrollment.begin(ownerConfirmed: true, renderDigit: { screen.setDigit($0, $1) }, erase: { _ = screen.erase() }) }
        catch { stop("Anteprima non disponibile."); return }
        deadline(180, "Codice scaduto e oscurato.")
    }
    private func finishTypedScreen(_ id: UUID) {
        guard let enrollment = typed, let screen = typedScreen, setup == .typed, selected == id else { stop(); return }
        timer?.invalidate()
        // Never construct a real transport in this held preview source.
        guard DexTypedEnrollment.transportQualified else {
            enrollment.cancel { _ = screen.erase() }
            stop("Codice oscurato. Trasporto non qualificato; nessun BLE avviato.")
            return
        }
        let phone = Dex3Phone()
        bridge = phone
        stage = .linking
        status = "Verifica cifrata del codice in corso…"
        phone.onClosed = { [weak self] in self?.stop("Sessione chiusa. Serve un nuovo codice.") }
        do { try enrollment.connect(selectedPeer: id, ownerConfirmed: true, erase: { screen.erase() }, engine: LocalLoop(), phone: phone) }
        catch { stop("Codice annullato. Serve una nuova autorizzazione."); return }
        typed = nil; typedScreen = nil
        watchReady()
    }
    private func link(_ id: UUID, _ objects: [AVMetadataObject]) {
        timer?.invalidate()
        let phone = Dex3Phone()
        bridge = phone
        stage = .linking
        status = "Verifica cifrata in corso…"
        phone.onClosed = { [weak self] in self?.stop("Sessione chiusa. Serve un nuovo QR.") }
        do {
            try phone.consumeVisual(selectedPeer: id, ownerConfirmed: true, objects: objects, engine: remoteAnswer.map { $0 as DexAnswerEngine } ?? LocalLoop())
        } catch { stop("Impossibile collegarsi. Genera un nuovo QR."); return }
        watchReady()
    }
    private func watchReady() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] t in
            guard let s = self, s.stage == .linking else { t.invalidate(); return }
            if s.bridge?.ready == true {
                t.invalidate()
                s.stage = .live
                s.status = s.remoteAnswer == nil ? "Canale autenticato. Prova locale senza AI." : "Canale autenticato. Modalità API autorizzata, non Dex personale."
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
        if let enrollment = typed { enrollment.cancel { _ = typedScreen?.erase() } }
        _ = typedScreen?.erase(); typed = nil; typedScreen = nil
        bridge?.onClosed = nil
        bridge?.stop(); bridge = nil
        remoteAnswer?.cancel(); remoteAnswer = nil
        selected = nil
        peers = []
        stage = .off
        status = message
    }
}


/// Private preview renderer, no UILabel/Text/clipboard/accessibility text for the seed.
/// UIKit/WindowServer can retain display pixels; physical privacy remains unqualified.
private final class TypedPrivateScreen: UIView {
    private var digits = Data(repeating: 0, count: 32)
    private var erased = false
    var onConfirm: (() -> Void)?
    var onCancel: (() -> Void)?
    private let titleLabel = UILabel()
    private let confirmButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = true; backgroundColor = .black
        titleLabel.text = "Codice privato · anteprima non collegata"
        titleLabel.textColor = .white; titleLabel.textAlignment = .center; titleLabel.numberOfLines = 0
        confirmButton.setTitle("Ho digitato il codice", for: .normal)
        cancelButton.setTitle("Annulla", for: .normal)
        confirmButton.addTarget(self, action: #selector(confirm), for: .touchUpInside)
        cancelButton.addTarget(self, action: #selector(cancel), for: .touchUpInside)
        for view in [titleLabel as UIView, confirmButton, cancelButton] { addSubview(view) }
        isAccessibilityElement = false
    }
    required init?(coder: NSCoder) { return nil }
    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width, h = bounds.height
        titleLabel.frame = CGRect(x: 12, y: safeAreaInsets.top+24, width: w-24, height: 65)
        confirmButton.frame = CGRect(x: 12, y: h-safeAreaInsets.bottom-114, width: w-24, height: 44)
        cancelButton.frame = CGRect(x: 12, y: h-safeAreaInsets.bottom-62, width: w-24, height: 44)
    }
    @objc private func confirm() { if !erased { onConfirm?() } }
    @objc private func cancel() { if !erased { onCancel?() } }
    func setDigit(_ index: Int, _ ascii: UInt8) -> Bool {
        guard !erased, index >= 0, index < digits.count,
              (48...57).contains(ascii) || (65...70).contains(ascii),
              UIApplication.shared.applicationState == .active, !UIScreen.main.isCaptured else { return false }
        digits[index] = ascii
        setNeedsDisplay()
        return true
    }
    func erase() -> Bool {
        if erased { return true }
        erased = true; onConfirm = nil; onCancel = nil
        digits.resetBytes(in: digits.startIndex..<digits.endIndex)
        digits.removeAll(keepingCapacity: false)
        for view in subviews { view.isHidden = true }
        setNeedsDisplay(); layer.displayIfNeeded()
        removeFromSuperview()
        return true // software wipe only, not physical/compositor proof
    }
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        c.setFillColor(UIColor.black.cgColor); c.fill(bounds)
        guard !erased, digits.count == 32, digits.allSatisfy({ $0 != 0 }), UIApplication.shared.applicationState == .active, !UIScreen.main.isCaptured else { return }
        // Hex glyphs drawn as seven segments, avoiding creation of secret text.
        let masks: [UInt8] = [0x3f,0x06,0x5b,0x4f,0x66,0x6d,0x7d,0x07,0x7f,0x6f,0x77,0x7c,0x39,0x5e,0x79,0x71]
        let step = min(36, (bounds.width-24)/8), glyphW = step*0.58, glyphH = step*1.1
        let left = (bounds.width-step*8)/2, top = max(safeAreaInsets.top+108, (bounds.height-step*1.6*4)/2)
        c.setStrokeColor(UIColor.white.cgColor); c.setLineCap(.round); c.setLineWidth(3)
        for i in 0..<32 {
            let byte = digits[i], nibble = Int(byte <= 57 ? byte-48 : byte-65+10)
            guard nibble >= 0, nibble < 16 else { continue }
            let x = left+CGFloat(i%8)*step+(step-glyphW)/2, y = top+CGFloat(i/8)*step*1.6
            let a = CGPoint(x: x, y: y), b = CGPoint(x: x+glyphW,y:y), d = CGPoint(x:x,y:y+glyphH/2), e = CGPoint(x:x+glyphW,y:y+glyphH/2), f = CGPoint(x:x,y:y+glyphH), g = CGPoint(x:x+glyphW,y:y+glyphH)
            let segments = [(a,b),(b,e),(e,g),(f,g),(d,f),(a,d),(d,e)]
            for k in 0..<7 where (masks[nibble] & UInt8(1 << k)) != 0 { c.move(to: segments[k].0); c.addLine(to: segments[k].1); c.strokePath() }
        }
    }
}

@main
struct DexRelayApp: App {
    @StateObject private var owner = Owner()
    @Environment(\.scenePhase) private var phase
    #if DEX_API_RELAY_EXPERIMENT
    @State private var showAPI = false
    @State private var endpoint = ""
    @State private var relayToken = ""
    @State private var approveAPI = false
    private func clearAPI() { showAPI = false; endpoint = ""; relayToken = ""; approveAPI = false }
    #endif
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                List {
                    Section(owner.isAPI ? "Prova API autorizzata" : "Prova vocale locale") {
                        Text(owner.isAPI ? "Il telefono invia al tuo relay solo la trascrizione. Non usa Dex personale." : "Il telefono ripete sul P114 ciò che ha riconosciuto. Nessun servizio AI collegato.")
                        Text("Mantieni questa app aperta e lo schermo sbloccato.")
                    }
                    Section("Connessione") {
                        Text(owner.status).accessibilityIdentifier("status")
                        if owner.stage == .off {
                            Button("Cerca DexLink v3 · QR (prova locale)") { owner.begin(.qr) }
                            #if DEX_API_RELAY_EXPERIMENT
                            Button("Usa modello ChatGPT tramite relay API") { showAPI = true; approveAPI = false }
                            if showAPI {
                                Text("Modalità sperimentale: trascrizione inviata al tuo server HTTPS e all’API OpenAI. Costi API separati. Non è Dex personale. Nessuna attività esterna.")
                                TextField("https://tuo-server/v1/dex-answer", text: $endpoint)
                                    .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                                SecureField("Token del tuo relay (non chiave OpenAI)", text: $relayToken)
                                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                                Toggle("Autorizzo invio delle trascrizioni e costi API del mio relay", isOn: $approveAPI)
                                Button("Confermo modalità API e cerca orologio") {
                                    owner.beginAPI(endpoint: endpoint, relayToken: relayToken, approved: approveAPI)
                                    clearAPI()
                                }.disabled(!approveAPI || endpoint.isEmpty || relayToken.isEmpty)
                                Button("Annulla configurazione", role: .cancel) { clearAPI() }
                            }
                            #endif
                            #if DEX_TYPED_ENROLLMENT_EXPERIMENT
                            Button("Anteprima codice privato · 32 cifre") { owner.begin(.typed) }
                            #endif
                        }
                        ForEach(owner.peers, id: \.self) { id in
                            Button("DexLink · " + String(id.uuidString.prefix(8))) { owner.choose(id) }
                        }
                        if let id = owner.selected {
                            Text("Scelto · " + String(id.uuidString.prefix(8)))
                        }
                        if owner.stage == .chosen {
                            Button(owner.isTyped ? "Confermo la prova privata" : "Confermo e autorizzo la lettura QR") { owner.confirm() }
                        }
                    }
                }
                .navigationTitle("Dex Relay")
                .safeAreaInset(edge: .bottom) {
                    Button(role: .destructive) { owner.stop() } label: {
                        Text("STOP").bold().frame(maxWidth: .infinity)
                    }.buttonStyle(.borderedProminent).tint(.red).padding().disabled(owner.stage == .off)
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
                    if owner.stage == .typedShowing { owner.stop() }
                    #if DEX_API_RELAY_EXPERIMENT
                    if showAPI { clearAPI() }
                    #endif
                }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)) { _ in
                    owner.stop()
                    #if DEX_API_RELAY_EXPERIMENT
                    clearAPI()
                    #endif
                }
                .onReceive(NotificationCenter.default.publisher(for: UIScreen.capturedDidChangeNotification)) { _ in owner.stop() }
                .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in owner.stop() }
            }
        }.onChange(of: phase) { state in
            if state == .background || (state == .inactive && owner.stage != .consent) { owner.stop() }
        }
    }
}
