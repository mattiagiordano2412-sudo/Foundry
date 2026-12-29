import XCTest
@testable import DexLinkBluetooth

final class DexTypedEnrollmentTests: XCTestCase {
    private final class State { var foreground = true; var time: UInt32 = 100 }
    private func make(_ s: State) -> DexTypedEnrollment {
        DexTypedEnrollment(privateForeground: { s.foreground }, time: { s.time })
    }
    @MainActor func testFreshSeedAndSingleOriginalSessionHandoff() throws {
        let state = State(), enrollment = make(state)
        var displayed = 0, erased = 0
        try enrollment.begin(ownerConfirmed: true, renderDigit: { index, ascii in
            XCTAssertEqual(index, displayed); XCTAssertTrue((48...57).contains(ascii) || (65...70).contains(ascii))
            displayed += 1; return true
        }, erase: { erased += 1 })
        XCTAssertEqual(displayed, 32); XCTAssertEqual(erased, 0)
        let session = try enrollment.finishSession(ownerConfirmed: true, erase: { erased += 1; return true })
        XCTAssertEqual(erased, 1)
        let pipe = try Dex3Pipe(session: session, now: state.time)
        // The exact same session object may never create another pipe/adapter.
        XCTAssertThrowsError(try Dex3Pipe(session: session, now: state.time))
        if case .write(let frame) = try pipe.handle(.subscribed, now: state.time) { XCTAssertEqual(frame.count, 28) } else { XCTFail("HELLO absent") }
        XCTAssertThrowsError(try enrollment.finishSession(ownerConfirmed: true, erase: { true }))
        XCTAssertThrowsError(try enrollment.begin(ownerConfirmed: true, renderDigit: { _,_ in true }, erase: {}))
        pipe.close()
    }
    @MainActor func testConsentRequiredAndNoRestart() throws {
        let state = State(), enrollment = make(state)
        var rendered = 0, erased = 0
        XCTAssertThrowsError(try enrollment.begin(ownerConfirmed: false, renderDigit: { _,_ in rendered += 1; return true }, erase: { erased += 1 }))
        XCTAssertEqual(rendered, 0); XCTAssertEqual(erased, 1)
        XCTAssertThrowsError(try enrollment.begin(ownerConfirmed: true, renderDigit: { _,_ in true }, erase: {}))
    }
    @MainActor func testCancelAndBackgroundFailClosed() throws {
        let state = State(), enrollment = make(state)
        try enrollment.begin(ownerConfirmed: true, renderDigit: { _,_ in true }, erase: {})
        var erased = 0
        enrollment.cancel { erased += 1 }; XCTAssertEqual(erased,1)
        XCTAssertThrowsError(try enrollment.finishSession(ownerConfirmed: true, erase: { true }))
        let second = make(state)
        try second.begin(ownerConfirmed: true, renderDigit: { _,_ in true }, erase: {})
        state.foreground = false
        XCTAssertThrowsError(try second.finishSession(ownerConfirmed: true, erase: { erased += 1; return true }))
        XCTAssertEqual(erased,2)
    }
    @MainActor func testInterruptedRendererAndExpiration() throws {
        let state = State(), enrollment = make(state)
        var erased = 0, displayed = 0
        XCTAssertThrowsError(try enrollment.begin(ownerConfirmed: true, renderDigit: { _,_ in
            displayed += 1; if displayed == 4 { state.foreground = false }; return true
        }, erase: { erased += 1 }))
        XCTAssertEqual(displayed,4); XCTAssertEqual(erased,1)
        state.foreground = true
        let second = make(state)
        try second.begin(ownerConfirmed: true, renderDigit: { _,_ in true }, erase: {})
        state.time += 180_000
        XCTAssertThrowsError(try second.finishSession(ownerConfirmed: true, erase: { erased += 1; return true }))
        XCTAssertGreaterThanOrEqual(erased,2)
    }
    @MainActor func testReentrantEraseAndBackgroundDuringEraseNeverHandoff() throws {
        let state = State(), enrollment = make(state)
        try enrollment.begin(ownerConfirmed: true, renderDigit: { _,_ in true }, erase: {})
        var nestedDelivered = false, calls = 0
        func erase() -> Bool {
            calls += 1
            // Reentrant finish must not dispatch the same erase recursively.
            if calls == 1 { nestedDelivered = (try? enrollment.finishSession(ownerConfirmed:true, erase: erase)) != nil }
            return true
        }
        XCTAssertThrowsError(try enrollment.finishSession(ownerConfirmed:true, erase:erase))
        XCTAssertFalse(nestedDelivered); XCTAssertLessThanOrEqual(calls,2)
        let second = make(state)
        try second.begin(ownerConfirmed: true, renderDigit: { _,_ in true }, erase: {})
        XCTAssertThrowsError(try second.finishSession(ownerConfirmed:true, erase:{ state.foreground = false; return true }))
        XCTAssertFalse(DexTypedEnrollment.transportQualified)
    }
    @MainActor func testExplicitEraseFailureAndReentrantCancel() throws {
        let state = State(); let a = make(state)
        try a.begin(ownerConfirmed: true, renderDigit: { _,_ in true }, erase: {})
        XCTAssertThrowsError(try a.finishSession(ownerConfirmed:true, erase:{ false }))
        let b = make(state)
        try b.begin(ownerConfirmed: true, renderDigit: { _,_ in true }, erase: {})
        XCTAssertThrowsError(try b.finishSession(ownerConfirmed:true, erase: { b.cancel(erase: {}); return true }))
        XCTAssertThrowsError(try b.finishSession(ownerConfirmed:true, erase:{ true }))
    }
}
