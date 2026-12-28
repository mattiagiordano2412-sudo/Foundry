import SwiftUI
struct Home: View {
    @StateObject private var probe=LoopbackProof()
    @State private var mode=LoopbackProof.Browser.safari
    @State private var delay=15
    @State private var extensionEnabled=false
    var body: some View {
        NavigationView {
            Form {
                Section("Prova locale") {
                    Text("Test tecnico, senza OAuth, accesso ChatGPT, credenziali o rete esterna. Non scrive sul dispositivo.")
                    Picker("Browser",selection:$mode) {
                        ForEach(LoopbackProof.Browser.allCases) { mode in Text(mode.rawValue).tag(mode) }
                    }.disabled(probe.busy)
                    Picker("Attesa minima",selection:$delay) {
                        Text("2 secondi").tag(2);Text("15 secondi").tag(15);Text("45 secondi").tag(45)
                    }.disabled(probe.busy)
                    if mode == .safari {
                        Toggle("Prova estensione background finita",isOn:$extensionEnabled).disabled(probe.busy)
                    }
                    Button("Avvia prova") {probe.start(browser:mode,delay:delay,extensionEnabled:extensionEnabled)}.disabled(probe.busy)
                    Button("Annulla",role:.cancel){probe.cancel()}.disabled(!probe.busy)
                }
                Section("Esito") {
                    Text(probe.text).font(.headline)
                    ForEach(Array(probe.log.enumerated()),id:\.offset) { _,line in Text(line).font(.caption) }
                }
                Section("Interpretazione") {
                    Text("Successo significa solo che la richiesta HTTP locale è arrivata durante questa prova. Non dimostra OAuth o funzionamento prolungato a schermo bloccato. La sessione web Apple non intercetta callback HTTP localhost: il listener locale registra la richiesta separatamente.")
                }
            }.navigationTitle("Dex Loopback")
        }.navigationViewStyle(.stack)
    }
}
@main struct DexLoopbackApp: App {var body: some Scene {WindowGroup{Home()}}}
