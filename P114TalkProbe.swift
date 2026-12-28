import AVFoundation
import UIKit

/// Foreground-only proof of concept. No network, stored audio, AI API, BLE writes, or OTA.
/// The user must explicitly confirm that the paired HFP UID belongs to the selected P114.
/// BLE MAC and the AVAudioSession port UID are separate identifiers; no inferred equality.
@MainActor final class P114TalkProbe: NSObject, AVSpeechSynthesizerDelegate {
    enum Phase: Equatable { case off, armed, opening, listening, speaking, failed(String) }
    private(set) var phase: Phase = .off { didSet { show(phase) } }
    private let show: (Phase)->Void // Render on-screen: armed/listening/speaking/cancel, errors.
    private let selectedP114Connected: ()->Bool // Adapter MUST check selected discovery MAC, P114 name, connected and current discovery.
    private let session = AVAudioSession.sharedInstance()
    private let engine = AVAudioEngine()
    private let synth = AVSpeechSynthesizer()
    private var hfpUID: String?
    private var hfpOutputUID: String?
    private var ownsAudioSession = false
    private var tapInstalled = false
    private var generation = UUID()
    private var deadline: Task<Void,Never>?
    private var silence: Task<Void,Never>?
    private var heardVoice = false
    private var observers: [NSObjectProtocol] = []

    init(selectedP114Connected: @escaping ()->Bool, show: @escaping (Phase)->Void) {
        self.selectedP114Connected = selectedP114Connected; self.show = show
        super.init(); synth.delegate = self
        for name in [UIApplication.willResignActiveNotification, AVAudioSession.interruptionNotification, AVAudioSession.routeChangeNotification] {
            observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
                Task { @MainActor in
                    guard let self else { return }
                    if note.name == AVAudioSession.routeChangeNotification {
                        if self.phase == .listening || self.phase == .speaking {
                            if !self.matchesHFP() { self.fail("Audio P114 disconnesso") }
                        }
                    } else { self.cancel() }
                }
            })
        }
    }

    var statusText: String {
        switch phase { case .off: return "Disattivo"; case .armed: return "Pronto: tocca Trova telefono sull’orologio"; case .opening: return "Apertura audio P114…"; case .listening: return "MICROFONO ATTIVO (test locale)"; case .speaking: return "Risposta vocale locale…"; case .failed(let reason): return reason }
    }
    var isArmedOrActive: Bool { phase == .armed || phase == .opening || phase == .listening || phase == .speaking }
    func requestMic(_ done: @escaping (Bool)->Void) {
        guard ready() else { done(false); return }
        session.requestRecordPermission { allowed in DispatchQueue.main.async { done(allowed) } }
    }
    /// User explicitly requested HFP configuration. No engine tap, no recording.
    func candidates() throws -> [[String:String]] {
        cancel(); guard ready() else { return [] }
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetooth])
        try session.setActive(true); ownsAudioSession = true
        defer { cancel() }
        return (session.availableInputs ?? []).filter { $0.portType == .bluetoothHFP }.map { ["uid": $0.uid, "name": $0.portName] }
    }
    func enroll(uid: String) async throws -> [String:String] {
        cancel(); guard ready() else { return [:] }
        let token = generation
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetooth])
        try session.setActive(true); ownsAudioSession = true
        defer { if generation == token { cancel() } }
        guard let input = session.availableInputs?.first(where: { $0.portType == .bluetoothHFP && $0.uid == uid }) else { return [:] }
        try session.setPreferredInput(input)
        for _ in 0..<20 {
            try await Task.sleep(nanoseconds: 100_000_000)
            guard generation == token, ready() else { return [:] }
            let route = session.currentRoute
            if route.inputs.count == 1, route.outputs.count == 1,
               let i = route.inputs.first, let o = route.outputs.first,
               i.uid == uid, i.portType == .bluetoothHFP, o.portType == .bluetoothHFP,
               i.portName == o.portName {
                return ["inputUID": i.uid, "outputUID": o.uid, "name": i.portName]
            }
        }
        return [:]
    }

    /// Call only from an explicit foreground user button. Merely connecting never arms recording.
    /// A UI must enumerate .bluetoothHFP ports during user-approved route setup and offer explicit UID confirmation.
    func arm(confirmedHFPInputUID uid: String, confirmedHFPOutputUID outputUID: String) {
        cancel()
        guard !uid.isEmpty, !outputUID.isEmpty, ready() else { return fail("Collegare il P114 selezionato") }
        guard session.recordPermission == .granted else { return fail("Autorizzare il microfono prima di attivare") }
        hfpUID = uid; hfpOutputUID = outputUID; phase = .armed
    }

    /// Forward only a documented FindPhoneType.find event from the current selected device.
    /// Never call from connection callbacks, notifications, or a BLE event for a different watch.
    func watchFindPhone() {
        guard phase == .armed, hfpUID != nil, ready() else { return }
        phase = .opening; let token = generation
        do {
            try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetooth])
            try session.setActive(true); ownsAudioSession = true
            guard let port = session.availableInputs?.first(where: { $0.portType == .bluetoothHFP && $0.uid == hfpUID }) else {
                return fail("Microfono P114 non disponibile")
            }
            try session.setPreferredInput(port)
        } catch { return fail("Attivazione audio non riuscita") }
        // HFP route negotiation is asynchronous; bound it, never accept default iPhone speaker or microphone.
        deadline = Task { @MainActor [weak self] in
            for _ in 0..<20 {
                try? await Task.sleep(nanoseconds: 100_000_000)
                guard let self, !Task.isCancelled, self.generation == token, self.ready(), self.phase == .opening else { return }
                if self.matchesHFP() { self.beginListening(token); return }
            }
            guard let self, self.generation == token, self.phase == .opening else { return }
            self.fail("Percorso audio P114 non confermato")
        }
    }

    /// Forward FindPhoneType.complete only as cancellation, including when still opening.
    func watchFindPhoneComplete() { cancel() }
    func disconnected() { cancel() }

    private func ready() -> Bool { UIApplication.shared.applicationState == .active && selectedP114Connected() }
    private func matchesHFP() -> Bool {
        guard ready(), let uid = hfpUID, let outputUID = hfpOutputUID else { return false }
        let route = session.currentRoute
        guard route.inputs.count == 1, route.outputs.count == 1,
              let input = route.inputs.first, let output = route.outputs.first,
              input.portType == .bluetoothHFP, input.uid == uid,
              output.portType == .bluetoothHFP, output.uid == outputUID else { return false }
        // HFP couples input/output. Require same peripheral name as a conservative extra check.
        // Never require identical input/output UIDs (Apple can assign different UIDs).
        return input.portName == output.portName
    }

    private func beginListening(_ token: UUID) {
        guard generation == token, matchesHFP() else { return fail("Percorso audio non valido") }
        deadline?.cancel(); deadline = nil
        heardVoice = false
        let input = engine.inputNode
        let fmt = input.outputFormat(forBus: 0)
        guard fmt.sampleRate > 0, fmt.channelCount > 0 else { return fail("Formato microfono assente") }
        phase = .listening // Companion observes this state before sample capture starts.
        deadline = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard let self, !Task.isCancelled, self.generation == token, self.phase == .listening, self.matchesHFP() else { return }
            self.startCapture(token)
        }
    }
    private func startCapture(_ token: UUID) {
        guard generation == token, phase == .listening, matchesHFP() else { return fail("Percorso audio non valido") }
        deadline?.cancel(); deadline = nil
        let input = engine.inputNode
        let fmt = input.outputFormat(forBus: 0)
        guard fmt.sampleRate > 0, fmt.channelCount > 0 else { return fail("Formato microfono assente") }
        input.installTap(onBus: 0, bufferSize: 1024, format: fmt) { [weak self] buffer, _ in
            // Read only amplitude, discard samples immediately. No persisted audio or speech transmission.
            guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return }
            var sum: Float = 0
            for i in 0..<Int(buffer.frameLength) { sum += samples[i] * samples[i] }
            let rms = sqrt(sum / Float(buffer.frameLength))
            Task { @MainActor [weak self] in self?.meter(rms, token: token) }
        }
        tapInstalled = true
        do { engine.prepare(); try engine.start() } catch { return fail("Microfono non avviato") }
        deadline = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            guard let self, !Task.isCancelled, self.generation == token, self.phase == .listening else { return }
            if self.heardVoice { self.respond(token) } else { self.fail("Nessun segnale vocale rilevato") }
        }
    }
    private func meter(_ rms: Float, token: UUID) {
        guard generation == token, phase == .listening else { return }
        guard matchesHFP() else { return fail("Percorso audio P114 cambiato") }
        if rms >= 0.02 { // simplistic local amplitude test, not speech recognition.
            heardVoice = true; silence?.cancel()
            silence = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 850_000_000)
                guard let self, !Task.isCancelled, self.generation == token, self.phase == .listening else { return }
                self.respond(token)
            }
        }
    }
    private func stopInput() {
        if tapInstalled { engine.inputNode.removeTap(onBus: 0); tapInstalled = false }
        engine.stop()
    }
    private func respond(_ token: UUID) {
        guard generation == token, phase == .listening, heardVoice, matchesHFP() else { return fail("Audio non confermato") }
        deadline?.cancel(); silence?.cancel(); stopInput()
        phase = .speaking
        let utterance = AVSpeechUtterance(string: "Ciao, il test audio locale funziona. Non sono ancora collegato a Dex.")
        utterance.voice = AVSpeechSynthesisVoice(language: "it-IT")
        synth.speak(utterance)
        deadline = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            guard let self, !Task.isCancelled, self.generation == token, self.phase == .speaking else { return }
            self.cancel()
        }
    }
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in if self?.phase == .speaking { self?.cancel() } }
    }
    func cancel() {
        generation = UUID(); deadline?.cancel(); silence?.cancel(); deadline = nil; silence = nil
        stopInput(); synth.stopSpeaking(at: .immediate)
        if ownsAudioSession { try? session.setActive(false, options: .notifyOthersOnDeactivation) }; ownsAudioSession = false
        hfpUID = nil; hfpOutputUID = nil; phase = .off
    }
    private func fail(_ reason: String) { cancel(); phase = .failed(reason) }
    /// Owner must call on view disposal to remove observers and disarm.
    func dispose() { cancel(); for o in observers { NotificationCenter.default.removeObserver(o) }; observers.removeAll() }
}
