import Foundation
import XCTest
@testable import DexLinkBluetooth

private final class RelayURLProtocol: URLProtocol {
    enum Mode { case good, wrongID, tooLarge, fail, silent }
    static var mode = Mode.good
    static var observed = 0
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        Self.observed += 1
        if Self.mode == .silent { return }
        if Self.mode == .fail { client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet)); return }
        guard let url = request.url, let body = request.httpBody, let payload = try? JSONSerialization.jsonObject(with: body) as? [String:Any], let id = payload["request_id"] as? String else { client?.urlProtocol(self,didFailWithError:URLError(.badServerResponse)); return }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type":"application/json"])!
        let result: Data
        if Self.mode == .tooLarge { result = Data(repeating: 65, count: 8193) }
        else { result = try! JSONSerialization.data(withJSONObject: ["version":1,"request_id":Self.mode == .wrongID ? UUID().uuidString : id,"text":"Risposta mock"]) }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: result)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}

@MainActor final class DexResponsesEngineTests: XCTestCase {
    private let endpoint = "https://relay.example.invalid/v1/dex-answer"
    private let token = "dr1_" + String(repeating:"A",count:43)
    private func engine(_ mode: RelayURLProtocol.Mode = .good) throws -> DexResponsesEngine {
        RelayURLProtocol.mode = mode; RelayURLProtocol.observed = 0
        let c = URLSessionConfiguration.ephemeral; c.protocolClasses = [RelayURLProtocol.self]
        return try DexResponsesEngine(endpoint:endpoint,relayToken:token,ownerApproved:true,configuration:c)
    }
    func testInvalidConsentAndHTTPSAndRejectOpenAIKey() throws {
        XCTAssertThrowsError(try DexResponsesEngine(endpoint:endpoint,relayToken:token,ownerApproved:false))
        XCTAssertThrowsError(try DexResponsesEngine(endpoint:"http://relay.example.invalid/v1/dex-answer",relayToken:token,ownerApproved:true))
        XCTAssertThrowsError(try DexResponsesEngine(endpoint:endpoint,relayToken:"sk-example",ownerApproved:true))
        XCTAssertThrowsError(try DexResponsesEngine(endpoint:endpoint+"?q=1",relayToken:token,ownerApproved:true))
    }
    func testMockCorrelatedReply() async throws {
        let e = try engine(); defer { e.cancel() }; let done=expectation(description:"mock")
        e.answer("ciao") { result in XCTAssertTrue(Thread.isMainThread); XCTAssertEqual(try? result.get(), "Risposta mock"); done.fulfill() }
        await fulfillment(of:[done],timeout:5); XCTAssertEqual(RelayURLProtocol.observed,1)
    }
    func testWrongIDAndNoRetry() async throws {
        let e=try engine(.wrongID); defer { e.cancel() }; let done=expectation(description:"rejected")
        e.answer("ciao") { result in XCTAssertNil(try? result.get()); done.fulfill() }
        await fulfillment(of:[done],timeout:5)
        e.answer("retry") { result in XCTAssertNil(try? result.get()) }
        XCTAssertEqual(RelayURLProtocol.observed,1)
    }
    func testOversizedResponseAndNoRetry() async throws {
        let e=try engine(.tooLarge); defer { e.cancel() }; let done=expectation(description:"rejected")
        e.answer("ciao") { result in XCTAssertNil(try? result.get()); done.fulfill() }
        await fulfillment(of:[done],timeout:5)
        e.answer("retry") { result in XCTAssertNil(try? result.get()) }; XCTAssertEqual(RelayURLProtocol.observed,1)
    }
    func testCancelAndOnlyOnePending() async throws {
        let e=try engine(.silent); var count=0
        e.answer("ciao") { result in XCTAssertNil(try? result.get()); count+=1 }
        e.answer("secondo") { result in XCTAssertNil(try? result.get()) }
        e.cancel(); e.cancel(); XCTAssertEqual(count,1)
    }
    func testInputBoundsNoRequest() throws {
        let e=try engine(); defer { e.cancel() }
        e.answer(String(repeating:"é",count:1025)) { result in XCTAssertNil(try? result.get()) }
        XCTAssertEqual(RelayURLProtocol.observed,0)
    }
}
