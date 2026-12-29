import SwiftUI
import Foundation
import Security
import UIKit
import Dex5Poll

@MainActor final class RelayModel:ObservableObject {
    @Published var peer = ""
    @Published var endpoint = ""
    @Published var token = ""
    @Published var costConsent=false
    @Published var backgroundConsent=false
    @Published var message="Firmware P114 non ancora qualificato. Connessione disabilitata."
    @Published var code=""
    @Published var armReady=false
    @Published var connected=false
    // Qualification cannot be altered from UI or a user-entered switch.
    // Measured frame/clock contract has no value for this unqualified build.
    private struct Policy {let frameCap:Int;let transactionMS:Int;let uncertaintyMS:Int}
    private static let qualifiedPolicy:Policy?=nil
    var released:Bool{Dex6HeldWakePhone.nativeProfileQualified && Self.qualifiedPolicy != nil}
    private var phone:Dex6HeldWakePhone?
    private var conversation:Dex5Conversation?
    private var seed=Data()
    func connect(){
        guard released,let policy=Self.qualifiedPolicy,let id=UUID(uuidString:peer),
              costConsent, !endpoint.isEmpty,!token.isEmpty else {message="Prima occorre qualificare firmware e accesso AI.";return}
        do {
            let engine=try DexResponsesEngine(endpoint:endpoint,relayToken:token,ownerApproved:costConsent)
            let turn=try Dex5Conversation(answerEngine:engine,qualifiedFrameLimit:policy.frameCap,
                   qualifiedTransactionUpperBoundMS:policy.transactionMS,clockUncertaintyMS:policy.uncertaintyMS)
            let p=Dex6HeldWakePhone()
            p.bind(turn,backgroundWorkConfirmed:backgroundConsent)
            turn.onStatus={[weak self] s in
                guard let self=self else{return}
                switch s{
                case .ready: self.message="Pronto. Tocca Dex sull'orologio."
                case .listening: self.message="Ascolto dall'orologio."
                case .thinking: self.message="Sto preparando la risposta."
                case .replyPrepared: self.message="Risposta pronta per il P114."
                case .replyUploaded: self.message="Risposta trasferita; riproduzione non verificata."
                case .cancelled: self.message="Conversazione annullata."
                case .failed: self.message="Interruzione sicura."
                case .closed: self.connected=false;self.armReady=false;self.clearSeed()
                }
            }
            p.onArmReady={[weak self] in self?.armReady=true;self?.message="Orologio trovato. Genera un codice e inseriscilo sul P114."}
            phone=p;conversation=turn;token=""
            try p.connect(selected:id,ownerConfirmed:true,backgroundConfirmed:backgroundConsent,qualifiedReadValueLimit:249)
            connected=true;message="Connessione iniziale..."
        }catch{stop();message="Connessione non autorizzata o configurazione non valida."}
    }
    func makeSeed(){
        guard released,armReady,phone?.canArm==true else{return}
        clearSeed();var b=[UInt8](repeating:0,count:16)
        let rc=b.withUnsafeMutableBytes{SecRandomCopyBytes(kSecRandomDefault,$0.count,$0.baseAddress!)}
        if rc==errSecSuccess,b.contains(where:{$0 != 0}){seed=Data(b);code=b.map{String(format:"%02X",$0)}.joined()}
        for i in b.indices{b[i]=0}
    }
    func arm(){
        guard released,armReady,seed.count==16,let p=phone else{return}
        do{try p.arm(typedSeed:&seed,localSubmitConfirmed:true);message="Associazione in corso..."}
        catch{stop();message="Associazione interrotta."}
        clearSeed();armReady=false
    }
    func clearSeed(){seed.resetBytes(in:seed.startIndex..<seed.endIndex);seed.removeAll();code=""}
    func stop(){clearSeed();phone?.stop();conversation?.close();phone=nil;conversation=nil;token="";connected=false;armReady=false}
}
@main struct DexRelayApp:App {
    @StateObject private var model=RelayModel()
    @Environment(\.scenePhase) private var scenePhase
    var body:some Scene {
        WindowGroup{
            NavigationStack{
                Form{
                    Section {
                        HStack{
                            Circle().fill(model.released ? Color.green : Color.orange).frame(width:12,height:12)
                            Text(model.released ? "Profilo qualificato" : "Laboratorio • non installabile").font(.headline)
                        }
                        Text(model.message).font(.subheadline)
                        if !model.released {Text("Questo relay non tenta di collegarsi al firmware originale. Il telefono non deve usare il suo microfono.").font(.footnote).foregroundStyle(.secondary)}
                    }
                    Section("Configurazione iniziale"){
                        TextField("ID dispositivo selezionato",text:$model.peer).textInputAutocapitalization(.never).autocorrectionDisabled()
                        TextField("URL HTTPS del relay autorizzato",text:$model.endpoint).textInputAutocapitalization(.never).autocorrectionDisabled()
                        SecureField("Token del relay (non chiave OpenAI)",text:$model.token)
                        Toggle("Ho autorizzato il servizio AI e gli eventuali costi",isOn:$model.costConsent)
                        Toggle("Consento risposta a iPhone bloccato (se iOS lo permette)",isOn:$model.backgroundConsent)
                        Button("Collega il P114"){model.connect()}.disabled(!model.released || model.connected || !model.costConsent)
                    }.disabled(!model.released)
                    if model.armReady {
                        Section("Associazione privata"){
                            Button("Genera codice"){model.makeSeed()}
                            if !model.code.isEmpty{
                                Text(model.code).font(.system(.body,design:.monospaced)).textSelection(.disabled)
                                Button("Ho inserito il codice sul P114"){model.arm()}
                            }
                        }
                    }
                    if model.connected {Button("Scollega",role:.destructive){model.stop()}}
                }.navigationTitle("DexOS V6")
            }
            .onChange(of:scenePhase){ phase in if phase != .active {model.clearSeed()} }
            .onReceive(NotificationCenter.default.publisher(for:UIApplication.userDidTakeScreenshotNotification)){_ in model.clearSeed()}
        }
    }
}
