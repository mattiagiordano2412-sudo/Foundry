import Foundation
import CDexVoice

public protocol DexAnswerEngine: AnyObject {
    func answer(_ transcript:String,completion:@escaping(Result<String,Error>)->Void)
    func cancel()
}
// App-side optional context, committed only at next authenticated local turn.
protocol DexDeliveredContextEngine:AnyObject {func confirmPriorTurnRetired();func discardPendingContext()}
protocol Dex5SpeechEngine:AnyObject {
    func transcribe(_ pcm:Data,completion:@escaping(Result<String,Error>)->Void)
    func synthesize(_ text:String,completion:@escaping(Result<Data,Error>)->Void)
    func cancel()
}
extension DexSpeech:Dex5SpeechEngine { }

/// One explicit local conversation, no phone mic, no implicit AI provider.
/// Transport invokes these callbacks only on its serialized owner queue.
/// CoreBluetooth facade remains unconditionally held for this unqualified P114.
public final class Dex5Conversation {
    public enum Status:Equatable {case ready,listening,thinking,replyPrepared,replyUploaded,cancelled,failed,closed}
    public enum Failure:Error {case invalidSetup}
    private var turn=d5p_turn()
    private let capture:UnsafeMutablePointer<UInt8>,reply:UnsafeMutablePointer<UInt8>
    private let captureSize=960000,replySize:Int
    private let speech:Dex5SpeechEngine,engine:DexAnswerEngine,clock:()->UInt32
    private enum Work { case idle,recognizing,answering,rendering,fallback }
    private var work=Work.idle
    private var fallbackAttempted=false
    private var alive=true,epoch:UInt64=0,hasPending=false
    private var storageReleased=false
    public private(set) var status=Status.ready
    public var onStatus:((Status)->Void)?
    var revoke:(()->Void)?
    var authorized:(()->Bool)?
    var beginActiveWork:(()->Bool)?
    var endActiveWork:(()->Void)?
    public convenience init(answerEngine:DexAnswerEngine,qualifiedFrameLimit:Int,
                           qualifiedTransactionUpperBoundMS:Int,clockUncertaintyMS:Int,qualifiedMultiturn:Bool=false) throws {
        try self.init(answerEngine:answerEngine,speech:DexSpeech(),frameLimit:qualifiedFrameLimit,
            txnMS:qualifiedTransactionUpperBoundMS,uncertaintyMS:clockUncertaintyMS,multiturn:qualifiedMultiturn,
            clock:{UInt32(truncatingIfNeeded:DispatchTime.now().uptimeNanoseconds/1_000_000)})
    }
    init(answerEngine:DexAnswerEngine,speech:Dex5SpeechEngine,frameLimit:Int,
         txnMS:Int,uncertaintyMS:Int,multiturn:Bool=false,clock:@escaping()->UInt32) throws {
        guard (1...1000).contains(frameLimit),(15...50).contains(txnMS),(1000...10000).contains(uncertaintyMS) else{throw Failure.invalidSetup}
        self.engine=answerEngine;self.speech=speech;self.clock=clock
        replySize=frameLimit*160
        capture=UnsafeMutablePointer<UInt8>.allocate(capacity:captureSize)
        reply=UnsafeMutablePointer<UInt8>.allocate(capacity:replySize)
        capture.initialize(repeating:0,count:captureSize);reply.initialize(repeating:0,count:replySize)
        guard d5p_init(&turn,capture,captureSize,reply,replySize,UInt32(frameLimit),UInt32(txnMS),UInt32(uncertaintyMS),clock()), (!multiturn || d5p_allow_multiturn(&turn)) else{
            capture.deinitialize(count:captureSize);capture.deallocate();reply.deinitialize(count:replySize);reply.deallocate()
            storageReleased=true
            throw Failure.invalidSetup
        }
    }
    private func state(_ s:Status){status=s;onStatus?(s)}
    private func transportAlive()->Bool {alive && (authorized?() == true)}
    func watch(_ kind:UInt8,_ data:Data) {
        guard transportAlive() else{fail();return}
        let priorUploaded=turn.state==D5P_DONE && status == .replyUploaded
        let result=data.withUnsafeBytes { p in
            d5p_input_record(&turn,UInt32(kind),p.bindMemory(to:UInt8.self).baseAddress,p.count,clock())
        }
        switch result {
        case D5P_INPUT_START:
            guard work == .idle,!hasPending else{fail();return}
            if priorUploaded {(engine as? DexDeliveredContextEngine)?.confirmPriorTurnRetired()}
            fallbackAttempted=false
            state(.listening)
        case D5P_INPUT_AUDIO: break
        case D5P_INPUT_END:
            guard work == .idle else{fail();return}
            var n=0
            guard let p=d5p_capture(&turn,&n),n>=3200 else{fail();return}
            let input=Data(bytes:p,count:n);d5p_discard_capture(&turn)
            guard beginActiveWork?() ?? true else{requestCancel();return}
            work = .recognizing;epoch &+= 1;let token=epoch
            state(.thinking)
            speech.transcribe(input){[weak self] result in
                DispatchQueue.main.async{self?.recognized(result,token)}
            }
        case D5P_INPUT_CANCEL: cancelFromWatch()
        default: fail()
        }
    }
    private func recognized(_ r:Result<String,Error>,_ token:UInt64){
        guard transportAlive(),token==epoch,work == .recognizing else{return}
        guard case let .success(text)=r,!text.isEmpty else{requestCancel();return}
        work = .answering
        engine.answer(text){[weak self] result in DispatchQueue.main.async{self?.answered(result,token)}}
    }
    private func answered(_ r:Result<String,Error>,_ token:UInt64){
        guard transportAlive(),token==epoch,work == .answering else{return}
        guard case let .success(answer)=r,!answer.isEmpty else{requestCancel();return}
        work = .rendering
        speech.synthesize(answer){[weak self] result in DispatchQueue.main.async{self?.rendered(result,token)}}
    }
    private func rendered(_ r:Result<Data,Error>,_ token:UInt64){
        guard transportAlive(),token==epoch,work == .rendering else{return}
        guard case let .success(data)=r else{requestCancel();return}
        var local=data
        // The watch stores a complete reply: 80 samples / frame, 16kHz.
        // 1000 frames are only five seconds. Never clip a sentence or blindly
        // overflow its qualified buffer; use a single explicit short fallback.
        if local.count>replySize {
            local.resetBytes(in:local.startIndex..<local.endIndex);local.removeAll()
            (engine as? DexDeliveredContextEngine)?.discardPendingContext()
            guard !fallbackAttempted,replySize>=32000 else{requestCancel();return}
            fallbackAttempted=true
            let short=replySize>=64000 ? "Risposta troppo lunga." : "Troppo lunga."
            speech.synthesize(short){[weak self] result in DispatchQueue.main.async{self?.renderedFallback(result,token)}}
            // Stale duplicate callbacks from the original synthesis may arrive
            // before or after this retry; changing phase gates them out.
            work = .fallback
            return
        }
        acceptRendered(local,token)
    }
    private func renderedFallback(_ r:Result<Data,Error>,_ token:UInt64){
        guard transportAlive(),token==epoch,work == .fallback else{return}
        guard case let .success(data)=r,data.count<=replySize else{requestCancel();return}
        acceptRendered(data,token)
    }
    private func acceptRendered(_ data:Data,_ token:UInt64){
        guard transportAlive(),token==epoch,work == .rendering || work == .fallback else{return}
        var local=data
        let accepted=local.withUnsafeBytes { p in
            d5p_set_reply(&turn,p.bindMemory(to:UInt8.self).baseAddress,p.count,clock())
        }
        local.resetBytes(in:local.startIndex..<local.endIndex);local.removeAll()
        work = .idle;endActiveWork?()
        guard accepted else{requestCancel();return}
        state(.replyPrepared)
    }
    func prepare(_ id:UInt64,_ count:Int,_ budget:Int,_ limit:Int)->[(UInt8,Data)]?{
        guard transportAlive(),(1...8).contains(count),budget==count*249,limit==249,
              let p=d5p_prepare(&turn,id,UInt32(count),budget,UInt32(limit),clock()) else{fail();return nil}
        var records=[(UInt8,Data)]();records.reserveCapacity(count)
        for i in 0..<count{
            var k:UInt8=0,n=0
            guard let b=d5p_record_data(p,UInt32(i),&k,&n),n>0,n<=221 else{fail();return nil}
            records.append((k,Data(bytes:b,count:n)))
        }
        hasPending=true
        return records
    }
    func committed(_ id:UInt64){
        guard transportAlive(),hasPending,d5p_commit(&turn,id,clock()) else{fail();return}
        hasPending=false
        if turn.state==D5P_DONE {state(.replyUploaded)}
        if turn.state==D5P_CANCELLED {cancelFromWatch()}
        // Upload is not playback proof. Only a strictly newer authenticated
        // START from a qualified watch owner may begin another media turn.
    }
    public func requestCancel(){
        guard alive else{return}
        if turn.state==D5P_DONE {let end=revoke;close();end?();return}
        epoch &+= 1;work = .idle;endActiveWork?();speech.cancel();engine.cancel()
        d5p_request_cancel(&turn)
        // State is terminal only after authenticated cancellation commits.
    }
    private func cancelFromWatch(){
        epoch &+= 1;work = .idle;endActiveWork?();speech.cancel();engine.cancel();state(.cancelled)
    }
    private func fail(){
        guard alive else{return};state(.failed);let end=revoke;close(keepStatus:true);end?()
    }
    public func close(){close(keepStatus:false)}
    private func close(keepStatus:Bool){
        guard alive else{return};alive=false;epoch &+= 1;work = .idle;hasPending=false
        endActiveWork?();beginActiveWork=nil;endActiveWork=nil;speech.cancel();engine.cancel();d5p_close(&turn);authorized=nil;revoke=nil
        if !keepStatus {state(.closed)}
    }
    deinit{
        if !storageReleased {
            d5p_close(&turn)
            capture.deinitialize(count:captureSize);capture.deallocate()
            reply.deinitialize(count:replySize);reply.deallocate()
        }
    }
}
#if os(iOS)
import UIKit

/// Finite OS-granted task for an actual authenticated, user-initiated END.
/// Separate from short BLE mailbox leases. No timer to keep OS awake.
private final class Dex6ActiveAnswerLease {
    private var task:UIBackgroundTaskIdentifier = .invalid
    let consent:Bool
    var expire:(()->Void)?
    init(consent:Bool){self.consent=consent}
    func begin()->Bool{
        if !consent{return UIApplication.shared.applicationState == .active}
        guard task == .invalid else{return false}
        task=UIApplication.shared.beginBackgroundTask(withName:"Dex active answer"){[weak self] in
            self?.expire?();self?.end()
        }
        return task != .invalid
    }
    func end(){if task != .invalid{let id=task;task = .invalid;UIApplication.shared.endBackgroundTask(id)}}
    deinit{let id=task;if id != .invalid{DispatchQueue.main.async{UIApplication.shared.endBackgroundTask(id)}}}
}
extension Dex6HeldWakePhone {
    /// Explicit local binding. Owner must separately authorize future background
    /// speech/API work and the underlying qualified Bluetooth connection.
    public func bind(_ conversation:Dex5Conversation,backgroundWorkConfirmed:Bool) {
        let work=Dex6ActiveAnswerLease(consent:backgroundWorkConfirmed)
        work.expire={[weak self,weak conversation] in conversation?.close();self?.stop()}
        conversation.beginActiveWork={work.begin()}
        conversation.endActiveWork={work.end()}
        conversation.authorized={[weak self] in self?.hasCurrentAuthority() == true}
        conversation.revoke={[weak self] in self?.stop()}
        onWatchData={[weak conversation] kind,data in conversation?.watch(kind,data)}
        prepareLocalWindow={[weak conversation] id,count,budget,limit in conversation?.prepare(id,count,budget,limit)}
        onWindowCommitted={[weak conversation] id in conversation?.committed(id)}
        onClosed={[weak conversation] in conversation?.close()}
    }
    public static func authorizeLocalSpeech(_ done:@escaping(Bool)->Void){DexSpeech.authorize(done)}
}
#endif
