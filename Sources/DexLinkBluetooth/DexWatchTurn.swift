import Foundation
import CDexVoice

// Serial main-queue owner. The answer engine must cancel any pending work.
public protocol DexAnswerEngine: AnyObject {
    func answer(_ transcript: String, completion: @escaping (Result<String,Error>) -> Void)
    func cancel()
}
final class DexWatchTurn {
    private let engine: DexAnswerEngine
    private let speech = DexSpeech()
    private var gate = dx_voice()
    private var capture = Data(), reply = Data()
    private var cursor = 0
    private var epoch: UInt64 = 0
    private var alive = true
    private var lastID: UInt16?
    var onReply: (() -> Void)?
    var revoke: (() -> Void)?
    var authorized: (() -> Bool)?
    init(_ engine: DexAnswerEngine) { self.engine = engine }
    private func clear(_ d: inout Data) {
        d.resetBytes(in: d.startIndex..<d.endIndex)
        d.removeAll(keepingCapacity: false)
    }
    func close() {
        guard alive else { return }
        alive = false
        epoch &+= 1
        onReply = nil
        revoke = nil
        authorized = nil
        clear(&capture)
        clear(&reply)
        gate = dx_voice()
        speech.cancel()
        engine.cancel()
    }
    func inputBatch(_ plain: Data) {
        guard alive else { return }
        var samples = [Int16](repeating: 0, count: 320)
        let count = plain.withUnsafeBytes {
            dx_batch_input(&gate, $0.bindMemory(to: UInt8.self).baseAddress, $0.count, &samples)
        }
        guard count > 0 else { revoke?(); return }
        samples.withUnsafeBytes { capture.append(contentsOf: $0.prefix(count * 2)) }
    }
    func input(_ packet: Data) {
        guard alive else { return }
        var samples = [Int16](repeating: 0, count: 80)
        let kind = packet.withUnsafeBytes {
            dx_input(&gate, $0.bindMemory(to: UInt8.self).baseAddress, $0.count, &samples)
        }
        switch kind {
        case 1:
            guard gate.id != lastID else { revoke?(); return }
            lastID = gate.id
        case 2:
            samples.withUnsafeBytes { capture.append(contentsOf: $0) }
        case 3:
            let token = epoch
            speech.transcribe(capture) { [weak self] result in
                DispatchQueue.main.async {
                    guard let s = self, s.alive, token == s.epoch else { return }
                guard s.authorized?() == true else { s.revoke?(); return }
                    guard case let .success(text) = result else { s.revoke?(); return }
                    s.ask(text, token)
                }
            }
            clear(&capture)
        default: revoke?() // Includes authenticated CANCEL
        }
    }
    private func ask(_ text: String, _ token: UInt64) {
        engine.answer(text) { [weak self] result in
            DispatchQueue.main.async {
                guard let s = self, s.alive, token == s.epoch else { return }
                guard s.authorized?() == true else { s.revoke?(); return }
                guard case let .success(answer) = result else { s.revoke?(); return }
                s.epoch &+= 1
                s.render(answer, s.epoch)
            }
        }
    }
    private func render(_ text: String, _ token: UInt64) {
        speech.synthesize(text) { [weak self] result in
            DispatchQueue.main.async {
                guard let s = self, s.alive, token == s.epoch else { return }
                guard s.authorized?() == true else { s.revoke?(); return }
                guard case let .success(data) = result, !data.isEmpty,
                      data.count <= 3840000, data.count % 2 == 0 else { s.revoke?(); return }
                s.reply = data
                s.cursor = 0
                s.onReply?()
            }
        }
    }
    // Emit one record per write credit. Never retain a second encoded queue.
    func next(limit: Int) throws -> Dex3Pipe.Input? {
        guard alive, !reply.isEmpty else { return nil }
        var bytes = [UInt8](repeating: 0, count: 221)
        let n: Int
        if gate.phase == 2 {
            n = dx_reply(&gate, 4, nil, &bytes)
        } else if cursor < reply.count {
            var consumed = 0
            n = reply.withUnsafeBytes { source in
                dx_play_record(&gate, source.bindMemory(to: UInt8.self).baseAddress?.advanced(by: cursor),
                               source.count - cursor, limit, &bytes, &consumed)
            }
            guard n > 0, consumed > 0 else { throw Dex3Session.ProtocolError.rejected }
            cursor += consumed
        } else {
            n = dx_reply(&gate, 1, nil, &bytes)
            clear(&reply)
            gate = dx_voice()
            epoch &+= 1
        }
        guard n > 0 else { throw Dex3Session.ProtocolError.rejected }
        let plain = Data(bytes.prefix(n))
        return n > 64 ? .sendBatch(plain) : .send(plain)
    }
}
