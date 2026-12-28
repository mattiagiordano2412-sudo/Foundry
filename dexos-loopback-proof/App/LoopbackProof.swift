import SwiftUI
import Network
import Security
import AuthenticationServices
import UIKit

final class LoopbackProof: NSObject, ObservableObject, ASWebAuthenticationPresentationContextProviding {
    enum Browser: String, CaseIterable, Identifiable {
        case safari = "Browser di sistema"
        case authSession = "Sessione web Apple"
        var id: String { rawValue }
    }
    @Published var text = "Nessuna prova eseguita"
    @Published private(set) var busy = false
    @Published private(set) var log: [String] = []
    private var listener: NWListener?
    private var connections: [ObjectIdentifier:NWConnection] = [:]
    private var webSession: ASWebAuthenticationSession?
    private var deadline: DispatchWorkItem?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    private var id = UUID()
    private var nonce = ""
    private var port: UInt16 = 0
    private var firstPage: TimeInterval?
    private var launchAt: TimeInterval = 0
    private var delay = 15
    private var maximum = 90.0
    private var consumed = false
    private var mode: Browser = .safari
    private var extended = false
    private var now: TimeInterval { ProcessInfo.processInfo.systemUptime }

    private func note(_ value:String) {
        log.append(value)
        if log.count > 16 { log.removeFirst() }
    }
    private func randomNonce() -> String? {
        var bytes = [UInt8](repeating:0,count:24)
        let status = bytes.withUnsafeMutableBytes { raw -> OSStatus in
            guard let p = raw.baseAddress else { return errSecParam }
            return SecRandomCopyBytes(kSecRandomDefault,raw.count,p)
        }
        guard status == errSecSuccess else { return nil }
        return bytes.map { String(format:"%02x",$0) }.joined()
    }
    func start(browser:Browser, delay:Int, extensionEnabled:Bool) {
        guard !busy else { return }
        guard let state = randomNonce() else { text = "Generazione nonce non riuscita"; return }
        id = UUID(); let current = id
        nonce = state; port = 0; firstPage = nil; consumed = false
        self.delay = delay; mode=browser; extended=extensionEnabled && browser == .safari
        log=[]; text="Avvio listener locale"; busy=true
        launchAt=now
        do {
            let parameters=NWParameters.tcp
            // Bind strictly to the IPv4 loopback; never advertise or listen on LAN.
            parameters.requiredLocalEndpoint = .hostPort(host:"127.0.0.1",port:.any)
            let l=try NWListener(using:parameters,on:.any)
            listener=l
            l.stateUpdateHandler = { [weak self] value in
                guard let self=self,self.id==current,self.busy else {return}
                switch value {
                case .ready:
                    guard self.port == 0, let p=l.port else { return }
                    self.port=p.rawValue; self.openBrowser(current)
                case .failed(let e): self.finish("Listener non disponibile: \(e.localizedDescription)")
                default:break
                }
            }
            l.newConnectionHandler = { [weak self] c in
                guard let self=self,self.id==current,self.busy else { c.cancel(); return }
                self.accept(c,id:current)
            }
            l.start(queue:.main)
            let work=DispatchWorkItem { [weak self] in if self?.id==current { self?.finish("Tempo scaduto; callback non verificato") } }
            deadline=work; DispatchQueue.main.asyncAfter(deadline:.now()+maximum,execute:work)
        } catch { finish("Avvio listener non riuscito: \(error.localizedDescription)") }
    }
    private func openBrowser(_ current:UUID) {
        guard busy,current==id,port>0,
              let url=URL(string:"http://127.0.0.1:\(port)/start?state=\(nonce)") else { finish("Indirizzo locale non valido");return }
        note("Listener pronto su 127.0.0.1 (porta effimera)")
        text="Apri la pagina, aspetta \(delay) s, tocca verifica"
        if extended {
            let task = UIApplication.shared.beginBackgroundTask(withName:"Local callback diagnostic") { [weak self] in
                guard let self=self,self.busy,self.id==current else { return }
                self.finish("Tempo di esecuzione in background terminato; nessuna prova")
            }
            backgroundTask=task
            if task == .invalid { note("Estensione background non concessa") }
        }
        switch mode {
        case .safari:
            UIApplication.shared.open(url,options:[:]) { [weak self] ok in
                guard let self=self,self.busy,self.id==current else {return}
                if !ok {self.finish("Apertura browser non riuscita")}
            }
        case .authSession:
            // Apple offers only custom-scheme or associated-HTTPS callback matchers.
            // We do NOT request HTTP as a callback scheme. Actual success is only
            // an independent HTTP request received by our loopback listener.
            let session=ASWebAuthenticationSession(url:url,callbackURLScheme:nil) { [weak self] _,_ in
                DispatchQueue.main.async { [weak self] in
                    guard let self=self,self.busy,self.id==current,!self.consumed else {return}
                    self.finish("Sessione web terminata senza callback HTTP verificato")
                }
            }
            session.presentationContextProvider=self
            session.prefersEphemeralWebBrowserSession=true
            webSession=session
            if !session.start() {finish("Sessione web Apple non avviata")}
        }
    }
    func presentationAnchor(for session:ASWebAuthenticationSession) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes.compactMap{$0 as? UIWindowScene}.flatMap{$0.windows}.first{$0.isKeyWindow} ?? ASPresentationAnchor()
    }

    private func accept(_ c:NWConnection,id current:UUID) {
        guard connections.count < 4,
              case let .hostPort(host,_) = c.endpoint,
              host == NWEndpoint.Host("127.0.0.1") else { c.cancel(); return }
        let key=ObjectIdentifier(c); connections[key]=c
        c.start(queue:.main)
        receive(c,key:key,current:current,buffer:Data())
        DispatchQueue.main.asyncAfter(deadline:.now()+5) { [weak self] in
            guard let self=self,self.id==current,let active=self.connections.removeValue(forKey:key) else {return}
            active.cancel()
        }
    }
    private func receive(_ c:NWConnection,key:ObjectIdentifier,current:UUID,buffer:Data) {
        c.receive(minimumIncompleteLength:1,maximumLength:ProbeHTTP.maxHeader-buffer.count) { [weak self] incoming,_,ended,error in
            guard let self=self,self.id==current,self.busy,self.connections[key] != nil else {c.cancel();return}
            let data=buffer+(incoming ?? Data())
            if data.range(of:Data("\r\n\r\n".utf8)) != nil {
                self.respond(c,key:key,current:current,route:ProbeHTTP.route(data,port:self.port,nonce:self.nonce))
            } else if error != nil || ended || data.count>=ProbeHTTP.maxHeader {
                self.close(key)
            } else {self.receive(c,key:key,current:current,buffer:data)}
        }
    }
    private func respond(_ c:NWConnection,key:ObjectIdentifier,current:UUID,route:ProbeHTTP.Route) {
        let html:String
        var status="200 OK", valid=false
        if now-launchAt > maximum || consumed {
            status="410 Gone";html="<h1>Prova terminata</h1>"
        } else {
            switch route {
            case .start:
                if firstPage == nil {firstPage=now;note("Pagina locale ricevuta")}
                html="<h1>Prova locale DexOS</h1><p>Nessun login, nessun servizio esterno. Aspetta almeno \(delay) secondi dalla prima apertura, poi tocca il collegamento.</p><p><a href='/auth/callback?state=\(nonce)'>Verifica il callback locale</a></p>"
            case .callback:
                if let opened=firstPage, now-opened >= Double(delay) {
                    consumed=true;valid=true
                    let state = UIApplication.shared.applicationState
                    let elapsed=String(format:"%.1f",now-opened)
                    let label = state == .background ? "background" : state == .active ? "attivo" : "inattivo"
                    note("Callback HTTP autentico dopo \(elapsed) s; app: \(label)")
                    text="Callback locale verificato (\(elapsed) s, \(label))"
                    html="<h1>Callback verificato</h1><p>Torna all’app. Nessuna autorizzazione è stata eseguita.</p>"
                } else {
                    status="425 Too Early";html="<h1>Attendi ancora</h1><p>Riprova dopo \(delay) secondi dall’apertura.</p><a href='/auth/callback?state=\(nonce)'>Riprova verifica</a>"
                }
            case .reject:
                status="400 Bad Request";html="<h1>Richiesta non valida</h1>"
            }
        }
        let accepted=valid
        c.send(content:ProbeHTTP.reply(status:status,body:html),completion:.contentProcessed{[weak self] _ in
            guard let self=self,self.id==current else { c.cancel();return }
            self.close(key)
            if accepted && self.busy {self.finish(self.text)}
        })
    }
    private func close(_ key:ObjectIdentifier) {connections.removeValue(forKey:key)?.cancel()}
    func cancel(){if busy {finish("Prova annullata")}}
    private func finish(_ summary:String) {
        busy=false;id=UUID();deadline?.cancel();deadline=nil
        listener?.cancel();listener=nil
        for c in connections.values {c.cancel()};connections.removeAll()
        webSession?.cancel();webSession=nil
        if backgroundTask != .invalid {UIApplication.shared.endBackgroundTask(backgroundTask);backgroundTask = .invalid}
        nonce="";port=0;text=summary
    }
}
