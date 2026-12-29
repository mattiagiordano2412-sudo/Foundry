import Foundation

/// Explicit, asynchronous owner-controlled HTTPS relay. No OpenAI key or ChatGPT
/// credentials in this client. Only the server may invoke the Responses API.
public final class DexResponsesEngine: NSObject, DexAnswerEngine, DexDeliveredContextEngine, URLSessionDataDelegate, URLSessionTaskDelegate {
    public enum Failure: Error { case invalidSetup, invalidText, busy, stopped, unavailable, invalidReply, timeout }
    private struct Outgoing: Encodable { let request_id: String; let transcript: String; let version = 1 }
    private struct Pair: Encodable {let question:String;let answer:String;var bytes:Int{question.utf8.count+answer.utf8.count}}
    private struct OutgoingContext: Encodable {let request_id:String;let transcript:String;let history:[Pair];let version=2}
    private struct Incoming: Decodable { let request_id: String; let text: String; let version: Int }
    private let endpoint: URL
    private let contextEnabled:Bool
    private var history:[Pair]=[]
    private var pendingPair:Pair?
    private var pendingQuestion:String?
    private var relayToken: String
    private var session: URLSession?
    private var current: URLSessionDataTask?
    private var requestID: String?
    private var completion: ((Result<String,Error>) -> Void)?
    private var responseData = Data()
    private var timer: DispatchWorkItem?
    private var stopped = false
    private var turns = 0
    private let maxTurns = 10
    private let maxReplyBytes = 8192
    private let timeout: TimeInterval = 30

    public convenience init(endpoint: String, relayToken: String, ownerApproved: Bool, contextConsent:Bool=false) throws {
        try self.init(endpoint: endpoint, relayToken: relayToken, ownerApproved: ownerApproved, contextConsent:contextConsent,configuration: .ephemeral)
    }
    init(endpoint: String, relayToken: String, ownerApproved: Bool, contextConsent:Bool=false,configuration: URLSessionConfiguration) throws {
        dispatchPrecondition(condition: .onQueue(.main))
        guard ownerApproved, let parts = URLComponents(string: endpoint), parts.scheme == "https",
              let host = parts.host, !host.isEmpty, parts.user == nil, parts.password == nil, parts.query == nil,
              parts.fragment == nil, parts.path == "/v1/dex-answer", let url = parts.url,
              relayToken.hasPrefix("dr1_"), relayToken.utf8.count == 47,
              relayToken.utf8.dropFirst(4).allSatisfy({ (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95 }) else { throw Failure.invalidSetup }
        self.endpoint = url; self.relayToken = relayToken;self.contextEnabled=contextConsent
        super.init()
        configuration.urlCache = nil; configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpCookieStorage = nil; configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil; configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout; configuration.waitsForConnectivity = false
        session = URLSession(configuration: configuration, delegate: self, delegateQueue: .main)
    }
    public func answer(_ transcript: String, completion: @escaping (Result<String,Error>) -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !stopped, turns < maxTurns, let s = session else { completion(.failure(Failure.stopped)); return }
        guard current == nil && pendingPair == nil else { completion(.failure(Failure.busy)); return }
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.utf8.count <= 2048,
              text.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) || $0.value == 10 }) else { completion(.failure(Failure.invalidText)); return }
        let id = UUID().uuidString.lowercased()
        var req = URLRequest(url: endpoint, timeoutInterval: timeout)
        req.httpMethod = "POST"; req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        req.setValue("Bearer " + relayToken, forHTTPHeaderField: "Authorization")
        do {
            let encoder=JSONEncoder()
            if contextEnabled {
                // No partial/truncated old text. Drop oldest complete pairs
                // if JSON escaping causes the owner's fixed body cap to exceed.
                var selected=history
                var encoded=try encoder.encode(OutgoingContext(request_id:id,transcript:text,history:selected))
                while encoded.count>8192 && !selected.isEmpty {selected.removeFirst();encoded=try encoder.encode(OutgoingContext(request_id:id,transcript:text,history:selected))}
                guard encoded.count<=8192 else {completion(.failure(Failure.invalidText));return}
                req.httpBody=encoded;history=selected;pendingQuestion=text
            } else {req.httpBody=try encoder.encode(Outgoing(request_id:id,transcript:text))}
        } catch {completion(.failure(Failure.invalidText));return}
        turns += 1; requestID = id; self.completion = completion
        responseData.removeAll(keepingCapacity: false)
        let task = s.dataTask(with: req); current = task
        let t = DispatchWorkItem { [weak self] in
            guard let self = self, self.requestID == id else { return }
            self.finish(.failure(Failure.timeout), terminal: true)
        }
        timer = t; DispatchQueue.main.asyncAfter(deadline: .now()+timeout, execute: t)
        task.resume()
    }
    public func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        // Never forward the dedicated relay token or transcript to a redirect.
        completionHandler(nil)
        if self.session === session && current === task { finish(.failure(Failure.unavailable), terminal: true) }
    }
    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse, completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard self.session === session, current === dataTask, let http = response as? HTTPURLResponse,
              http.statusCode == 200, http.url == endpoint, http.mimeType == "application/json",
              http.expectedContentLength < 0 || http.expectedContentLength <= Int64(maxReplyBytes) else {
            completionHandler(.cancel)
            if self.session === session && current === dataTask { finish(.failure(Failure.unavailable), terminal: true) }
            return
        }
        completionHandler(.allow)
    }
    public func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard self.session === session && current === dataTask else { return }
        guard data.count <= maxReplyBytes - responseData.count else { finish(.failure(Failure.invalidReply), terminal: true); return }
        responseData.append(data)
    }
    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard self.session === session, current === task else { return }
        guard error == nil, let reply = try? JSONDecoder().decode(Incoming.self, from: responseData), reply.version == (contextEnabled ? 2 : 1),
              reply.request_id == requestID, !reply.text.isEmpty, reply.text.count <= 900, reply.text.utf8.count <= 3600,
              reply.text.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) || $0.value == 10 }) else { finish(.failure(Failure.invalidReply), terminal: true); return }
        let text = reply.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { finish(.failure(Failure.invalidReply), terminal: true); return }
        if contextEnabled,let question=pendingQuestion {pendingPair=Pair(question:question,answer:text)}
        finish(.success(text), terminal: false)
    }
    private func finish(_ result: Result<String,Error>, terminal: Bool) {
        dispatchPrecondition(condition: .onQueue(.main))
        let callback = completion; completion = nil; requestID = nil
        timer?.cancel(); timer = nil;pendingQuestion=nil
        let task = current; current = nil
        if terminal {
            stopped = true; relayToken = ""; history.removeAll();pendingPair=nil;task?.cancel()
            session?.invalidateAndCancel(); session = nil
        }
        responseData.resetBytes(in: responseData.startIndex..<responseData.endIndex)
        responseData.removeAll(keepingCapacity: false)
        callback?(result)
    }
    /// Only the qualified multi-turn watch callback invokes this, after a
    /// fresh authenticated START proves its prior turn was completely retired.
    /// Never commit merely on an HTTP answer or on media upload alone.
    func confirmPriorTurnRetired(){
        dispatchPrecondition(condition: .onQueue(.main))
        guard contextEnabled,!stopped,current==nil,let pair=pendingPair else{return}
        pendingPair=nil;history.append(pair)
        while history.count>2 || history.reduce(0,{$0+$1.bytes})>4096 {history.removeFirst()}
    }
    func discardPendingContext(){
        dispatchPrecondition(condition: .onQueue(.main))
        pendingPair=nil
    }
    public func cancel() {
        dispatchPrecondition(condition: .onQueue(.main))
        finish(.failure(Failure.stopped), terminal: true)
    }
}
