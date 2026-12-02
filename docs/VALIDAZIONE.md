# Validazione dell’alpha

## Implementato

Sandbox 50 × 50 m con settore ostacoli, giocatore in terza persona, movimento analogico e accelerazione, camminata e corsa con blending, controllo d’appoggio, salto fisico con fasi, pugni in combo, quattro lame mobili, attacchi con sweep, bersagli passivi, reazioni fisiche e ragdoll recuperabile. Include pannello Admin debug, HUD landscape multitouch, comandi desktop, audio sintetico originale e preset mobile.

## Verificato

- **51 controlli automatici Godot**. Avvio, scheletro, nomi delle clip nello stato importato, escursione delle gambe, stabilità del piede in appoggio, eventi dei passi, movimento relativo alla telecamera, differenza tra corsa e camminata, arresto, cambi rapidi, tre salti ripetuti con picco misurato a circa 0,74 m, muro, rampa, piattaforma, correzione della camera e recupero fuori dall’arena.
- **Contatto e stati**. Pugno a vuoto, pugno con danno singolo, occlusione del colpo da muro, coda della combo, 100 cicli consecutivi di estrazione e retrazione, inversione rapida, contatto con artigli e cambio modalità differito.
- **Fisica e scenari**. 15 corpi di ragdoll, velocità limitate, verifica delle giunzioni, rialzo, 36 bersagli in scena con 150 corpi fisici simultanei, limiti di spawn, collisioni fra bersagli, reset, pausa e ripresa.
- **Touch sintetico**. Indici indipendenti per movimento e orbita, terzo tocco di salto, rilascio del joystick senza interferire con altri tocchi.
- **Asset**. Corpo continuo, chiuso, con normali esterne e pesi normalizzati nei due file Blender. Protagonista 13.884 triangoli, bersaglio 7.738, singola lama 152. Tre superfici GLB per personaggio. Le 48 clip del protagonista e le 18 del bersaglio superano la verifica di importazione e distinzione dei dati.
- **Controllo visivo in Cloud**. Viste ortografiche, quattro artigli, wireframe e rig, pose estreme di pugno, fendente e atterraggio. Sequenza Godot di locomozione, salto, attacco e ragdoll. Provate 28 clip nel rendering di studio a quattro fasi. [Media della validazione](previews/README.md)
- **Anteprima WebGL in Chromium.** Avvio, Admin con F1, spawn tramite clic e pressione di Artigli con un secondo dito mentre il joystick è attivo, in emulazione landscape.
- **Android debug**. Export reale dal template 4.7.2 per ARM64 e x86_64. Verifica della firma con `apksigner`.

## Passaggi di fedeltà

La revisione successiva al primo filmato è documentata con misure e una cattura comparativa. [Revisione del movimento](MOVIMENTO.md)

1. **Silhouette.** Le prime immagini mostravano raccordi a fasce su busto e spalle. La variante finale usa un unico campo implicito per la pelle, raccordi smussati ed esportazione semplificata. Il contorno degli occhi è più leggibile e le prove d’articolazione hanno guidato la diffusione dei pesi.
2. **Pose.** Corrette la direzione dell’inclinazione sul salto, la torsione sotto carico, le pose dei rialzi con appoggio di mano e piedi e l’orientamento delle lame nel sorgente. Il pugno pesante e la stoccata hanno anticipi e traiettorie distinti.
3. **Contatto.** Rivisti cadenza, ancoraggio del piede, limiti di corsa, sweep davanti ai muri, raccordo tra rampa e piattaforma e controllo della distanza della telecamera. Il movimento aggiuntivo del busto decresce con una molla smorzata.
4. **Presentazione.** Corretti gli artefatti delle ombre nel renderer Compatibility. Aggiunti test dell’anteprima WebGL, catture native, controlli per i tocchi indipendenti e riduzione dei ridisegni HUD a stato invariato.

## Funzionalità con verifica visiva parziale

- Alcune clip extra, incluse le varianti direzionali, sono presenti nelle librerie ma non sono state valutate in tutte le combinazioni di gioco.
- Il controllo della scivolata è stato osservato nelle catture desktop. Rimane da valutarlo su combinazioni estese di pendenza, cambio di direzione e frame pacing reale.
- Feedback sonoro generato e importato. La prova grafica nativa usa il driver audio Dummy.
- Safe area, vibrazione, installazione APK, ergonomia sulla presa, compatibilità Safari iOS e profilo termico richiedono hardware.

## Limiti tecnici del Cloud

| Strumento | Configurazione |
| --- | --- |
| Godot | 4.7.2 stable, Compatibility, test headless e Xvfb |
| Renderer di prova | OpenGL 4.5 Mesa 25.0.7 llvmpipe, rendering software |
| Blender | 4.3.2, Cycles CPU. Denoising OpenImageDenoise indisponibile nel pacchetto |
| Pipeline | Python 3.12.14, NumPy 2.5.5 e scikit-image 0.26.0, FFmpeg 7.1.5 |
| Android | OpenJDK 21, template Godot 4.7.2, Build Tools 35.0.1. Nessun dispositivo elencato da ADB e nessun /dev/kvm |
| iOS | Preset disponibile. Compilazione e firma richiedono macOS, Xcode e provisioning |

La modalità 30 FPS imposta un limite e riduce la frequenza dell’idle dei nemici. I target di 30 e 60 FPS restano da misurare sul dispositivo. I dati dei test headless riguardano il comportamento simulato.

## Margini di miglioramento del game feel

- Misurare lo scivolamento residuo del tallone alle velocità intermedie e sugli appoggi stretti. Usare le registrazioni per calibrare meglio la cadenza e il rilascio delle ancore.
- Rivedere volume di spalle, ginocchia e polsi nelle flessioni più profonde. La mesh finale è triangolata per il runtime e alcuni raccordi si comprimono negli estremi.
- Confrontare profondità dei colpi e durata di recupero con sessioni su touch reale. Provare spostamento del peso e timing al rallentatore con bersagli adiacenti.
- Profilare in particolare GPU, ombre e costo di gruppi di ragdoll su telefoni Android di fasce diverse.
