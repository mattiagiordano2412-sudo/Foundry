import Foundation

/// Explicit, asynchronous owner-controlled HTTPS relay. No OpenAI key or ChatGPT
/// credentials in this client. Only the server may invoke the Responses API.
public final class DexResponsesEngine: NSObject, DexAnswerEngine, URLSessionDataDelegate, URLSessionTaskDelegate {
    public enum Failure: Error, Equatable { case invalidSetup, invalidText, busy, stopped, unavailable, invalidReply, timeout }
    private struct Outgoing: Encodable { let request_id: String; let transcript: String; let version = 1 }
    private struct Incoming: Decodable { let request_id: String; let text: String; let version: Int }
    private let endpoint: URL
    // Internal test-only observation seam, immediately before Foundation converts the
    // request to a URLSession task. Does not replace or mutate the production request.
    private let observeRequest: ((URLRequest) -> Void)?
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

    public convenience init(endpoint: String, relayToken: String, ownerApproved: Bool) throws {
        try self.init(endpoint: endpoint, relayToken: relayToken, ownerApproved: ownerApproved, configuration: .ephemeral)
    }
    init(endpoint: String, relayToken: String, ownerApproved: Bool, configuration: URLSessionConfiguration, observeRequest: ((URLRequest) -> Void)? = nil) throws {
        dispatchPrecondition(condition: .onQueue(.main))
        guard ownerApproved, let parts = URLComponents(string: endpoint), parts.scheme == "https",
              let host = parts.host, !host.isEmpty, parts.user == nil, parts.password == nil, parts.query == nil,
              parts.fragment == nil, parts.path == "/v1/dex-answer", let url = parts.url,
              relayToken.hasPrefix("dr1_"), relayToken.utf8.count == 47,
              relayToken.utf8.dropFirst(4).allSatisfy({ (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95 }) else { throw Failure.invalidSetup }
        self.endpoint = url; self.relayToken = relayToken; self.observeRequest = observeRequest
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
        guard current == nil else { completion(.failure(Failure.busy)); return }
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.utf8.count <= 2048,
              text.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) || $0.value == 10 }) else { completion(.failure(Failure.invalidText)); return }
        let id = UUID().uuidString.lowercased()
        var req = URLRequest(url: endpoint, timeoutInterval: timeout)
        req.httpMethod = "POST"; req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("no-store", forHTTPHeaderField: "Cache-Control")
        req.setValue("Bearer " + relayToken, forHTTPHeaderField: "Authorization")
        do { req.httpBody = try JSONEncoder().encode(Outgoing(request_id: id, transcript: text)) }
        catch { completion(.failure(Failure.invalidText)); return }
        turns += 1; requestID = id; self.completion = completion
        responseData.removeAll(keepingCapacity: false)
        observeRequest?(req)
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
        guard error == nil, let reply = try? JSONDecoder().decode(Incoming.self, from: responseData), reply.version == 1,
              reply.request_id == requestID, !reply.text.isEmpty, reply.text.count <= 900, reply.text.utf8.count <= 3600,
              reply.text.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) || $0.value == 10 }) else { finish(.failure(Failure.invalidReply), terminal: true); return }
        let text = reply.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { finish(.failure(Failure.invalidReply), terminal: true); return }
        finish(.success(text), terminal: false)
    }
    private func finish(_ result: Result<String,Error>, terminal: Bool) {
        dispatchPrecondition(condition: .onQueue(.main))
        let callback = completion; completion = nil; requestID = nil
        timer?.cancel(); timer = nil
        let task = current; current = nil
        if terminal {
            stopped = true; relayToken = ""; task?.cancel()
            session?.invalidateAndCancel(); session = nil
        }
        responseData.resetBytes(in: responseData.startIndex..<responseData.endIndex)
        responseData.removeAll(keepingCapacity: false)
        callback?(result)
    }
    public func cancel() {
        dispatchPrecondition(condition: .onQueue(.main))
        finish(.failure(Failure.stopped), terminal: true)
    }
}
