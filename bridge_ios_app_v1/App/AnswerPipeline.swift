import Foundation
import DexLinkCore

protocol LocalSpeechEngine: AnyObject {
    func transcribe(_ pcm: Data, completion: @escaping (Result<String,Error>) -> Void)
    func synthesize(_ text: String, completion: @escaping (Result<Data,Error>) -> Void)
    func cancel()
}
extension DexSpeech: LocalSpeechEngine {}
protocol TextInference: AnyObject {
    func response(to text: String, completion: @escaping (Result<String,Error>) -> Void)
    func cancel()
}

/// The demo never sends data outside this device. It is not a model.
final class OfflineDemoInference: TextInference {
    func response(to text: String, completion: @escaping (Result<String,Error>) -> Void) {
        completion(.success("Modalità di prova. Ho ricevuto la tua voce. Nessuna intelligenza artificiale è collegata."))
    }
    func cancel() {}
}

/// Connect only after approved project authorization and visible model choice.
/// No token entry, account cookie reuse, OAuth shortcut, or test credentials.
final class AuthorizedPlanInference: TextInference {
    private let client: ChatPlanClient
    private let model: ChatPlanClient.Model
    private var task: Task<Void,Never>?
    private var serial: UInt64 = 0
    private var history: [ChatPlanClient.Message] = []
    init(client: ChatPlanClient, model: ChatPlanClient.Model) {
        self.client = client; self.model = model
    }
    func response(to text: String, completion: @escaping (Result<String,Error>) -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        cancel(); let current = serial
        let prior = history
        task = Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                let answer = try await self.client.answer(model: self.model, history: prior, question: text)
                guard !Task.isCancelled, self.serial == current else { return }
                self.history = Array((prior + [.init(role:"user",content:text), .init(role:"assistant",content:answer)]).suffix(24))
                completion(.success(answer))
            } catch {
                guard !Task.isCancelled, self.serial == current else { return }
                completion(.failure(error))
            }
        }
    }
    func cancel() { serial &+= 1; task?.cancel(); task = nil }
}

/// Main queue only; serial invalidates callbacks from cancelled turns.
final class AnswerPipeline: DexSpeechProvider {
    private let speech: LocalSpeechEngine
    private let inference: TextInference
    private var serial: UInt64 = 0
    var onStatus: ((String) -> Void)?
    init(speech: LocalSpeechEngine, inference: TextInference) {
        self.speech = speech; self.inference = inference
    }
    func answer(_ pcm: Data, completion: @escaping (Result<Data,Error>) -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        cancel(); let current = serial
        onStatus?("Trascrizione locale")
        speech.transcribe(pcm) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self, self.serial == current else { return }
                switch result {
                case .failure(let e): self.fail(e, completion)
                case .success(let text):
                    self.onStatus?("Risposta")
                    self.inference.response(to:text) { [weak self] result in
                        DispatchQueue.main.async {
                            guard let self = self, self.serial == current else { return }
                            switch result {
                            case .failure(let e): self.fail(e, completion)
                            case .success(let answer):
                                self.onStatus?("Sintesi vocale locale")
                                self.speech.synthesize(answer) { [weak self] result in
                                    DispatchQueue.main.async {
                                        guard let self = self, self.serial == current else { return }
                                        self.serial &+= 1
                                        if case .failure(let e) = result { self.onStatus?("Sintesi non riuscita: \(e.localizedDescription)") }
                                        else { self.onStatus?("Audio pronto") }
                                        completion(result)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    private func fail(_ error: Error, _ completion: @escaping (Result<Data,Error>) -> Void) {
        serial &+= 1; onStatus?("Errore voce o risposta: \(error.localizedDescription)"); completion(.failure(error))
    }
    func cancel() { serial &+= 1; speech.cancel(); inference.cancel() }
}
