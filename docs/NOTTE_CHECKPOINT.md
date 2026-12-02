# Sessione notturna – Alpha Sandbox

- Data UTC: 2026-12-02T22:55:07Z
- Ramo: forest-town-beta
- Base Cloud: 580f18eaf4eb48426f5a5814dfaefe6b745274a2. Il checkout non aveva HEAD né remoti. Il commit radice conserva i file locali già presenti. I build ignorati sono rimasti sul disco.
- Godot 4.7.2, Blender 4.3.2. Profili esistenti Android Debug, iOS e Web Preview.
- La 0.5.0 avvia scenes/sandbox/sandbox.tscn. Nessuna scena della cittadina nel checkout.
- Artefatti precedenti: /workspace/shared/Showcase/Showcase-Pugni.mp4 e Showcase-Artigli.mp4.
- Ultimo comando verificato: git switch -c forest-town-beta.
- Prossimo passo: costruire la sezione strada/distributore/cabine/bosco sul controller esistente, avviarla in Godot e committare il primo percorso.

## Milestone 1 – Sezione avviabile

- File: scenes/forest_town/forest_town.tscn, scripts/forest_town, kit GLB e sorgente Blender.
- Ultimo comando verificato: godot --headless --path . --quit-after 80 res://scenes/forest_town/forest_town.tscn -- --empty.
- La scena ha avviato il controller originale e il percorso di base. Prime catture Godot in /tmp/forest-first, ottenute con Xvfb/llvmpipe.
- Revisione visiva: eccesso di luminosità, cartelli sovradimensionati, terreno senza dettaglio. Le due immagini della Libreria non sono sul filesystem di questa sessione.
- Prossimo passo: testare l'anello col controller, applicare le texture, rifinire la luce e collegare navigazione, NPC e ondate.

## Milestone 2 – Circuito completo, IA e ondate

- Baseline della sezione: abda55e. Il secondo passaggio ha aggiunto materiali ImageGen corretti per la ripetizione, luce meno chiara, cartelli ridimensionati e un collegamento pedonale aggirando la cabina.
- Ultimo comando verificato: godot --headless --path . --fixed-fps 60 --script tests/forest_town_test.gd -- --empty.
- Due giri tramite controller: 203,68 m senza NPC e 203,67 m con NPC a profilo ridotto. Navmesh e percorso attorno alla cabina verificati. Il filtro dei tetti iniziale scartava anche il suolo rasterizzato a +0,32 m; ora conserva la fascia corretta.
- Verificati ondate 2→4, rimozione/reset, touch sintetico Joystick+Admin, otto archetipi e cambio mappa verso arena.
- Regressioni eseguite: sandbox, combattimento, soak, IA e 100 sprint+salti. Conservazione orizzontale allo stacco 100%, velocità massima osservata 10,34 m/s. Log in /tmp/forest-reg-*.log e /tmp/forest-tour-pass2.log.
- Prossimo passo: rifinitura finale, misure su GL Compatibility grafico, catture definitive, import da archivio pulito ed export Android.

## Verifiche finali in corso

- Ramo forest-town-beta, milestone confermata 2ca7214.
- Lavoro dopo il commit: appoggio dei piedi sfumato a bassa velocità, posa di ricognizione NPC, collisioni sui rilievi, texture mipmapped, ripresa e benchmark grafico.
- Ultima suite completa confermata: /tmp/forest-tour-pass2.log. La suite va rieseguita dopo gli ultimi ritocchi.
- Prossimo passo esatto: eseguire import, suite, benchmark in Xvfb e registrazioni; correggere eventuali regressioni prima di esportare.

## Passaggio di prestazioni

- Baseline grafica con ondate e 20 NPC, Godot Compatibility su llvmpipe. Il profilo standard ha misurato 602,82 ms mediani a 960×540 e 580 draw call. È un benchmark software, senza GPU mobile.
- Introdotti lotti statici da 18 m per materiale per diminuire le draw call. I collider e i GLB sorgente restano indipendenti.
- Test logico aggiuntivo: entrambi i pesanti ferali colpiscono una volta una zona del bersaglio e producono zero impatti a vuoto. Suite Pine Creek: 19 verifiche passate.
- Prossimo passo esatto: verificare la parità visiva dopo il raggruppamento, misurare di nuovo e rigenerare l’APK sul commit risultante.
- Validazione del lotto: 19 controlli Pine Creek superati. Ricatturati tutti i punti. Differenza RGB media prima/dopo del distributore <0,05/255 per canale, delle cabine <0,24/255, senza variazioni di layout.

## Consegna Pine Creek 0.6.0-beta.1

- Data UTC: 2026-12-02. Ramo locale forest-town-beta. Commit di gioco e build Android: 05f0cea. La documentazione di consegna è nel commit successivo.
- Artefatti in /workspace/shared/Pine-Creek-Beta: ZIP dei sorgenti, APK firmato debug, cinque PNG Godot con indice JPG, video Pine-Creek-in-gioco.mp4 e Verifiche-Pine-Creek.txt.
- Ultime verifiche del gioco: tests/forest_town_test.gd con 19 pass, vecchia arena avviata senza errori, import pulito, APK con firma v2/v3 valida. I log sono riepilogati nel file Verifiche-Pine-Creek.txt.
- Benchmark finale software, 20 NPC a 960×540: standard 627,78 ms mediani e 358 draw call, ridotto 124,45 ms e 296 draw call. Il batching ha ridotto le draw call. Le misure sono troppo lente per validare i target su dispositivo.
- Video: 17,97 s, H.264 720p a 30 FPS, AAC, sette contatti, decodifica integrale completata. Le catture finali sono successive ai lotti.
- Aperti: prestazioni e input su dispositivo mobile fisico, iOS firmato e confronto con le due immagini della Libreria, assenti dall’area di lavoro. Le zone previste dopo Pine Creek restano fuori dalla beta.
- Prossimo passo esatto: in presenza di un dispositivo Android disponibile, installare l’APK di questa consegna, avviare Pine Creek e ripetere il benchmark con profilo ridotto e normale all’ingresso, sulle pompe e nel North Loop. Verificare Admin, dropdown e spawn con un dito sul joystick. Altrimenti ripartire dallo stesso checkout e profilare ombre e rendering Compatibility senza ricreare la mappa.
