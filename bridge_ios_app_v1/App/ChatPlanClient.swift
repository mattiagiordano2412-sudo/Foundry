import Foundation

/// Official Sign in with ChatGPT plan-sharing inference client, not the personal
/// Dot API. Only an access token issued to an authenticated, eligible project
/// with approved plan-use scope may be supplied. The caller owns authorization
/// and Keychain-backed storage. No credentials in this source.
final class ChatPlanClient {
    struct Model: Decodable { let slug: String; let display_name: String; let visibility: String }
    private struct Catalog: Decodable { let models: [Model] }
    struct Message: Codable { let role: String; let content: String }
    enum Failure: Error {
        case noGrant, badHTTP(Int), wrongModel, failed, incomplete, usageLimit, malformed
    }
    private let session: URLSession
    private let token: () async throws -> String
    init(token: @escaping () async throws -> String) {
        self.token = token
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 25
        config.timeoutIntervalForResource = 35
        config.httpCookieStorage = nil
        config.urlCache = nil
        self.session = URLSession(configuration: config)
    }
    private func request(path: String) async throws -> URLRequest {
        let access = try await token()
        guard !access.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { throw Failure.noGrant }
        var r = URLRequest(url:URL(string:"https://api.openai.com/v1/"+path)!)
        r.setValue("Bearer "+access,forHTTPHeaderField:"Authorization")
        return r
    }
    func models() async throws -> [Model] {
        let r = try await request(path:"models")
        let (data,response) = try await session.data(for:r)
        guard let h=response as? HTTPURLResponse else { throw Failure.malformed }
        guard h.statusCode==200 else { throw Failure.badHTTP(h.statusCode) }
        return try JSONDecoder().decode(Catalog.self,from:data).models.filter { $0.visibility=="list" }
    }
    /// Model slug must come from the current selected account's model catalog.
    /// Keep a small conversation history on device; do not use previous_response_id.
    func answer(model: Model,history:[Message],question:String) async throws -> String {
        guard model.visibility=="list", !question.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { throw Failure.wrongModel }
        var r = try await request(path:"responses")
        r.httpMethod="POST"
        r.setValue("application/json",forHTTPHeaderField:"Content-Type")
        r.setValue("text/event-stream",forHTTPHeaderField:"Accept")
        let validHistory=Array(history.suffix(24)).filter { $0.role=="user" || $0.role=="assistant" }
        var entries=validHistory.map { ["role":$0.role,"content":String($0.content.prefix(4000))] }
        entries.append(["role":"user","content":String(question.prefix(4000))])
        r.httpBody=try JSONSerialization.data(withJSONObject:[
            "model":model.slug,"input":entries,"store":false,"stream":true,
            "instructions":"Sei l’assistente AI del prototipo DexOS. Rispondi in italiano, in modo breve e naturale, senza fingere di essere il Dot personale o di accedere alla sua chat."
        ])
        let (bytes,response)=try await session.bytes(for:r)
        guard let h=response as? HTTPURLResponse else { throw Failure.malformed }
        guard h.statusCode==200 else { throw h.statusCode==429 ? Failure.usageLimit : Failure.badHTTP(h.statusCode) }
        var parser=PlanStream()
        for try await line in bytes.lines {
            try Task.checkCancellation()
            try parser.consume(line)
            if parser.finished { break }
        }
        return try parser.result()
    }
    func close() { session.invalidateAndCancel() }
}

/// SSE protocol (including multi-line data and terminal event). No partially
/// generated reply is usable until response.completed.
struct PlanStream {
    private var dataLines:[String]=[]
    private var text=""
    private(set) var finished=false
    mutating func consume(_ line:String) throws {
        if line.hasPrefix("data:") {
            guard dataLines.reduce(0,{$0+$1.utf8.count})+line.utf8.count<262144 else { throw ChatPlanClient.Failure.malformed }
            dataLines.append(String(line.dropFirst(5)).trimmingCharacters(in:.whitespaces))
        } else if line.isEmpty { try dispatch() }
    }
    private mutating func dispatch() throws {
        guard !dataLines.isEmpty else { return }
        let raw=dataLines.joined(separator:"\n");dataLines.removeAll()
        guard let json=try JSONSerialization.jsonObject(with:Data(raw.utf8)) as? [String:Any],
              let type=json["type"] as? String else { throw ChatPlanClient.Failure.malformed }
        switch type {
        case "response.output_text.delta":
            guard let delta=json["delta"] as? String, text.utf8.count+delta.utf8.count<16000 else { throw ChatPlanClient.Failure.malformed }
            text+=delta
        case "response.completed":
            if let response=json["response"] as? [String:Any], let status=response["status"] as? String, status != "completed" {
                throw ChatPlanClient.Failure.incomplete
            }
            finished=true
        case "response.failed","response.incomplete","error":
            let response=json["response"] as? [String:Any]
            let error=(response?["error"] as? [String:Any]) ?? (json["error"] as? [String:Any])
            let code=error?["code"] as? String
            if code=="subscription_sharing_usage_limit_exceeded" || code=="subscription_sharing_usage_unavailable" { throw ChatPlanClient.Failure.usageLimit }
            throw ChatPlanClient.Failure.failed
        default: break
        }
    }
    mutating func result() throws -> String {
        if !finished { try dispatch() }
        guard finished,!text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else { throw ChatPlanClient.Failure.incomplete }
        return text
    }
}
