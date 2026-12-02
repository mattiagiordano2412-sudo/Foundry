# Alpha 0.3 · Advanced Enemy AI

## Provare la sandbox

1. Apri **Admin → IA e fazioni → Spawn**. Scegli un archetipo e una fazione, poi una quantità. I pulsanti della pagina principale di Admin generano i Training Dummy originali.
2. Usa **Misti** per provare archetipi differenti o **Due fazioni** per uno scontro autonomo. Rosso e Blu cominciano neutrali verso il protagonista e ostili tra loro. Un colpo del protagonista può provocare il personaggio che lo riceve.
3. In **Opzioni** puoi disattivare armi, paura e differenze individuali, passare a sola navigazione o cambiare difficoltà. I preset Training, Easy, Normal e Hard cambiano riconoscimento, frequenza di azione, difesa e tempi di recupero.
4. In **Inspector** seleziona un NPC. Lo stato precedente, la motivazione e i punteggi Utility si aggiornano a frequenza ridotta. Puoi visualizzare NavMesh, campo visivo, percorso, memoria e destinazione.
5. Il **Damage & Reaction Lab** permette di scegliere archetipo, regione, intensità, direzione e tipo di contatto. Supporta rallentamento, fermo immagine, avanzamento di un tick, target IK, hurtbox, caduta, recupero e reset. **F2** continua ad aprire il Combat Animation Lab del giocatore.

Lo sprint a quattro appoggi è opzionale. Premi **C** e usa **Shift** su desktop, oppure tocca due volte **Corsa** sullo schermo. Il salto, gli attacchi e le transizioni degli artigli rientrano nella postura bipede per eseguire le clip originarie.

## Archetipi

| Archetipo | Comportamento |
| --- | --- |
| Training Dummy | Bersaglio passivo con danno localizzato, equilibrio e ragdoll. |
| Brawler | Diretto, gancio, combo, recupero e provocazione quando ha spazio. |
| Gunner | Tiene distanza, estrae il blaster, mira, usa impulsi arcade e ricarica. |
| Brute | Velocità, inerzia e masse proprie, passo pesante e colpi con preparazione lunga. |
| Runner | Accelerazione più alta, schivata rapida, attacco in avanzamento e riposizionamento. |
| Coward | Può esitare, fuggire e arrendersi in base a morale, vicinanza e spazio. |
| Guard | Pattuglia, indaga e richiama alleati. Variante armata con caricatore e cadenza propri. |

## Dati e integrazione

- [Profili condivisi](../assets/ai/profiles.json) definiscono dieci tratti per archetipo, visione, movimento, massa, salute e arma. I parametri individuali derivano dall'identificativo stabile dell'NPC. Le relazioni configurabili sono in [EnemyWorld](../scripts/ai/enemy_world.gd).
- [EnemyBrain](../scripts/ai/enemy_brain.gd) esegue un selettore Utility e valida la scelta con percezione, memoria e disponibilità. [SandboxDummy](../scripts/enemies/dummy.gd) controlla gli stati fisici con precedenza su combattimento e percezione. Un NPC che cade interrompe l'azione prima del prossimo contatto.
- La percezione usa cono, distanza, riconoscimento progressivo e un massimo di due controlli di visibilità per campionamento, più un controllo opzionale per i suoni. Prima di un impulso a distanza viene verificata nuovamente la linea dal blaster. Il percorso usa una NavMesh ricavata dai box di collisione e separazione locale tra NPC.
- [BodyRegions](../scripts/damage/body_regions.gd) collega 17 hurtbox a undici regioni. Il contatto registra zona, punto, direzione, fonte, tipo virtuale, intensità, posa e stato. La stabilità, il passo, il disorientamento e la capacità di combattimento si recuperano nel tempo. La mano libera usa un IK limitato alla lunghezza reale del braccio. Le azioni complete attraversano animazioni, molle locali, passo involontario, ragdoll articolato e rialzata.
- I ragdoll hanno un tetto di dodici personaggi contemporanei. Oltre il tetto è disponibile una caduta animata. Il sistema conserva cinque blaster caduti al massimo. Percezione e decisioni sono sfalsate. Gli NPC lontani rallentano gli aggiornamenti di animazione quando non sono impegnati.
- Sorgenti Blender [protagonista](../tools/blender/sources/player.blend), [nemici](../tools/blender/sources/enemy.blend) e [blaster](../tools/blender/sources/arcade_blaster.blend). Il protagonista ha 89 azioni incluse quelle della 0.2.1. I bersagli ne hanno 88, di cui 70 nuove. Gli asset sono originali.

[Indice dei 14 filmati di gioco e di studio](previews/alpha03/README.md)

## Riproduzione delle verifiche

```sh
godot --headless --editor --path . --import
godot --headless --path . --fixed-fps 60 --script tests/enemy_ai_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/combat_soak_test.gd -- --empty --rivals --soak-frames=12000
godot --headless --path . --fixed-fps 60 --script tests/sandbox_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/combat_overhaul_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tools/validation/check_contact_grid.gd -- --empty
python3 tools/validation/validate_assets.py
blender -b --python-exit-code 1 --python tools/blender/check_profile_weights.py -- --source tools/blender/sources/enemy.blend
```

La cattura in Godot richiede una finestra attiva.

```sh
godot --path . --resolution 800x450 --fixed-fps 60 --script tools/validation/capture_enemy_ai.gd -- --empty --capture --take=reactions --capture=/tmp/alpha-enemy-review
ffmpeg -framerate 30 -i /tmp/alpha-enemy-review/shoulder/frame-%05d.jpg -c:v libx264 -pix_fmt yuv420p shoulder.mp4
```

Le riprese dei colpi localizzati usano impulsi di prova ripetibili. La cattura **Due fazioni** usa i normali processi di percezione, coordinamento, attacco e reazione. La verifica visiva copre i casi mostrati nei filmati. Il confronto dei canali GLB con l'archivio 0.2.1 conferma che le 88 clip precedenti del protagonista e le 18 dei nemici conservano i campioni originali.

## Risultati

Le suite Godot hanno superato 43 verifiche Alpha 0.3 e 93 verifiche di regressione. Tutti i 24 attacchi del protagonista hanno registrato un contatto valido sulla griglia da 15 posizioni. Il test prolungato ha eseguito 12.000 tick alternando 10 e 20 NPC, con 26 cambi di pausa e un picco di cinque ragdoll simultanei nella prova riportata. Il test separato della sandbox conserva la verifica originale con 36 bersagli passivi.

Il benchmark usa Godot 4.7.2, renderer Compatibility, Mesa llvmpipe e una finestra di 640 × 360 su Linux Cloud. Campiona 260 tick dopo 120 tick di riscaldamento e misura l'intervallo tra i frame presentati al ciclo di elaborazione.

| NPC attivi | FPS medi nel cloud | Tempo frame mediano |
| ---: | ---: | ---: |
| 1 | 11,12 | 84,23 ms |
| 5 | 10,57 | 92,52 ms |
| 10 | 9,60 | 93,13 ms |
| 20 | 10,86 | 87,45 ms |

La misura riguarda il renderer software del cloud. La modalità a consumo ridotto imposta il limite a 30 FPS, una scala di rendering 3D del 76% e una distanza delle ombre più breve. Fluidità e consumi su dispositivi Android reali restano da misurare. L'APK è esportato e la firma è verificata. La compilazione iOS richiede macOS, Xcode e firma Apple.

## Riferimenti tecnici consultati

- Valutazione delle azioni mediante curve di utilità e preferenza lieve per lo stato corrente. [GDC, Dill e Mark](https://gdcvault.com/play/1012841/Improving-AI-Decision-Modeling-Through)
- Animazione procedurale sovrapposta alle clip e continuità con la fisica. [GDC, David Rosen](https://www.gdcvault.com/play/1020583/Animation-Bootcamp-An-Indie-Approachthese) · [Wolfire, Overgrowth](https://www.wolfire.com/blog/2008/11/procedural-animation-redux/)
- Produzione di animazioni e tooling per pose e transizioni coerenti. [Insomniac Games, GDC](https://media.gdcvault.com/gdc2024/Slides/GDC%2Bslide%2Bpresentations/Santiago_David_ProceduralToolDev_with_notes.pdf)
- Stile fisico cartoon e attenzione alla fase di equilibrio. [Boneloaf, Gang Beasts](https://gangbeasts.game/posts/) · [Rocksteady, Arkham Knight](https://rocksteadyltd.com/our-games/)
- NavMesh, blending, ragdoll articolato e controllo IK. [Godot Navigation Meshes](https://docs.godotengine.org/en/stable/tutorials/navigation/navigation_using_navigationmeshes.html) · [AnimationTree](https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html) · [Godot Ragdoll](https://docs.godotengine.org/en/stable/tutorials/physics/ragdoll_system.html) · [Blender IK](https://docs.blender.org/manual/en/4.2/animation/constraints/tracking/ik_solver.html)

Le fonti accessibili qui erano documentazione, pagine ufficiali e materiali scritti. Le registrazioni dimostrative appartengono al progetto.
