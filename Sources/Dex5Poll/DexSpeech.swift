import Foundation
import AVFoundation
import Speech

/// On-device speech engine. It consumes authenticated watch PCM only, not the
/// phone microphone. No cloud speech fallback, no automatic account sign-in.
final class DexSpeech {
    enum Failure: Error {
        case permission, offlineRecognitionUnavailable, invalidPCM, busy
        case emptyTranscript, timeout, cancelled, synthesis, conversion
    }
    private let queue = DispatchQueue(label: "DexOS.speech.serial")
    private var recognition: SFSpeechRecognitionTask?
    private var activeRecognizer: SFSpeechRecognizer?
    private var recognitionFinish: ((Result<String,Error>) -> Void)?
    private var speechFinish: ((Result<Data,Error>) -> Void)?
    private let synthesizer = AVSpeechSynthesizer()
    private var synthesizing = false
    private var epoch: UInt64 = 0

    /// Call from a visible one-time setup screen; never request permission in the background.
    static func authorize(_ completion: @escaping (Bool) -> Void) {
        SFSpeechRecognizer.requestAuthorization { value in
            DispatchQueue.main.async { completion(value == .authorized) }
        }
    }

    /// The watch sends PCM16LE 16 kHz mono. Capture is explicit and bounded to 30 seconds.
    func transcribe(_ pcm: Data, completion: @escaping (Result<String,Error>) -> Void) {
        queue.async {
            guard self.recognitionFinish == nil, !self.synthesizing else {
                completion(.failure(Failure.busy)); return
            }
            guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
                completion(.failure(Failure.permission)); return
            }
            guard pcm.count >= 3200, pcm.count <= 960000, pcm.count % 2 == 0,
                  let format = AVAudioFormat(commonFormat: .pcmFormatInt16,
                    sampleRate: 16000, channels: 1, interleaved: false),
                  let buffer = AVAudioPCMBuffer(pcmFormat: format,
                    frameCapacity: AVAudioFrameCount(pcm.count / 2)),
                  let dst = buffer.int16ChannelData?[0] else {
                completion(.failure(Failure.invalidPCM)); return
            }
            guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "it-IT")),
                  recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
                completion(.failure(Failure.offlineRecognitionUnavailable)); return
            }
            buffer.frameLength = AVAudioFrameCount(pcm.count / 2)
            pcm.withUnsafeBytes { src in
                if let ptr = src.baseAddress { memcpy(dst, ptr, pcm.count) }
            }
            self.epoch &+= 1
            let token = self.epoch
            self.recognitionFinish = completion
            self.activeRecognizer = recognizer
            let req = SFSpeechAudioBufferRecognitionRequest()
            req.requiresOnDeviceRecognition = true
            req.shouldReportPartialResults = false
            self.recognition = recognizer.recognitionTask(with: req) { result, error in
                self.queue.async {
                    guard token == self.epoch, self.recognitionFinish != nil else { return }
                    if let error = error { self.endRecognition(.failure(error)); return }
                    guard let result = result, result.isFinal else { return }
                    let text = result.bestTranscription.formattedString.trimmingCharacters(in: .whitespacesAndNewlines)
                    self.endRecognition(text.isEmpty ? .failure(Failure.emptyTranscript) : .success(text))
                }
            }
            req.append(buffer)
            req.endAudio()
            self.queue.asyncAfter(deadline: .now()+18) {
                guard token == self.epoch, self.recognitionFinish != nil else { return }
                self.endRecognition(.failure(Failure.timeout))
            }
        }
    }

    private func endRecognition(_ result: Result<String,Error>) {
        let callback = recognitionFinish
        recognitionFinish = nil
        recognition?.cancel()
        recognition = nil
        activeRecognizer = nil
        callback?(result)
    }

    /// Synthesizes reply in Italian into the watch PCM format. Only an AI-generated
    /// system voice is used; this does not impersonate the personal Dot voice.
    func synthesize(_ text: String, completion: @escaping (Result<Data,Error>) -> Void) {
        queue.async {
            guard self.recognitionFinish == nil, !self.synthesizing else {
                completion(.failure(Failure.busy)); return
            }
            let bounded = String(text.prefix(900)).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !bounded.isEmpty else { completion(.failure(Failure.synthesis)); return }
            self.synthesizing = true
            self.speechFinish = completion
            self.epoch &+= 1
            let token = self.epoch
            let collector = SpeechCollector()
            let utterance = AVSpeechUtterance(string: bounded)
            utterance.voice = AVSpeechSynthesisVoice(language: "it-IT")
            utterance.rate = AVSpeechUtteranceDefaultSpeechRate
            DispatchQueue.main.async {
                self.synthesizer.write(utterance) { raw in
                    guard let pcm = raw as? AVAudioPCMBuffer else { return }
                    // Copy while callback-owned storage is valid.
                    let ended = pcm.frameLength == 0
                    let copied = ended ? nil : SpeechCollector.copy(pcm)
                    self.queue.async {
                        guard self.epoch == token, self.synthesizing else { return }
                        if ended {
                            do {
                                let result = try collector.finish()
                                self.endSpeech(.success(result))
                            } catch { self.endSpeech(.failure(error)) }
                            return
                        }
                        guard let copied = copied else { self.endSpeech(.failure(Failure.synthesis)); return }
                        do { try collector.append(copied) }
                        catch { self.endSpeech(.failure(error)) }
                    }
                }
            }
            self.queue.asyncAfter(deadline: .now()+35) {
                guard self.epoch == token, self.synthesizing else { return }
                self.endSpeech(.failure(Failure.timeout))
            }
        }
    }

    private func endSpeech(_ result: Result<Data,Error>) {
        let callback = speechFinish
        speechFinish = nil
        synthesizing = false
        if case .failure = result {
            DispatchQueue.main.async { self.synthesizer.stopSpeaking(at: .immediate) }
        }
        callback?(result)
    }

    func cancel() {
        queue.async {
            self.epoch &+= 1
            if self.recognitionFinish != nil { self.endRecognition(.failure(Failure.cancelled)) }
            if self.synthesizing { self.endSpeech(.failure(Failure.cancelled)) }
        }
    }
}

/// Accumulate bounded source speech buffers and resample once so chunk boundaries
/// don't restart the converter. No audio files or recording are kept on disk.
private final class SpeechCollector {
    private var buffers: [AVAudioPCMBuffer] = []
    private var frameCount: AVAudioFrameCount = 0
    private var format: AVAudioFormat?

    static func copy(_ source: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard source.frameLength > 0,
              let target = AVAudioPCMBuffer(pcmFormat: source.format, frameCapacity: source.frameLength) else { return nil }
        target.frameLength = source.frameLength
        let src = UnsafeMutableAudioBufferListPointer(source.mutableAudioBufferList)
        let dst = UnsafeMutableAudioBufferListPointer(target.mutableAudioBufferList)
        guard src.count == dst.count else { return nil }
        for i in 0..<src.count {
            guard let a=src[i].mData, let b=dst[i].mData, src[i].mDataByteSize <= dst[i].mDataByteSize else { return nil }
            memcpy(b,a,Int(src[i].mDataByteSize))
            dst[i].mDataByteSize=src[i].mDataByteSize
        }
        return target
    }

    func append(_ b: AVAudioPCMBuffer) throws {
        if let f=format, f != b.format { throw DexSpeech.Failure.conversion }
        format=b.format
        let capacity = b.format.sampleRate*60
        guard Double(frameCount)+Double(b.frameLength)<=capacity else { throw DexSpeech.Failure.synthesis }
        frameCount+=b.frameLength
        buffers.append(b)
    }

    func finish() throws -> Data {
        guard let format=format, frameCount>0, format.channelCount==1,
              let target=AVAudioFormat(commonFormat:.pcmFormatInt16,sampleRate:16000,channels:1,interleaved:false),
              let converter=AVAudioConverter(from:format,to:target) else { throw DexSpeech.Failure.conversion }
        // Assemble into one contiguous mono PCM buffer so the converter can consume it in order.
        guard let whole=AVAudioPCMBuffer(pcmFormat:format,frameCapacity:frameCount) else { throw DexSpeech.Failure.conversion }
        whole.frameLength=frameCount
        let dst=UnsafeMutableAudioBufferListPointer(whole.mutableAudioBufferList)
        guard dst.count==1, let dstBytes=dst[0].mData else { throw DexSpeech.Failure.conversion }
        var offset=0
        for b in buffers {
            let sl=UnsafeMutableAudioBufferListPointer(b.mutableAudioBufferList)
            guard sl.count==1,let ptr=sl[0].mData else { throw DexSpeech.Failure.conversion }
            let bytes=Int(sl[0].mDataByteSize)
            guard bytes<=Int(dst[0].mDataByteSize)-offset else { throw DexSpeech.Failure.conversion }
            memcpy(dstBytes.advanced(by:offset),ptr,bytes);offset+=bytes
        }
        let count=AVAudioFrameCount(ceil(Double(frameCount)*16000/format.sampleRate)+128)
        guard let output=AVAudioPCMBuffer(pcmFormat:target,frameCapacity:count) else { throw DexSpeech.Failure.conversion }
        var supplied=false
        var error:NSError?
        let status=converter.convert(to:output,error:&error) { _, flag in
            if supplied { flag.pointee = .endOfStream; return nil }
            supplied=true;flag.pointee = .haveData;return whole
        }
        guard error==nil, status != .error, output.frameLength>0, let p=output.int16ChannelData?[0] else {
            throw DexSpeech.Failure.conversion
        }
        return Data(bytes:p,count:Int(output.frameLength)*2)
    }
}
