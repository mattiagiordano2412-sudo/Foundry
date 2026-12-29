import Foundation
import XCTest
@testable import Dex5Poll

final class Dex5ConversationTests:XCTestCase {
    final class Speech:Dex5SpeechEngine {
        var transcript:((Result<String,Error>)->Void)?
        var rendered:((Result<Data,Error>)->Void)?
        var bytes=0,cancels=0
        var didSynthesize:(()->Void)?
        func transcribe(_ pcm:Data,completion:@escaping(Result<String,Error>)->Void){bytes=pcm.count;transcript=completion}
        func synthesize(_ text:String,completion:@escaping(Result<Data,Error>)->Void){XCTAssertEqual(text,"Ciao");rendered=completion;didSynthesize?()}
        func cancel(){cancels+=1}
    }
    final class Answer:DexAnswerEngine {
        var result:((Result<String,Error>)->Void)?
        var requests=0,cancels=0
        var didAsk:(()->Void)?
        func answer(_ transcript:String,completion:@escaping(Result<String,Error>)->Void){XCTAssertEqual(transcript,"Domanda");requests+=1;result=completion;didAsk?()}
        func cancel(){cancels+=1}
    }
    private func packet(_ kind:UInt8,_ seq:UInt16,_ payload:[UInt8]=[])->Data {
        var b:[UInt8]=[68,88,2,kind,0x56,0x34,UInt8(seq&255),UInt8(seq>>8),UInt8(payload.count)]+payload
        var c:UInt8=0
        for x in b {c ^= x;for _ in 0..<8 {c=(c<<1)^((c&0x80) != 0 ? 7:0)}}
        b.append(c);return Data(b)
    }
    private func capture(_ c:Dex5Conversation){
        c.watch(5,packet(1,0));XCTAssertEqual(c.status,.listening)
        for i in 1...20 {c.watch(5,packet(2,UInt16(i),[UInt8](repeating:0,count:44)))}
        c.watch(5,packet(3,21));XCTAssertEqual(c.status,.thinking)
    }
    func testTypedEnrollmentExactV5VectorAndOneUse() throws {
        let s=try Dex5TypedSeed(testSeed:Data((1...16).map(UInt8.init)))
        XCTAssertEqual(s.displayCode,"0102030405060708090A0B0C0D0E0F10")
        XCTAssertEqual(try s.consume().map{String(format:"%02x",$0)}.joined(),"321ada8059ca8b61acfa0b0485d85b45ab070c70f603dc115081af279976195f")
        XCTAssertNil(s.displayCode);XCTAssertThrowsError(try s.consume())
    }
    func testActualPlannerAfterAuthenticatedGrantAndAsyncSpeech() throws {
        let speech=Speech(),answer=Answer();var now:UInt32=1000
        let c=try Dex5Conversation(answerEngine:answer,speech:speech,frameLimit:1000,txnMS:25,uncertaintyMS:1500,clock:{now})
        c.authorized={true};capture(c);XCTAssertEqual(speech.bytes,3200)
        let h=try XCTUnwrap(c.prepare(2,1,249,249));XCTAssertEqual(h[0].1[9],3)
        c.committed(2);now+=200
        let asking=expectation(description:"authorized transcript");answer.didAsk={asking.fulfill()}
        speech.transcript?(.success("Domanda"));wait(for:[asking],timeout:1)
        let synthesizing=expectation(description:"authorized answer");speech.didSynthesize={synthesizing.fulfill()}
        answer.result?(.success("Ciao"));wait(for:[synthesizing],timeout:1)
        let ready=expectation(description:"whole reply prepared");c.onStatus={s in if s == .replyPrepared{ready.fulfill()}}
        speech.rendered?(.success(Data(repeating:1,count:162)));wait(for:[ready],timeout:1)
        let speak=try XCTUnwrap(c.prepare(3,1,249,249));XCTAssertEqual(speak[0].1[9],4)
        c.committed(3);now+=200
        let batch=try XCTUnwrap(c.prepare(4,8,1992,249))
        XCTAssertEqual(batch.count,8);XCTAssertEqual(batch[0].0,6);XCTAssertEqual(batch[0].1[0],2)
        XCTAssertEqual(batch.last?.1[9],1)
        let retry=try XCTUnwrap(c.prepare(4,8,1992,249));XCTAssertEqual(retry.map{$0.1},batch.map{$0.1})
        XCTAssertEqual(c.status,.replyPrepared);c.committed(4);XCTAssertEqual(c.status,.replyUploaded)
        c.close();XCTAssertEqual(c.status,.closed)
    }
    func testCancelPreventsLateInferenceAndClosesExactWindow() throws {
        let speech=Speech(),answer=Answer()
        let c=try Dex5Conversation(answerEngine:answer,speech:speech,frameLimit:200,txnMS:50,uncertaintyMS:2500,clock:{1000})
        c.authorized={true};capture(c);c.requestCancel()
        speech.transcript?(.success("Domanda"))
        let barrier=expectation(description:"late callback");DispatchQueue.main.async{barrier.fulfill()};wait(for:[barrier],timeout:1)
        XCTAssertEqual(answer.requests,0)
        let cancel=try XCTUnwrap(c.prepare(2,1,249,249));XCTAssertEqual(cancel[0].1[3],4)
        c.committed(2);XCTAssertEqual(c.status,.cancelled)
        c.close()
    }
    func testInsufficientQualifiedMTUFailsClosed() throws{
        let speech=Speech(),answer=Answer()
        let c=try Dex5Conversation(answerEngine:answer,speech:speech,frameLimit:100,txnMS:50,uncertaintyMS:2500,clock:{1000})
        c.authorized={true};capture(c)
        XCTAssertNil(c.prepare(2,1,249,139));XCTAssertEqual(c.status,.failed)
    }
}
