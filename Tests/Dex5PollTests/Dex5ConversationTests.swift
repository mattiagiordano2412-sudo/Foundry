import Foundation
import XCTest
@testable import Dex5Poll

final class Dex5ConversationTests:XCTestCase {
    final class Speech:Dex5SpeechEngine {
        var transcript:((Result<String,Error>)->Void)?
        var rendered:((Result<Data,Error>)->Void)?
        var bytes=0,cancels=0
        var didSynthesize:(()->Void)?
        var expectedText="Ciao"
        var texts:[String]=[]
        func transcribe(_ pcm:Data,completion:@escaping(Result<String,Error>)->Void){bytes=pcm.count;transcript=completion}
        func synthesize(_ text:String,completion:@escaping(Result<Data,Error>)->Void){XCTAssertEqual(text,expectedText);texts.append(text);rendered=completion;didSynthesize?()}
        func cancel(){cancels+=1}
    }
    final class Answer:DexAnswerEngine,DexDeliveredContextEngine {
        var result:((Result<String,Error>)->Void)?
        var requests=0,cancels=0,retired=0,discarded=0
        var didAsk:(()->Void)?
        func answer(_ transcript:String,completion:@escaping(Result<String,Error>)->Void){XCTAssertEqual(transcript,"Domanda");requests+=1;result=completion;didAsk?()}
        func cancel(){cancels+=1}
        func confirmPriorTurnRetired(){retired+=1}
        func discardPendingContext(){discarded+=1}
    }
    private func packet(_ kind:UInt8,_ seq:UInt16,_ payload:[UInt8]=[],id:UInt16=0x3456)->Data {
        var b:[UInt8]=[68,88,2,kind,UInt8(id&255),UInt8(id>>8),UInt8(seq&255),UInt8(seq>>8),UInt8(payload.count)]+payload
        var c:UInt8=0
        for x in b {c ^= x;for _ in 0..<8 {c=(c<<1)^((c&0x80) != 0 ? 7:0)}}
        b.append(c);return Data(b)
    }
    private func capture(_ c:Dex5Conversation,id:UInt16=0x3456){
        c.watch(5,packet(1,0,id:id));XCTAssertEqual(c.status,.listening)
        for i in 1...20 {c.watch(5,packet(2,UInt16(i),[UInt8](repeating:0,count:44),id:id))}
        c.watch(5,packet(3,21,id:id));XCTAssertEqual(c.status,.thinking)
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

    func testFreshAuthorityRequiredAfterLateSpeechAndAnswerCallbacks()throws{
        let speech=Speech(),answer=Answer()
        var live=true,checks=0
        let c=try Dex5Conversation(answerEngine:answer,speech:speech,frameLimit:200,txnMS:50,uncertaintyMS:2500,clock:{1000})
        c.authorized={checks+=1;return live}
        capture(c);let afterCapture=checks
        live=false;speech.transcript?(.success("Domanda"))
        let barrier=expectation(description:"expired recognition");DispatchQueue.main.async{barrier.fulfill()}
        wait(for:[barrier],timeout:1)
        XCTAssertGreaterThan(checks,afterCapture);XCTAssertEqual(answer.requests,0)
        c.close()

        let speech2=Speech(),answer2=Answer()
        live=true
        let d=try Dex5Conversation(answerEngine:answer2,speech:speech2,frameLimit:200,txnMS:50,uncertaintyMS:2500,clock:{1000})
        d.authorized={checks+=1;return live}
        capture(d)
        let asked=expectation(description:"authorized answer request");answer2.didAsk={asked.fulfill()}
        speech2.transcript?(.success("Domanda"));wait(for:[asked],timeout:1)
        live=false;let beforeCallback=checks
        answer2.result?(.success("Ciao"))
        let barrier2=expectation(description:"expired answer");DispatchQueue.main.async{barrier2.fulfill()}
        wait(for:[barrier2],timeout:1)
        XCTAssertGreaterThan(checks,beforeCallback);XCTAssertNil(speech2.rendered)
        d.close()
    }
    func testTwoTurnsSameSessionAndNoDuplicateInference() throws {
        let speech=Speech(),answer=Answer();var now:UInt32=1000
        let c=try Dex5Conversation(answerEngine:answer,speech:speech,frameLimit:1000,txnMS:25,uncertaintyMS:1500,multiturn:true,clock:{now})
        c.authorized={true}
        var grant:UInt64=2
        for i in 0..<2 {
            let id=UInt16(0x3456+i);capture(c,id:id);XCTAssertEqual(answer.retired,i)
            let ask=expectation(description:"one recognition \(i)");answer.didAsk={ask.fulfill()}
            speech.transcript?(.success("Domanda"));speech.transcript?(.success("Domanda"));wait(for:[ask],timeout:1)
            let oldAnswer=answer.result
            let rendered=expectation(description:"one synthesis \(i)");speech.didSynthesize={rendered.fulfill()}
            oldAnswer?(.success("Ciao"));oldAnswer?(.success("Ciao"));wait(for:[rendered],timeout:1)
            let ready=expectation(description:"reply ready \(i)");c.onStatus={s in if s == .replyPrepared{ready.fulfill()}}
            speech.rendered?(.success(Data(repeating:1,count:162)));speech.rendered?(.success(Data(repeating:1,count:162)));wait(for:[ready],timeout:1)
            c.onStatus=nil;now+=100
            let announce=try XCTUnwrap(c.prepare(grant,1,249,249));XCTAssertEqual(announce[0].1[9],4)
            XCTAssertEqual(announce[0].1[4],UInt8(id&255));c.committed(grant);grant+=1
            let end=try XCTUnwrap(c.prepare(grant,8,1992,249));XCTAssertEqual(end.last?.1[9],1)
            c.committed(grant);grant+=1;XCTAssertEqual(c.status,.replyUploaded)
            XCTAssertEqual(answer.requests,i+1);XCTAssertEqual(answer.retired,i);now+=90000
        }
        // Same/old DX id cannot be re-armed, even through trusted callback.
        c.watch(5,packet(1,0,id:0x3457));XCTAssertEqual(c.status,.failed)
    }

    func testTooLongSpeechIsNotClippedAndUsesOneFallback() throws{
        let speech=Speech(),answer=Answer()
        let c=try Dex5Conversation(answerEngine:answer,speech:speech,frameLimit:200,txnMS:25,uncertaintyMS:1500,clock:{1000})
        c.authorized={true};capture(c)
        let asked=expectation(description:"request");answer.didAsk={asked.fulfill()}
        speech.transcript?(.success("Domanda"));wait(for:[asked],timeout:1)
        let synth=expectation(description:"primary synthesis");speech.didSynthesize={synth.fulfill()};answer.result?(.success("Ciao"));wait(for:[synth],timeout:1)
        let original=speech.rendered;speech.expectedText="Troppo lunga."
        let fall=expectation(description:"one fallback");speech.didSynthesize={fall.fulfill()}
        original?(.success(Data(repeating:1,count:32002)));original?(.success(Data(repeating:1,count:32002)));wait(for:[fall],timeout:1)
        XCTAssertEqual(answer.discarded,1);XCTAssertEqual(speech.texts,["Ciao","Troppo lunga."])
        let ready=expectation(description:"valid whole fallback");c.onStatus={s in if s == .replyPrepared{ready.fulfill()}}
        speech.rendered?(.success(Data(repeating:1,count:160)));wait(for:[ready],timeout:1)
        XCTAssertEqual(answer.requests,1);XCTAssertEqual(c.status,.replyPrepared)
        c.close()
    }

}
