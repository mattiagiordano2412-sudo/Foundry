# Ultimate Spider-Man Mobile — consolidamento R11 (30 dicembre 2026)

## Base e ambito

- Repository: `mattiagiordano2412-sudo/Foundry`; ramo sorgente più recente `usm-r11-mobile-qa`, commit `8a723616e7763297f20d07320b22849939c40696`.
- Verificati 17 rami USM e 125 commit distinti raggiungibili. Il progetto pubblico contiene il port/runtime iOS e adapter GPL, **non** il gioco originale, il relativo AOT privato, i dati proprietari o materiale di firma.
- Lo script R11 ricostruisce il runtime da una dipendenza pubblica GPL fissata al commit `6a400c34d961136130b5cdc5237336f87fc0f2f5` e applica 48 overlay SHA-256 (43 pre, 5 post). Nessuna risorsa originale aggiunta al repository.
- La branch di consolidamento conserva R11: i rami storici restano immutati. Non unire alla cieca rami che sono canali di pacchetti o che contengono versioni più vecchie dello stesso runtime.

## Inventario dei checkpoint

| Ramo | Head | Decisione |
|---|---|---|
| usm-ios-smoke-only | 0c23b48 | Antenato di R11; test shell originale |
| usm-ios-boot-probe | 5861c82 | Diagnostica sintetica alternativa, non runtime giocabile |
| usm-direct-original-menu-only | e01ed37 | Antenato: navigazione menu originale |
| usm-r5-context-touch-source-only | 29c5fea | Prototipo touch divergente, superato da R11 |
| usm-r5-mobile-polish-source-only | 1c1da6f | Antenato: viewport, camera, rendering |
| usm-r6-original-menu-pointer-only | 58fc5ea | Prototipo menu e tracce diagnostiche; R11 integra e migliora la navigazione, tipografia, profilo e popup |
| usm-r6-full-mobile-source-only | 8c76fda | Antenato: runtime integrato |
| usm-r8-arm-sdk-fallback | 3e02c0d | Variante CI, nessuna funzionalità esclusiva |
| usm-r8-device-first | ed9e79b | Variante CI device-first |
| usm-r9-arm-fallback | 7133db2 | Variante CI, nessuna funzionalità esclusiva |
| usm-r9-mobile-polish-source-only | 58041bc | Antenato: Duo, HUD e tocco |
| usm-mobile-updates-v1 | 17dd3df | Canale pacchetti firmati: contiene solo README e latest.usmpatch |
| usm-mobile-updates-r10 | 8c56b3a | Canale pacchetti firmati: mantenere separato dal sorgente |
| usm-r10-module-dev | d2a4b8d | Antenato: runtime moduli e fixture UI |
| usm-r10-module-intel | 2b57e26 | Antenato: compatibilità Darwin |
| usm-r10-device-artifact | b0c2703 | Antenato: compilazione device |
| usm-r11-mobile-qa | 8a72361 | Base consolidata, overlay completi e QA |

## Stato delle due funzionalità richieste

**Multiplayer:** esiste realmente il prototipo Duo (host + un amico), privato su stessa rete Wi-Fi IPv4: inviti autenticati, controllo identità, UDP, posa 66 ossa, interpolazione e rendering remoto della ragnatela. Il codice impone due slot: `uso2_wire.c` rifiuta slot > 1, `uso2_relay.h` contiene `member[2]`, `duo-integration/live.c` gestisce un solo peer remoto. Il lobby nativo offre Host/Join, non un terzo partecipante. Gli artefatti Duo sono separati da quelli single-player. Il trasporto è testato con datagrammi UDP locali e fixture; non è dimostrata una partita fra iPhone fisici, la connessione tramite Internet o un server pubblico operativo.

Per arrivare a tre partecipanti servono sessioni per-peer, protocollo versionato e routing a più destinatari (o host autorevole), due stati remoti indipendenti di pose, interpolazione, ragnatele e nominativi, gestione slot e disconnessioni, UI lobby e prove su tre dispositivi. Una sola costante cambiata non basta.

**Costumi:** i quattro ID di protocollo Classic, Black Suit, Wrestling e Arachno-Man sono definiti in `simulator-smoke/online-prep/online_ref.py`; non costituiscono un menu funzionante. Non è stato trovato un flusso mobile verificato di selezione, sblocco o applicazione locale. I preset grafici original/comic/restored/HD non sono costumi. Non inventare offset o sblocchi del gioco: occorre il backend originale verificato.

## Prove sperimentali separate e integrazione cooperativa

`experiments/uso3` implementa un protocollo distinto e un router per tre partecipanti con chiavi separate, fan-out autenticato e controlli anti-replay. Il test usa tre endpoint UDP reali in loopback, 300 campioni sintetici e 600 consegne. Non entra nel runtime Duo attuale e non è multiplayer giocabile.

`experiments/wardrobe` contiene un contratto di selezione fail-closed con stati originali verificabili, senza offset, asset, sblocchi inventati o menu esposto. È una prova sintetica, non il menu costumi effettivo.

### Cooperativa a tre: collegamento sorgente R11

- `experiments/coop4` contiene USO4 con pose e snapshot, richieste inoltrate esclusivamente all'host, aggiornamento coerente, ritrasmissione e gestione replay/riconnessione; USO4R usa il codec rigido già verificato per le 66 ossa. Il test esegue 300 pose e 60 rig reali UDP in loopback, rispettivamente 600 e 120 consegne autenticate.
- Il reducer host è collegato al trasporto: soltanto la prova originale indipendente autorizza progressi e completamento, ordine di arrivo gare, checkpoint e disconnessioni. Il client in disaccordo con l'evento originale resta in attesa; non simula un successo.
- Il runtime R11 reale adesso mantiene indipendentemente due record remoti, prepara il rendering e i nomi per slot e conserva l'ABI Duo. La nuova sessione alimenta il peer bank attraverso i pacchetti rig autenticati; test con tre socket e matrici sintetiche, non gioco vero. La modalità Duo continua a negoziare due slot; il nuovo bridge è compilabile separatamente, non abilitato.
- `experiments/three_ui`: lobby nativa host/join a tre e HUD autoritativo, presentazione disabilitata senza la prova del runtime. La città completa (NPC, traffico, collisioni, nemici e danni) e la cooperativa nei crimini/gare originali richiedono la verifica dei veri hook e della vita degli attori. Il codice stock disattiva la presentazione Duo nelle missioni attive: non rimuovere questa guardia prima di una prova reale.
- L'archivio privato e il codice generato dal gioco non fanno parte del repo né degli artefatti pubblici.

## Collaudo eseguito

- Apple CI esistente R11: [run 52787535014](https://github.com/mattiagiordano2412-sudo/Foundry/actions/runs/52787535014), entrambi i macOS worker riusciti. Artefatto arm64 iPhoneOS: 73 compilazioni base, 0 errori; archivi `libusm_public_runtime.a`, `libduo_transport.a`, `libusm_duo_runtime.a`. Questo prova compilazione, **non** il link dell'eseguibile finale o l'esecuzione del gioco.
- Archivio originale macOS-15 verificato SHA-256 `ab07c255908832ab26d17444a08a286bf8ae2b63cd8f4fa33bd99cf8a45cd846`.
- Test host della branch consolidata su sorgente R11 effettivo: **53 suite passate, zero errori, zero saltate**. Di queste, 45 eseguibili senza ulteriori dipendenze; otto con la dipendenza GPL pubblica già presente su host Linux. Test reali di input, geometria, camera, menu touch, persistenza sintetica, Free Roam, rendering e percorso audio sintetico, protocollo e UDP loopback.
- Sei test storici correggono aspettative obsolete senza cambiare il runtime: token Webzip combinato distinto da L2/R2; hold Jump-to-swing e due hitbox separate; eccezioni per mappa/profilo/Resume; nuovo percorso impostazioni color grade; Start e scroll menu consumati prima del movimento. Le asserzioni di non sovrapposizione, 44 pt, protezione del salvataggio e assenza di input sintetico restano attive.
- Quattro difetti source-level corretti: il runtime standard non deve riferire `usm_duo_confirm_tick` (compilazione separata dello shim USER32 Duo e controllo simboli Mach-O in CI); il comando R2 in Spider/escape con hold-to-swing ora proietta il prompt su Jump invece di far sparire l'azione. Il test geometrico espande a 36.864 combinazioni. Il modulo math, esplicitamente disabilitato in questa release, non deve lasciare riferimenti ai descrittori privati: il parser rifiuta integralmente gli aggregati misti, senza indebolire la variante abilitata. La prova CI Ubuntu GCC 15.2 ha rivelato una differenza PCM di arrotondamento; riprodotta con FMA nativa e risolta con contratto di calcolo deterministico anche in sound.c, senza indebolire la verifica byte-per-byte. Il co-occorrere effettivo della scena nel gioco originale non è ancora provato.
- I canali pubblici v1/R10 contengono ciascuno soltanto un manifesto firmato di configurazione di 288 byte (ABI 9, versione 10, un valore opacità). Non sono versioni complete del gioco; non unire o reinstallare a parità di versione. La chiave di produzione non è verificata; non vengono lette chiavi private.
- Test firma RSA temporanea in memoria, alterazioni, replay, rollback, record tipizzati, percorsi e origine HTTPS; nessuna chiave di produzione letta. L'archivio codec Bink pubblico è compilato separatamente nella nuova CI Apple e non contiene musiche o dati del gioco.
- Nessuna verifica dichiarata su gioco completo o dispositivo fisico.

## Riproduzione

    python3 simulator-smoke/verify_r11_host.py --report r11-host-qa.json

Con checkout locale della dipendenza pubblica al commit fissato sopra:

    python3 simulator-smoke/verify_r11_host.py --upstream-source /percorso/checkout-gpl --report r11-full-source-qa.json

L'harness lavora in una copia temporanea, verifica gli overlay e non modifica il checkout. Le prove di rete usano loopback locale. Non richiedono dati del gioco originale.
