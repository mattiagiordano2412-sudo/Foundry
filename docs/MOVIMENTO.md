# Revisione del movimento

Il primo filmato mostrava una regressione d’importazione. Godot abbreviava i nomi delle clip `walk_cycle` e `run_cycle` durante l’importazione dei GLB. L’AnimationTree continuava a usare i nomi completi e il corpo scorreva nella posa di riposo mentre si muoveva il controller. L’importer ora conserva i nomi, e il test verifica che le due clip esistano e che muovano effettivamente i piedi.

## Pose nuove

- Camminata e corsa hanno curve diverse per compressione, trasferimento del peso, passaggio del piede e spinta sulle punte. Bacino e torace contro-ruotano. Collo e mani completano il gesto con un leggero ritardo.
- Il salto separa preparazione, distensione, volo e assorbimento. Le fasi in aria mantengono la posa terminale finché serve. Un atterraggio produce compressione e ritorno smorzato anche a livello di scheletro.
- Il pugno trasferisce il peso fra gli appoggi. Anca e spalla anticipano l’estensione della mano e la testa accompagna il recupero. I fendenti e le reazioni dei bersagli usano fasi sfalsate fra busto, braccia e mani. Il bersaglio si riappoggia con una gamba durante gli urti moderati.
- La telecamera anticipa leggermente la direzione di marcia. Passi e atterraggi hanno cue sintetici originali agganciati agli eventi di appoggio. La luce di riempimento rende più leggibile il profilo del busto durante la torsione.

## Contatto e transizioni

L’IK usa la fase campionata dall’AnimationTree per acquisire e rilasciare gli appoggi sul terreno. La posa finale viene applicata nel tick fisico prima che il combattimento legga le mani, aggiorni le lame e calcoli il contatto. Anche i bersagli aggiornano le hurtbox dopo l’applicazione delle correzioni. Su salto, atterraggio, interruzione e reazione si miscela dalla posa che era effettivamente visibile.

Su piano, nelle porzioni stabilizzate dei test, la velocità orizzontale media del piede durante la metà centrale dell’appoggio è **0,023 m/s** in camminata e **0,043 m/s** in corsa. Il test esclude i fotogrammi di avvio, inversione e stacco. Le transizioni rapide su ostacoli irregolari e la risposta acustica su telefoni restano da valutare. La cattura di confronto usa gli stessi input e viste ravvicinate, a 30 FPS.

- [Confronto prima e dopo](previews/motion-before-after.mp4)
- [Ripresa della revisione](previews/motion-after.mp4)
- [Filmato originale](previews/gameplay.mp4)

## Ripetere la cattura

```sh
godot --path . --resolution 640x360 --fixed-fps 60 --script tools/validation/review_motion.gd -- --empty --capture --capture=/tmp/alpha-motion
ffmpeg -framerate 30 -i /tmp/alpha-motion/frame-%05d.jpg -c:v libx264 -pix_fmt yuv420p motion.mp4
```

Con `godot --headless` il medesimo script esporta le posizioni di bacino e piedi in `motion.csv`. La verifica automatica dell’appoggio è inclusa in `tests/sandbox_test.gd`.

## Revisione beta 7

La versione precedente riproduceva lo stesso ciclo da 0,72 s con un aumento pronunciato della cadenza al crescere della velocità. Il controller riusciva a tenere i piedi appoggiati, ma il corpo avanzava con passi corti e frequenti. A questo si sommavano ampie oscillazioni di spalle, bacino e mani. Gli attacchi a terra usavano quasi tutti una posa a corpo intero e limitavano lo spostamento a un breve avvicinamento. Un pugno poteva oltrepassare un muro durante la preparazione e iniziare il controllo di contatto già sull’altro lato.

| Riferimento | Applicazione in Foundry |
| --- | --- |
| [Walk Cycle](https://www.youtube.com/watch?v=mCe1xtx-nK4) e [Run Cycle](https://www.youtube.com/watch?v=dqrq-TT-iFU), TipTut | Separare contatto, compressione, passaggio e spinta. Il ciclo di corsa conserva il rimbalzo verticale, con oscillazioni laterali ridotte e flessione del gomito ritardata rispetto alla spalla. |
| [Lyra Animation](https://dev.epicgames.com/documentation/unreal-engine/animation-in-lyra-sample-game-in-unreal-engine) e [Pose Warping](https://dev.epicgames.com/documentation/unreal-engine/pose-warping-in-unreal-engine), Epic | La velocità effettiva del corpo regola la cadenza, con una lunghezza di falcata propria per camminata, corsa e sprint. Il mix direzionale delle gambe usa l'andatura in avanti, all'indietro o laterale mentre la parte superiore segue il colpo. |
| [Footskate Cleanup](https://research.cs.wisc.edu/graphics/Gallery/kovar.vol/Cleanup/), Kovar, Schreiner e Gleicher, e [Procedural Animation Bootcamp](https://www.youtube.com/watch?v=LNidsMesxSE), David Rosen | L'IK usa un riferimento a terra in coordinate mondo. Il peso del vincolo cresce alla presa, resta alto a metà appoggio e scende al rilascio. La correzione ha un massimo e si riduce durante le svolte strette. |
| [Fundamental mechanics of the transverse and rotary gallop](https://pmc.ncbi.nlm.nih.gov/articles/PMC2696142/), Bertram e Gutmann | Il balzo ferale usa una presa breve delle mani, raccolta delle gambe e una fase più estesa dopo la spinta. L'altezza del corpo è animata, mentre il salto comandato usa ancora il controller fisico. |
| [High-Performance Animation Transitions](https://www.gdcvault.com/play/1025331/Inertialization), David Bollo, e [Using AnimationTree](https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html), Godot | La transizione usa la posa effettivamente visibile. Quando un attacco si concatena mentre il giocatore cammina, la continuità del busto non blocca le gambe. Il blend attuale usa pose campionate con rilascio smussato. |
| [F-Curves](https://docs.blender.org/manual/en/4.0/editors/graph_editor/fcurves/properties.html), Blender, e [Eight Hit Stop Techniques](https://www.youtube.com/watch?v=tycbMSjDDLg), Sakurai | Il bacino parte prima del braccio. Il pugno accelera nella finestra utile, poi ritrae la mano con un arco distinto. Il bersaglio assume la posa di reazione nel tick che precede il fermo d'impatto. |
| [PhysicsDirectSpaceState3D](https://docs.godotengine.org/en/stable/classes/class_physicsdirectspacestate3d.html), Godot | Il test parte da palmo e nocche e combina sweep con verifica di occlusione. Il cast da solo non rileva tutti i casi in cui il volume è sulla faccia sbagliata del muro quando si apre la finestra attiva. |

La revisione rielabora a partire dai sorgenti Blender le famiglie principali del protagonista. I 36 attacchi mantengono le finestre e i danni del catalogo. Il movimento durante i colpi a terra ha velocità configurabili per attacchi leggeri e pesanti. Calci e rotazioni complete tengono la posa a corpo intero. I fermi di impatto sono locali al colpo confermato.

### Misurazione ripetibile

`tools/validation/measure_character_motion.gd` invia gli stessi comandi alla sandbox e campiona due secondi a velocità stabilizzata. Un ciclo bipede contiene due passi. L'escursione laterale misura la differenza tra massimo e minimo della coordinata X della mano destra rispetto al rig. Il contatore ferale conta i tick in cui almeno una mano risulta piantata. Misura Linux a 60 Hz.

| Metrica | Beta 6 | Revisione |
| --- | ---: | ---: |
| Camminata a 2,25 m/s, passi/s | 4,18 | 3,08 |
| Corsa bipede a 6,10 m/s, passi/s | 6,58 | 5,16 |
| Escursione laterale mano destra in corsa | 10,7 cm | 4,5 cm |
| Sprint ferale a 10,60 m/s, cicli/s | 4,59 | 2,07 |
| Tick ferali con almeno una mano a terra | 56/120 | 39/120 |

```sh
godot --headless --path . --fixed-fps 60 --script tools/validation/measure_character_motion.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/locomotion_target_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tools/validation/check_contact_grid.gd -- --empty
blender -b --python-exit-code 1 --python tools/blender/build_action_library.py -- --player
```

La griglia frontale a 15 posizioni per mossa ha rilevato 403 contatti su 540, rispetto a 393 nella beta 6. Per pugni e calci i contatti passano da 160 a 171. Tutte le 36 mosse raggiungono almeno una delle posizioni. Il fendente inverso, la terza pesante con artigli e un attacco da sprint raggiungono meno posizioni nella griglia. La suite della città verifica anche i due pesanti ferali dopo uno sprint reale, insieme ai colpi a vuoto. Le verifiche della beta sono su Linux e in compilazione iOS. La sensazione dei controlli, il rendering e l'audio sul telefono richiedono un playtest sul dispositivo.
