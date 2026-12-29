import Foundation
import XCTest
@testable import DexLinkBluetooth

/// Foundation may remove the request body/stream before URLProtocol receives it.
/// Capture the actual immutable outgoing URLRequest immediately before dataTask.
/// All responses still flow through the real URLSession delegate and parser.
private final class RelayFixture {
    enum Mode { case good, wrongID, tooLarge, fail, silent, wrongMIME, wrongStatus }
    static let shared = RelayFixture()
    private let lock = NSLock()
    private var mode = Mode.good
    private var captured: URLRequest?
    private var count = 0
    private var issue: String?
    func reset(_ mode: Mode) {
        lock.lock(); defer { lock.unlock() }
        self.mode = mode; captured = nil; count = 0; issue = nil
    }
    func record(_ request: URLRequest) {
        lock.lock(); defer { lock.unlock() }; captured = request
    }
    func begin() -> (Mode, URLRequest?) {
        lock.lock(); defer { lock.unlock() }; count += 1; return (mode,captured)
    }
    func fail(_ reason: String) {
        lock.lock(); defer { lock.unlock() }; issue = reason
    }
    func state() -> (Int, String?) {
        lock.lock(); defer { lock.unlock() }; return (count,issue)
    }
}
private final class RelayURLProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        let (mode,captured) = RelayFixture.shared.begin()
        func reject(_ message: String) {
            RelayFixture.shared.fail(message)
            client?.urlProtocol(self,didFailWithError:URLError(.badServerResponse))
        }
        guard let original = captured, let url = original.url,
              url.absoluteString == "https://relay.example.invalid/v1/dex-answer",
              request.url == url, original.httpMethod == "POST", request.httpMethod == "POST",
              original.value(forHTTPHeaderField:"Content-Type") == "application/json",
              original.value(forHTTPHeaderField:"Accept") == "application/json",
              original.value(forHTTPHeaderField:"Cache-Control") == "no-store",
              original.value(forHTTPHeaderField:"Authorization") == "Bearer dr1_" + String(repeating:"A",count:43),
              let body = original.httpBody,
              let payload = try? JSONSerialization.jsonObject(with: body) as? [String:Any],
              Set(payload.keys) == Set(["version","request_id","transcript"]),
              payload["version"] as? Int == 1, payload["transcript"] as? String == "ciao",
              let id = payload["request_id"] as? String, id == id.lowercased(),
              let uuid = UUID(uuidString:id), uuid.uuidString.lowercased() == id
        else { reject("outgoing request missing or wrong URL/method/headers/body/UUID"); return }
        if mode == .silent { return }
        if mode == .fail { client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet)); return }
        let response = HTTPURLResponse(url: url, statusCode: mode == .wrongStatus ? 503 : 200,
             httpVersion: "HTTP/1.1", headerFields: ["Content-Type":mode == .wrongMIME ? "text/plain" : "application/json"])!
        let result: Data
        if mode == .tooLarge { result = Data(repeating: 65, count: 8193) }
        else { result = try! JSONSerialization.data(withJSONObject: ["version":1,"request_id":mode == .wrongID ? UUID().uuidString : id,"text":"Risposta mock"]) }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: result)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@MainActor final class DexResponsesEngineTests: XCTestCase {
    private let endpoint = "https://relay.example.invalid/v1/dex-answer"
    private let token = "dr1_" + String(repeating:"A",count:43)
    private func engine(_ mode: RelayFixture.Mode = .good) throws -> DexResponsesEngine {
        RelayFixture.shared.reset(mode)
        let c = URLSessionConfiguration.ephemeral; c.protocolClasses = [RelayURLProtocol.self]
        return try DexResponsesEngine(endpoint:endpoint,relayToken:token,ownerApproved:true,configuration:c,
            observeRequest: { RelayFixture.shared.record($0) })
    }
    private func assertFailure(_ result: Result<String,Error>, _ expected: DexResponsesEngine.Failure, file: StaticString = #filePath, line: UInt = #line) {
        switch result {
        case .success: XCTFail("unexpected success",file:file,line:line)
        case .failure(let error):
            XCTAssertEqual(error as? DexResponsesEngine.Failure,expected,file:file,line:line)
        }
    }
    private func assertFixture(_ count: Int = 1, file: StaticString = #filePath, line: UInt = #line) {
        let (observed,issue) = RelayFixture.shared.state()
        XCTAssertEqual(observed,count,file:file,line:line)
        XCTAssertNil(issue,file:file,line:line)
    }
    func testInvalidConsentAndHTTPSAndRejectOpenAIKey() throws {
        XCTAssertThrowsError(try DexResponsesEngine(endpoint:endpoint,relayToken:token,ownerApproved:false))
        XCTAssertThrowsError(try DexResponsesEngine(endpoint:"http://relay.example.invalid/v1/dex-answer",relayToken:token,ownerApproved:true))
        XCTAssertThrowsError(try DexResponsesEngine(endpoint:endpoint,relayToken:"sk-example",ownerApproved:true))
        XCTAssertThrowsError(try DexResponsesEngine(endpoint:endpoint+"?q=1",relayToken:token,ownerApproved:true))
    }
    func testMockCorrelatedReply() async throws {
        let e = try engine(); defer { e.cancel() }; let done=expectation(description:"mock")
        e.answer("ciao") { result in
            XCTAssertTrue(Thread.isMainThread)
            switch result {
            case .success(let text): XCTAssertEqual(text,"Risposta mock")
            case .failure(let error): XCTFail("expected correlated mock; received \(error)")
            }
            done.fulfill()
        }
        await fulfillment(of:[done],timeout:5); assertFixture()
    }
    private func rejected(_ mode: RelayFixture.Mode, expected: DexResponsesEngine.Failure) async throws {
        let e=try engine(mode); defer { e.cancel() }; let done=expectation(description:"rejected")
        e.answer("ciao") { result in self.assertFailure(result,expected); done.fulfill() }
        await fulfillment(of:[done],timeout:5)
        e.answer("retry") { result in self.assertFailure(result,.stopped) }
        assertFixture()
    }
    func testWrongIDAndNoRetry() async throws { try await rejected(.wrongID, expected:.invalidReply) }
    func testOversizedResponseAndNoRetry() async throws { try await rejected(.tooLarge, expected:.invalidReply) }
    func testWrongMIME() async throws { try await rejected(.wrongMIME, expected:.unavailable) }
    func testWrongStatus() async throws { try await rejected(.wrongStatus, expected:.unavailable) }
    func testCancelAndOnlyOnePending() async throws {
        let e=try engine(.silent); var count=0
        e.answer("ciao") { result in self.assertFailure(result,.stopped); count+=1 }
        e.answer("secondo") { result in self.assertFailure(result,.busy) }
        e.cancel(); e.cancel(); XCTAssertEqual(count,1)
    }
    func testInputBoundsNoRequest() throws {
        let e=try engine(); defer { e.cancel() }
        e.answer(String(repeating:"é",count:1025)) { result in self.assertFailure(result,.invalidText) }
        assertFixture(0)
    }
}
