import Foundation
#if canImport(CryptoKit) && canImport(Security)
import CryptoKit
import Security

/// Custom DexOS handshake, independent of the DX v2 application sequence.
/// Owner-provision a random 32-byte key on both devices via a trusted mechanism;
/// no factory default key, MAC-address trust, or silent enrollment.
public final class DexAuthHandshake {
    public enum Failure: Error, Equatable { case invalidKey, random, sequence, malformed, proof }
    private enum Stage: Equatable { case initial, waitingWatch, waitingAck, complete, failed }
    private let key: SymmetricKey
    private let c: Data
    private var w = Data(), stage: Stage = .initial
    public var authenticated: Bool { stage == .complete }
    public init(keyPairingData: Data) throws {
        var nonce = Data(repeating: 0, count: 16)
        let status = nonce.withUnsafeMutableBytes { raw -> OSStatus in
            guard let p = raw.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault, raw.count, p)
        }
        guard status == errSecSuccess else { throw Failure.random }
        guard keyPairingData.count == 32 else { throw Failure.invalidKey }
        key = SymmetricKey(data: keyPairingData); c = nonce
    }
    // Internal deterministic constructor used by XCTest only; production always uses SecRandomCopyBytes.
    init(testKey: Data, testNonce: Data) throws {
        guard testKey.count == 32, testNonce.count == 16 else { throw Failure.invalidKey }
        key = SymmetricKey(data: testKey); c = testNonce
    }
    private func header(_ type: UInt8) -> Data { Data([0x44,0x41,1,type]) }
    private func message(_ label: String) -> Data {
        var data = Data(label.utf8); data.append(c); data.append(w); return data
    }
    private func tag(_ label: String) -> Data { Data(HMAC<SHA256>.authenticationCode(for: message(label), using: key)) }
    private func valid(_ supplied: Data, _ label: String) -> Bool {
        HMAC<SHA256>.isValidAuthenticationCode(supplied, authenticating: message(label), using: key)
    }
    public func start() throws -> Data {
        guard stage == .initial else { throw Failure.sequence }
        stage = .waitingWatch; var p = header(1); p.append(c); return p
    }
    /// A valid watch challenge returns phone proof; a valid final ACK returns nil.
    public func receive(_ raw: Data) throws -> Data? {
        let b = Array(raw)
        do {
            guard b.count >= 4, Array(b.prefix(3)) == [0x44,0x41,1] else { throw Failure.malformed }
            switch stage {
            case .waitingWatch:
                guard b[3] == 2, b.count == 52 else { throw Failure.malformed }
                w = Data(b[4..<20]); guard valid(Data(b[20..<52]), "DEXOS-AUTH-V1-WATCH") else { throw Failure.proof }
                stage = .waitingAck; var out = header(3); out.append(tag("DEXOS-AUTH-V1-PHONE")); return out
            case .waitingAck:
                guard b[3] == 4, b.count == 36 else { throw Failure.malformed }
                guard valid(Data(b[4..<36]), "DEXOS-AUTH-V1-ACK") else { throw Failure.proof }
                stage = .complete; return nil
            default: throw Failure.sequence
            }
        } catch { stage = .failed; throw error }
    }
}
#endif
