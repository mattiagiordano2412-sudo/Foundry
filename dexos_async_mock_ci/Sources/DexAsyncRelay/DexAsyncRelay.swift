import Foundation

/// Value-only boundary: not a bearer token, not proof by itself. A future audited,
/// authenticated provider adapter must create evidence outside user-controlled mail text.
public struct RelayConsent: Equatable {
    public let ownerID: UUID
    public let ownerAddress: String
    public let dexAddress: String
    public let ownerAddressVerified: Bool
    public let explicitlyApproved: Bool
    public init(ownerID: UUID, ownerAddress: String, dexAddress: String, ownerAddressVerified: Bool, explicitlyApproved: Bool) {
        self.ownerID = ownerID; self.ownerAddress = ownerAddress; self.dexAddress = dexAddress
        self.ownerAddressVerified = ownerAddressVerified; self.explicitlyApproved = explicitlyApproved
    }
}
public struct RelayRequest {
    public let id: UUID
    public let ownerID: UUID
    public let sender: String
    public let recipient: String
    public let issuedAt: Date
    public let expiresAt: Date
    public let transcript: String
}
public struct RelayReceipt {
    public let requestID: UUID
    public let ownerID: UUID
    public let sender: String
    public let recipient: String
    public let threadID: String
    public let messageID: String
    public init(requestID: UUID, ownerID: UUID, sender: String, recipient: String, threadID: String, messageID: String) {
        self.requestID = requestID; self.ownerID = ownerID; self.sender = sender; self.recipient = recipient; self.threadID = threadID; self.messageID = messageID
    }
}
public struct RelayReply {
    public let requestID: UUID
    public let ownerID: UUID
    public let sender: String
    public let recipient: String
    public let threadID: String
    public let messageID: String
    public let inReplyTo: String
    public let receivedAt: Date
    public let text: String
    public init(requestID: UUID, ownerID: UUID, sender: String, recipient: String, threadID: String, messageID: String, inReplyTo: String, receivedAt: Date, text: String) {
        self.requestID = requestID; self.ownerID = ownerID; self.sender = sender; self.recipient = recipient; self.threadID = threadID; self.messageID = messageID; self.inReplyTo = inReplyTo; self.receivedAt = receivedAt; self.text = text
    }
}
/// Must validate authenticated provider metadata, exact principal and content integrity.
/// Never derive this result from a message body's claim, From display name or subject.
public protocol RelayProviderVerifier: AnyObject {
    func verifiesReceipt(_ receipt: RelayReceipt, for request: RelayRequest) -> Bool
    func verifiesReply(_ reply: RelayReply, for request: RelayRequest, receipt: RelayReceipt) -> Bool
}
/// No production implementation supplied. Deliver receipt before any reply, then
/// use provider-observed events, not synthetic inference. Callbacks may occur on any queue.
public protocol RelayTransport: AnyObject {
    func submit(_ request: RelayRequest, receipt: @escaping (Result<RelayReceipt, Error>) -> Void, reply: @escaping (RelayReply) -> Void)
    /// Cancel local observation only; cannot retract already submitted tasks.
    func cancelObservation(_ requestID: UUID)
}
public enum RelayFailure: Error, Equatable {
    case unavailable, invalidConsent, invalidText, busy, stale, expired, cancelled, uncertainSubmission, badReceipt, reconciliationRequired
}

/// The existing watch engine is serial main-queue-owned. This standalone core
/// deliberately inherits no particular protocol; a one-line extension in the
/// app can conform it to DexAnswerEngine. No network, OAuth or actual AI provided.
public final class DexAsyncRelayEngine {
    public typealias Completion = (Result<String, Error>) -> Void
    public static let maxTranscriptUTF8 = 2048
    public static let maxReplyUTF8 = 3600
    public static let maxReplyCharacters = 900
    private struct Pending {
        let request: RelayRequest
        let consent: RelayConsent
        let completion: Completion
        var receipt: RelayReceipt?
    }
    private let transport: RelayTransport
    private let verifier: RelayProviderVerifier
    private let clock: () -> Date
    private let requestID: () -> UUID
    private let ttl: TimeInterval
    private var consent: RelayConsent?
    private var pending: Pending?
    private var reconciliationID: UUID?
    private var reconciliationOwner: UUID?
    private var usedIDs = Set<UUID>()
    private var lastMessageIDs = Set<String>()
    private let maxSessionRequests = 4096
    private var expiryTimer: DispatchWorkItem?

    public init(transport: RelayTransport, verifier: RelayProviderVerifier, ttl: TimeInterval = 180, clock: @escaping () -> Date = Date.init, requestID: @escaping () -> UUID = UUID.init) {
        self.transport = transport; self.verifier = verifier; self.clock = clock; self.requestID = requestID
        self.ttl = ttl.isFinite && ttl > 0 && ttl <= 900 ? ttl : 180
    }
    private func requireMain() { dispatchPrecondition(condition: .onQueue(.main)) }
    private static func validAddress(_ address: String) -> Bool {
        let parts = address.split(separator: "@", omittingEmptySubsequences: false)
        return address.utf8.count <= 254 && parts.count == 2 && !parts[0].isEmpty && !parts[1].isEmpty && address.utf8.allSatisfy { (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || [UInt8(46), 95, 43, 45, 64].contains($0) }
    }
    public func enable(_ setup: RelayConsent) throws {
        requireMain()
        guard setup.explicitlyApproved && setup.ownerAddressVerified && Self.validAddress(setup.ownerAddress) && Self.validAddress(setup.dexAddress), setup.dexAddress.hasSuffix("@dotmail.com"), setup.ownerAddress != setup.dexAddress else { throw RelayFailure.invalidConsent }
        guard pending == nil else { throw RelayFailure.busy }
        guard reconciliationID == nil else { throw RelayFailure.reconciliationRequired }
        consent = setup
    }
    public func disable() { requireMain(); consent = nil; cancel() }
    public var awaitingReconciliation: UUID? { requireMain(); return reconciliationID }
    /// Explicit owner reconciliation, never called automatically. No re-send.
    public func reconcile(_ id: UUID, ownerID: UUID, ownerConfirmed: Bool) throws {
        requireMain()
        guard ownerConfirmed, reconciliationID == id, reconciliationOwner == ownerID else { throw RelayFailure.reconciliationRequired }
        reconciliationID = nil; reconciliationOwner = nil
    }
    private static func boundedText(_ value: String, bytes: Int, characters: Int? = nil) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.utf8.count <= bytes,
              trimmed.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) || $0.value == 10 }),
              characters.map({ trimmed.count <= $0 }) ?? true else { return nil }
        return trimmed
    }
    private static func boundedProviderID(_ id: String) -> Bool {
        return !id.isEmpty && id.utf8.count <= 512 && id.unicodeScalars.allSatisfy { !CharacterSet.controlCharacters.contains($0) && !CharacterSet.whitespacesAndNewlines.contains($0) }
    }
    public func answer(_ transcript: String, completion: @escaping Completion) {
        requireMain()
        expireIfNeeded()
        guard let setup = consent else { completion(.failure(RelayFailure.unavailable)); return }
        guard reconciliationID == nil else { completion(.failure(RelayFailure.reconciliationRequired)); return }
        guard pending == nil else { completion(.failure(RelayFailure.busy)); return }
        guard let text = Self.boundedText(transcript, bytes: Self.maxTranscriptUTF8) else { completion(.failure(RelayFailure.invalidText)); return }
        let id = requestID()
        guard usedIDs.count < maxSessionRequests, usedIDs.insert(id).inserted else { completion(.failure(RelayFailure.stale)); return }
        let now = clock()
        let request = RelayRequest(id: id, ownerID: setup.ownerID, sender: setup.ownerAddress, recipient: setup.dexAddress, issuedAt: now, expiresAt: now.addingTimeInterval(ttl), transcript: text)
        pending = Pending(request: request, consent: setup, completion: completion, receipt: nil)
        let timer = DispatchWorkItem { [weak self] in
            guard let self = self, self.pending?.request.id == id else { return }
            self.expireIfNeeded()
        }
        expiryTimer = timer
        DispatchQueue.main.asyncAfter(deadline: .now()+ttl, execute: timer)
        transport.submit(request, receipt: { [weak self] result in
            DispatchQueue.main.async { self?.receiveReceipt(result, id: id) }
        }, reply: { [weak self] reply in
            DispatchQueue.main.async { self?.receiveReply(reply, id: id) }
        })
    }
    private func receiveReceipt(_ result: Result<RelayReceipt, Error>, id: UUID) {
        requireMain(); expireIfNeeded()
        guard var p = pending, p.request.id == id, p.consent == consent, p.receipt == nil else { return }
        guard case let .success(r) = result else { finish(.failure(RelayFailure.uncertainSubmission), reconcile: true); return }
        guard r.requestID == id && r.ownerID == p.request.ownerID && r.sender == p.request.sender && r.recipient == p.request.recipient && Self.boundedProviderID(r.threadID) && Self.boundedProviderID(r.messageID) && !lastMessageIDs.contains(r.messageID) && verifier.verifiesReceipt(r, for: p.request) else {
            finish(.failure(RelayFailure.badReceipt), reconcile: true); return
        }
        p.receipt = r; lastMessageIDs.insert(r.messageID); pending = p
    }
    private func receiveReply(_ reply: RelayReply, id: UUID) {
        requireMain(); expireIfNeeded()
        guard let p = pending, p.request.id == id, p.consent == consent, let receipt = p.receipt else { return }
        guard reply.requestID == id && reply.ownerID == p.request.ownerID && reply.sender == p.request.recipient && reply.recipient == p.request.sender && reply.threadID == receipt.threadID && reply.inReplyTo == receipt.messageID && Self.boundedProviderID(reply.messageID) && !lastMessageIDs.contains(reply.messageID) && reply.receivedAt >= p.request.issuedAt && reply.receivedAt <= p.request.expiresAt && reply.receivedAt <= clock() && verifier.verifiesReply(reply, for: p.request, receipt: receipt), let text = Self.boundedText(reply.text, bytes: Self.maxReplyUTF8, characters: Self.maxReplyCharacters) else { return }
        lastMessageIDs.insert(reply.messageID)
        finish(.success(text), reconcile: false)
    }
    public func expireIfNeeded() {
        requireMain()
        if let p = pending, clock() >= p.request.expiresAt || clock() < p.request.issuedAt { finish(.failure(RelayFailure.expired), reconcile: true) }
    }
    public func cancel() {
        requireMain()
        if pending != nil { finish(.failure(RelayFailure.cancelled), reconcile: true) }
    }
    private func finish(_ result: Result<String, Error>, reconcile: Bool) {
        requireMain()
        guard let p = pending else { return }
        pending = nil; expiryTimer?.cancel(); expiryTimer = nil
        if reconcile { reconciliationID = p.request.id; reconciliationOwner = p.request.ownerID }
        transport.cancelObservation(p.request.id)
        p.completion(result)
    }
}
