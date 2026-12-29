import Foundation
import UIKit

/// Held separate setup. Only the screen renderer receives individual hex digits;
/// the seed remains inside DexTypedPhoneSeed. UIKit compositor/snapshot erasure
/// is NOT verified physically, so transport is disabled in this source.
public final class DexTypedEnrollment {
    // Deliberately immutable and false, not a runtime switch or an environment flag.
    // A future independently reviewed physical qualification can change this source.
    public static let transportQualified = false
    private let seed: DexTypedPhoneSeed
    private var active = false
    private var used = false
    private var busy = false
    private var erasing = false
    private let privateForeground: () -> Bool
    private let time: () -> UInt32

    public convenience init() {
        self.init(privateForeground: {
            UIApplication.shared.applicationState == .active && !UIScreen.main.isCaptured
        }, time: { UInt32(truncatingIfNeeded: DispatchTime.now().uptimeNanoseconds / 1_000_000) })
    }
    init(privateForeground: @escaping () -> Bool, time: @escaping () -> UInt32) {
        dispatchPrecondition(condition: .onQueue(.main))
        self.privateForeground = privateForeground; self.time = time
        self.seed = DexTypedPhoneSeed()
    }
    public func begin(ownerConfirmed: Bool, renderDigit: (Int, UInt8) -> Bool, erase: () -> Void) throws {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !used, !busy, ownerConfirmed, privateForeground() else { cancel(erase: erase); throw Dex3Session.ProtocolError.rejected }
        used = true; active = true; busy = true
        defer { busy = false }
        do {
            try seed.begin(now: time(), ownerConfirmed: ownerConfirmed)
            guard seed.present(now: time(), renderDigit: { index, ascii in
                active && privateForeground() && renderDigit(index, ascii)
            }), active, privateForeground() else { throw Dex3Session.ProtocolError.rejected }
        } catch { cancel(erase: erase); throw error }
    }
    public func cancel(erase: () -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        active = false; used = true
        seed.cancel()
        _ = performErase { erase(); return true }
    }
    private func performErase(_ erase: () -> Bool) -> Bool {
        guard !erasing else { return false }
        erasing = true
        defer { erasing = false }
        return erase()
    }
    /// A preview-build confirm wipes the screen and seed then fails closed;
    /// no transport is constructed. Actual new code must not turn this on before
    /// independent physical privacy qualification of the display + lifecycle.
    public func connect(selectedPeer: UUID, ownerConfirmed: Bool, erase: () -> Bool,
                        engine: DexAnswerEngine, phone: Dex3Phone) throws {
        dispatchPrecondition(condition: .onQueue(.main))
        guard Self.transportQualified else {
            cancel { _ = erase() }; throw Dex3Session.ProtocolError.rejected
        }
        let session = try finishSession(ownerConfirmed: ownerConfirmed, erase: erase)
        do { try phone.beginTyped(selectedPeer: selectedPeer, ownerConfirmed: ownerConfirmed, session: session, engine: engine) }
        catch { session.close(); throw error }
    }
    /// Internal seam for qualifying the ownership/erase sequence with mock
    /// renderer only. No public method can directly export a session or key.
    func finishSession(ownerConfirmed: Bool, erase: () -> Bool) throws -> Dex3Session {
        dispatchPrecondition(condition: .onQueue(.main))
        guard active && !busy && ownerConfirmed && privateForeground() else {
            cancel { _ = erase() }; throw Dex3Session.ProtocolError.rejected
        }
        busy = true
        defer { active = false; busy = false }
        do {
            return try seed.finish(now: time(), ownerConfirmed: ownerConfirmed) {
                // Stop if cancellation/background occurred during the synchronous erase.
                let erased = performErase(erase)
                return erased && active && privateForeground()
            }
        } catch { cancel { _ = erase() }; throw error }
    }
}
