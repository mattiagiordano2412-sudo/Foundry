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
