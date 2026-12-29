import Foundation
import XCTest
@testable import Dex5Poll

// All requests are intercepted in-process. No live endpoint, token or API key.
final class DexRelayProtocol:URLProtocol {
    private static let lock=NSLock()
    private static var bodies:[[String:Any]]=[]
    private static var malformed=false
    static func reset(malformed:Bool=false){lock.lock();bodies=[];self.malformed=malformed;lock.unlock()}
    static func snapshot()->[[String:Any]] {lock.lock();defer{lock.unlock()};return bodies}
    override class func canInit(with request:URLRequest)->Bool {true}
    override class func canonicalRequest(for request:URLRequest)->URLRequest {request}
    override func startLoading(){
        var payload=request.httpBody ?? Data()
        if payload.isEmpty,let stream=request.httpBodyStream{
            stream.open();defer{stream.close()};var raw=[UInt8](repeating:0,count:1024)
            let capacity=raw.count;while stream.hasBytesAvailable{let n=stream.read(&raw,maxLength:capacity);if n<=0{break};payload.append(contentsOf:raw.prefix(n))}
        }
        guard request.url?.host=="dex-relay.invalid",request.url?.path=="/v1/dex-answer",request.httpMethod=="POST",
              request.value(forHTTPHeaderField:"Authorization")=="Bearer dr1_"+String(repeating:"A",count:43),
              let obj=try? JSONSerialization.jsonObject(with:payload) as? [String:Any],
              let id=obj["request_id"] as? String,let version=obj["version"] as? Int else{
            client?.urlProtocol(self,didFailWithError:URLError(.badServerResponse));return
        }
        Self.lock.lock();Self.bodies.append(obj);let bad=Self.malformed;Self.lock.unlock()
        let response=HTTPURLResponse(url:request.url!,statusCode:200,httpVersion:"HTTP/1.1",headerFields:["Content-Type":"application/json"])!
        let body=try! JSONSerialization.data(withJSONObject:["version":version,"request_id":bad ? "wrong" : id,"text":"Risposta"])
        client?.urlProtocol(self,didReceive:response,cacheStoragePolicy:.notAllowed)
        client?.urlProtocol(self,didLoad:body);client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading(){}
}
final class DexResponsesEngineTests:XCTestCase {
    private func engine(_ context:Bool)throws->DexResponsesEngine{
        let config=URLSessionConfiguration.ephemeral;config.protocolClasses=[DexRelayProtocol.self]
        return try DexResponsesEngine(endpoint:"https://dex-relay.invalid/v1/dex-answer",relayToken:"dr1_"+String(repeating:"A",count:43),ownerApproved:true,contextConsent:context,configuration:config)
    }
    private func ask(_ e:DexResponsesEngine,_ question:String,_ success:Bool=true){
        let done=expectation(description:"relay reply")
        e.answer(question){result in
            if success {XCTAssertEqual(try? result.get(),"Risposta")} else {if case .success=result {XCTFail("expected rejection")}}
            done.fulfill()
        };wait(for:[done],timeout:3)
    }
    func testDefaultDoesNotSendHistory()throws{
        DexRelayProtocol.reset();let e=try engine(false);defer{e.cancel()}
        ask(e,"Prima");ask(e,"Seconda");let requests=DexRelayProtocol.snapshot();XCTAssertEqual(requests.count,2)
        for r in requests{XCTAssertEqual(r["version"] as? Int,1);XCTAssertNil(r["history"])}
    }
    func testContextRequiresRetiredTurnAndBoundedHistory()throws{
        DexRelayProtocol.reset();let e=try engine(true);defer{e.cancel()}
        ask(e,"Prima");ask(e,"Non autorizzata",false);XCTAssertEqual(DexRelayProtocol.snapshot().count,1)
        e.confirmPriorTurnRetired();e.confirmPriorTurnRetired();ask(e,"Seconda")
        e.confirmPriorTurnRetired();ask(e,"Terza");e.confirmPriorTurnRetired();ask(e,"Quarta")
        let r=DexRelayProtocol.snapshot();XCTAssertEqual(r.count,4)
        let history=r.map{$0["history"] as? [[String:String]] ?? []}
        XCTAssertEqual(history[0],[]);XCTAssertEqual(history[1],[ ["question":"Prima","answer":"Risposta"] ])
        XCTAssertEqual(history[2].map{$0["question"]!},["Prima","Seconda"])
        XCTAssertEqual(history[3].map{$0["question"]!},["Seconda","Terza"])
        e.cancel();ask(e,"Dopo revoca",false);XCTAssertEqual(DexRelayProtocol.snapshot().count,4)
    }
    func testReplyCorrelationMismatchCloses()throws{
        DexRelayProtocol.reset(malformed:true);let e=try engine(true);defer{e.cancel()}
        ask(e,"Prima",false);e.confirmPriorTurnRetired();ask(e,"Dopo errore",false);XCTAssertEqual(DexRelayProtocol.snapshot().count,1)
    }
}
