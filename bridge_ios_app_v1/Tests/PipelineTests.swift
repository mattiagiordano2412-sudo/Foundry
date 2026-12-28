import XCTest
@testable import DexOSBridge

final class PipelineTests: XCTestCase {
    final class FakeSpeech: LocalSpeechEngine {
        var input: Data?, text: String?
        var held: ((Result<String,Error>)->Void)?
        var deferRecognition = false
        var cancellations = 0
        func transcribe(_ pcm: Data, completion: @escaping (Result<String,Error>)->Void) {
            input = pcm
            if deferRecognition { held = completion } else { completion(.success("ciao")) }
        }
        func synthesize(_ text: String, completion: @escaping (Result<Data,Error>)->Void) {
            self.text = text; completion(.success(Data([0,1,2,3])))
        }
        func cancel() { cancellations += 1 }
    }
    final class FakeInference: TextInference {
        var asked: String?
        func response(to text:String, completion:@escaping(Result<String,Error>)->Void) {
            asked = text; completion(.success("ciao anche a te"))
        }
        func cancel() {}
    }
    func testPipelineWithFakeInference() {
        let done = expectation(description:"reply")
        let speech = FakeSpeech(), inference = FakeInference()
        let provider = AnswerPipeline(speech:speech,inference:inference)
        DispatchQueue.main.async {
            provider.answer(Data([9,8])) { result in
                XCTAssertEqual(try? result.get(),Data([0,1,2,3]))
                XCTAssertEqual(speech.input,Data([9,8])); XCTAssertEqual(inference.asked,"ciao")
                XCTAssertEqual(speech.text,"ciao anche a te"); done.fulfill()
            }
        }
        waitForExpectations(timeout:2)
    }
    func testCancelDiscardsLateSpeech() {
        let stale = expectation(description:"stale callback"); stale.isInverted = true
        let speech = FakeSpeech(), inference = FakeInference()
        let provider = AnswerPipeline(speech:speech,inference:inference)
        speech.deferRecognition = true
        DispatchQueue.main.async {
            provider.answer(Data([9,8])) { _ in stale.fulfill() }
            provider.cancel(); speech.held?(.success("stale"))
        }
        waitForExpectations(timeout:0.2); XCTAssertNil(inference.asked)
    }
    func testDemoNeverEchoesInput() {
         let done = expectation(description:"demo")
         OfflineDemoInference().response(to:"segreto") { result in
             XCTAssertFalse((try? result.get())?.contains("segreto") ?? true)
             done.fulfill()
         }
         waitForExpectations(timeout:1)
    }
    func testMalformedPairingKeys() {
        XCTAssertThrowsError(try PairingStore.parse("abc"))
        XCTAssertThrowsError(try PairingStore.parse(String(repeating:"0",count:64)))
        XCTAssertThrowsError(try PairingStore.parse((0..<32).map{String(format:"%02x",$0)}.joined()))
    }
    func testPlanStreamTerminalRequired() throws {
        var p = PlanStream()
        try p.consume("data: {\"type\":\"response.output_text.delta\",\"delta\":\"ciao\"}")
        try p.consume("")
        XCTAssertThrowsError(try p.result())
        try p.consume("data: {\"type\":\"response.completed\",\"response\":{\"status\":\"completed\"}}")
        try p.consume("")
        XCTAssertEqual(try p.result(),"ciao")
    }
}
