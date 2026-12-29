import XCTest
@testable import DexAsyncRelay

private final class FakeTransport: RelayTransport {
    var requests: [RelayRequest] = []
    var cancelled: [UUID] = []
    var receiptCallback: ((Result<RelayReceipt, Error>) -> Void)?
    var replyCallback: ((RelayReply) -> Void)?
    func submit(_ request: RelayRequest, receipt: @escaping (Result<RelayReceipt, Error>) -> Void, reply: @escaping (RelayReply) -> Void) {
        requests.append(request); receiptCallback = receipt; replyCallback = reply
    }
    func cancelObservation(_ requestID: UUID) { cancelled.append(requestID) }
}
private final class FakeVerifier: RelayProviderVerifier {
    var validReceipt = true
    var validReply = true
    func verifiesReceipt(_ receipt: RelayReceipt, for request: RelayRequest) -> Bool { validReceipt }
    func verifiesReply(_ reply: RelayReply, for request: RelayRequest, receipt: RelayReceipt) -> Bool { validReply }
}
@MainActor final class DexAsyncRelayTests: XCTestCase {
    private struct Fixture {
        let owner = UUID()
        let transport = FakeTransport()
        let verifier = FakeVerifier()
        let now = Clock()
        let ownerAddress = "owner@example.invalid"
        let dexAddress = "dex@dotmail.com"
        let engine: DexAsyncRelayEngine
        init(id: UUID? = nil) {
            let clock = now
            engine = DexAsyncRelayEngine(transport: transport, verifier: verifier, ttl: 30, clock: { clock.time }, requestID: { id ?? UUID() })
        }
        func enable(approved: Bool = true, verified: Bool = true) throws {
            try engine.enable(RelayConsent(ownerID: owner, ownerAddress: ownerAddress, dexAddress: dexAddress, ownerAddressVerified: verified, explicitlyApproved: approved))
        }
        func receipt(thread: String = "thread1", ownerID: UUID? = nil, sender: String? = nil, id: UUID? = nil, messageID: String = "message1") -> RelayReceipt {
            let req = transport.requests.last!
            return RelayReceipt(requestID: id ?? req.id, ownerID: ownerID ?? owner, sender: sender ?? ownerAddress, recipient: dexAddress, threadID: thread, messageID: messageID)
        }
        func reply(thread: String = "thread1", sender: String? = nil, recipient: String? = nil, ownerID: UUID? = nil, id: UUID? = nil, responseID: String = "message2", inReplyTo: String = "message1", text: String = "Risposta verificata", time: Date? = nil) -> RelayReply {
            let req = transport.requests.last!
            return RelayReply(requestID: id ?? req.id, ownerID: ownerID ?? owner, sender: sender ?? dexAddress, recipient: recipient ?? ownerAddress, threadID: thread, messageID: responseID, inReplyTo: inReplyTo, receivedAt: time ?? now.time, text: text)
        }
    }
    private final class Clock { var time = Date(timeIntervalSince1970: 1000) }
    private func drain() async { await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in DispatchQueue.main.async { c.resume() } } }
    private func failure(_ result: Result<String,Error>?) -> RelayFailure? {
        if case .failure(let error)? = result { return error as? RelayFailure }; return nil
    }
    func testDisabledAndConsent() throws {
        let f = Fixture(); var result: Result<String,Error>?
        f.engine.answer("ciao") { result = $0 }; XCTAssertEqual(failure(result), .unavailable)
        XCTAssertThrowsError(try f.enable(approved: false)); XCTAssertThrowsError(try f.enable(verified: false)); XCTAssertTrue(f.transport.requests.isEmpty)
    }
    func testSingleFlightAndBounds() throws {
        let f = Fixture(); try f.enable(); var result: Result<String,Error>?
        f.engine.answer(String(repeating:"é", count:1025)) { result = $0 }; XCTAssertEqual(failure(result), .invalidText)
        f.engine.answer("\n ") { result = $0 }; XCTAssertEqual(failure(result), .invalidText)
        f.engine.answer("  ciao  ") { _ in }; f.engine.answer("altro") { result = $0 }
        XCTAssertEqual(failure(result), .busy); XCTAssertEqual(f.transport.requests.count, 1); XCTAssertEqual(f.transport.requests[0].transcript, "ciao")
        f.engine.cancel()
    }
    func testMainQueueAuthenticatedCorrelationAndReplay() async throws {
        let f = Fixture(); try f.enable(); var answers: [String] = []
        f.engine.answer("ciao") { result in XCTAssertTrue(Thread.isMainThread); if case .success(let answer) = result { answers.append(answer) } }
        let receipt = f.receipt(); f.transport.receiptCallback?(.success(receipt)); await drain()
        let reply = f.reply(); f.transport.replyCallback?(reply); f.transport.replyCallback?(reply); await drain()
        XCTAssertEqual(answers, ["Risposta verificata"]); XCTAssertEqual(f.transport.cancelled, [receipt.requestID]); XCTAssertNil(f.engine.awaitingReconciliation)
    }
    func testRejectWrongIdentityThreadAndUnverifiedProvider() async throws {
        let f = Fixture(); try f.enable(); var answers: [String] = []
        f.engine.answer("ciao") { if case .success(let answer) = $0 { answers.append(answer) } }
        f.transport.replyCallback?(f.reply()); await drain(); XCTAssertTrue(answers.isEmpty)
        f.transport.receiptCallback?(.success(f.receipt())); await drain()
        for reply in [f.reply(thread:"wrong"), f.reply(sender:"fake@dotmail.com"), f.reply(recipient:"other@example.invalid"), f.reply(ownerID:UUID()), f.reply(id:UUID()), f.reply(inReplyTo:"old"), f.reply(responseID:"message1"), f.reply(text:String(repeating:"x",count:901)), f.reply(time:f.now.time.addingTimeInterval(-1)), f.reply(time:f.now.time.addingTimeInterval(1))] { f.transport.replyCallback?(reply) }
        await drain(); XCTAssertTrue(answers.isEmpty)
        f.verifier.validReply = false; f.transport.replyCallback?(f.reply()); await drain(); XCTAssertTrue(answers.isEmpty)
        f.verifier.validReply = true; f.transport.replyCallback?(f.reply()); await drain(); XCTAssertEqual(answers.count, 1)
    }
    func testBadReceiptLocksUntilOwnerReconciles() async throws {
        let f = Fixture(); try f.enable(); var result: Result<String,Error>?
        f.engine.answer("ciao") { result = $0 }; f.verifier.validReceipt = false; let r = f.receipt(); f.transport.receiptCallback?(.success(r)); await drain()
        XCTAssertEqual(failure(result), .badReceipt); XCTAssertEqual(f.engine.awaitingReconciliation, r.requestID)
        XCTAssertThrowsError(try f.engine.reconcile(r.requestID,ownerID:UUID(),ownerConfirmed:true)); XCTAssertThrowsError(try f.engine.reconcile(r.requestID,ownerID:f.owner,ownerConfirmed:false))
        f.engine.answer("retry") { result = $0 }; XCTAssertEqual(failure(result), .reconciliationRequired); XCTAssertEqual(f.transport.requests.count, 1)
        try f.engine.reconcile(r.requestID,ownerID:f.owner,ownerConfirmed:true); XCTAssertNil(f.engine.awaitingReconciliation)
    }
    func testCancelDisablesLateRepliesAndNoRetry() async throws {
        let f = Fixture(); try f.enable(); var results: [RelayFailure?] = []
        f.engine.answer("ciao") { results.append(self.failure($0)) }; let r = f.receipt(); f.engine.cancel(); f.transport.receiptCallback?(.success(r)); f.transport.replyCallback?(f.reply()); await drain()
        XCTAssertEqual(results, [.cancelled]); XCTAssertEqual(f.transport.requests.count, 1); XCTAssertEqual(f.engine.awaitingReconciliation, r.requestID)
    }
    func testExpiryAndDisable() async throws {
        let f = Fixture(); try f.enable(); var results: [RelayFailure?] = []
        f.engine.answer("ciao") { results.append(self.failure($0)) }; let r = f.receipt(); f.transport.receiptCallback?(.success(r)); await drain()
        f.now.time = f.now.time.addingTimeInterval(31); f.engine.expireIfNeeded(); f.transport.replyCallback?(f.reply()); await drain(); XCTAssertEqual(results, [.expired])
        try f.engine.reconcile(r.requestID,ownerID:f.owner,ownerConfirmed:true); f.engine.disable()
        f.engine.answer("altro") { results.append(self.failure($0)) }; XCTAssertEqual(results, [.expired,.unavailable]); XCTAssertEqual(f.transport.requests.count, 1)
    }
    func testUncertainTransportFailureCannotAutomaticallyRetry() async throws {
        let f = Fixture(); try f.enable(); var result: Result<String,Error>?
        f.engine.answer("ciao") { result = $0 }; let id = f.transport.requests[0].id
        f.transport.receiptCallback?(.failure(RelayFailure.unavailable)); await drain()
        XCTAssertEqual(failure(result), .uncertainSubmission); XCTAssertEqual(f.engine.awaitingReconciliation, id)
        f.engine.answer("ciao") { result = $0 }; XCTAssertEqual(failure(result), .reconciliationRequired); XCTAssertEqual(f.transport.requests.count,1)
    }
    func testRepeatedRequestIDRejectedEvenAfterSuccess() async throws {
        let f = Fixture(id: UUID()); try f.enable(); var result: Result<String,Error>?
        f.engine.answer("ciao") { result = $0 }; f.transport.receiptCallback?(.success(f.receipt())); await drain(); f.transport.replyCallback?(f.reply()); await drain()
        f.engine.answer("altro") { result = $0 }; XCTAssertEqual(failure(result), .stale); XCTAssertEqual(f.transport.requests.count,1)
    }
}
