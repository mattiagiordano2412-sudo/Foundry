# Pine Creek · Beta 0.6.0-beta.1

## Entrare e giocare

Apri il progetto in Godot 4.7.2 e avvia con **F5**. Sei all’ingresso della strada di contea. I due accessi al piazzale portano alle pompe, al parcheggio e al retro del minimarket. L’accesso agli edifici si ferma all’esterno. Le cabine sono collegate al North Loop da vialetti. Percorri il sentiero oltre le cabine e torna sulla strada dal raccordo a nord. **Pausa → Vai all’arena di prova** apre l’arena originale. Per avviarla direttamente usa `godot --path . res://scenes/sandbox/sandbox.tscn`.

Sulla build di debug, apri **Admin → Avvia / ferma ondate** per una prova di combattimento. La prima ondata contiene due avversari. La successiva parte dopo l’ultima sconfitta e una breve pausa. Il numero sale fino a otto. **Rimuovi tutti** e **Reset sandbox** interrompono le ondate. **IA e fazioni → Spawn All Types** riserva posizioni distinte per gli otto archetipi. I bersagli di allenamento e i due laboratori restano disponibili.

## Produzione

- Cittadina di circa 80 × 94 m con volume scenico oltre il bordo. Il percorso umano prova i lotti lungo strada senza cambiare telecamera o controller. Il tracciato di test comprende 203,7 m contando ingresso, piazzale, cabine e ritorno.
- Blender 4.3.2 → 21 GLB con unità in metri. Il catalogo in [forest_town.blend](../tools/blender/sources/forest_town.blend) conserva pezzi, bevel, materiali e origine di ogni oggetto.
- Quattro tile ImageGen. [Atlante diffuse](../tools/blender/sources/forest_material_atlas.jpg). Le correzioni dei bordi, la palette e il mipmapping sono riproducibili. I materiali di tetti, pietra e accessori usano colori satinati. Strada e sentiero seguono la scala del mondo.
- Per riprodurre il kit esegui `blender -b --python tools/blender/build_forest_town.py`. Per rielaborare le texture installa NumPy e Pillow nel Python di lavoro ed esegui `python3 tools/blender/prepare_forest_materials.py`. Il gioco importa i GLB, le texture e le scene senza richiedere Blender.
- Navmesh dal volume dei collider del suolo e degli ingombri. Il filtro dei poligoni mantiene il livello del terreno. Gli NPC in inseguimento cambiano percorso a intervalli sfalsati e usano una ricerca breve a partire dall’ultima posizione osservata. Durante la ricognizione leggono gli stimoli della percezione esistente.
- Profilo Compatibility invariato. Vegetazione in MultiMesh, cascate e atlas delle ombre ridotti nel profilo a 30 FPS, texture compresse per desktop e Android.

[Formati di importazione Godot](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html) · [Ottimizzazione 3D Godot](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html)

## Verifica riproducibile

```sh
godot --headless --editor --path . --import
godot --headless --path . --fixed-fps 60 --script tests/forest_town_test.gd -- --empty
godot --path . --script tests/admin_input_test.gd -- --capture --empty
godot --path . --script tools/validation/capture_forest_town.gd -- --capture --empty --output=/tmp/pine-creek
godot --path . --script tools/validation/benchmark_forest_town.gd -- --capture --empty --low-power
```

- Due giri completati con il controller, per 407,58 m totali. Nel secondo giro il joystick riceve drag touch sintetici con NPC e profilo ridotto.
- Navmesh con detour attorno alla cabina. NPC testato sul tragitto in movimento. Il test di ricerca fissa una memoria nota per isolare lo spostamento in occlusione. La sight query separata verifica l’occlusione fisica.
- Chiusura nord colpita a 10,60 m/s di picco. Il controller si è fermato a z = 43,93 m. Un rialzo che inizialmente permetteva di salire sulla recinzione è stato spostato dietro la chiusura. Verificata anche la compressione della camera vicino alla facciata.
- Verificati otto spawn distinti, transizione dalla prima alla seconda ondata, reset e apertura dell’arena.
- Suite storiche per sandbox, combattimento, soak, IA e salto superate. I 100 sprint con salto hanno misurato carica sostenuta di 1,30 s, 100% di velocità orizzontale conservata allo stacco e almeno 10,60 m/s alla ripresa dello sprint con comando mantenuto.
- Le prime schermate hanno evidenziato luce troppo chiara, cartelli sproporzionati e superfici piatte. Le revisioni hanno ridotto esposizione e scala dei testi, aggiunto le texture e liberato la vista sul distributore. Le due immagini della Libreria della richiesta precedente non erano disponibili nel checkout cloud. La valutazione ha seguito la descrizione dell’utente.
- APK debug arm64 e x86_64 firmato e verificato con Android Build Tools 35.0.1. Nessuna prova d’installazione su telefono fisico, misura GPU mobile o esportazione IPA firmata in questa sessione.

## Rendering Cloud

Campionamento grafico a 960 × 540 con 20 NPC, inclusa un’ondata, su OpenGL Compatibility e llvmpipe. Il benchmark registra tempi di fotogramma e draw call dell’intera scena. I cap sono impostazioni, mentre i tempi sono misure.

| Configurazione | Mediana | P95 | Draw call mediane |
| --- | ---: | ---: | ---: |
| Standard, prima dei lotti | 602,82 ms | 679,52 ms | 580 |
| Standard, beta | 627,78 ms | 1014,18 ms | 358 |
| Ridotta, prima dei lotti | 116,07 ms | 164,48 ms | 343 |
| Ridotta, beta | 124,45 ms | 185,60 ms | 296 |

I lotti riducono le draw call. Il renderer software resta lento e il campione non dimostra un guadagno di tempo per frame. Il profilo ridotto usa scala 0,76, ombre più corte e un cap di 30 FPS. Le prestazioni su GPU mobile vanno misurate separatamente.

## Riscontri finali

- Il test nativo dei controlli gira su Xvfb. Ha superato 13 controlli inclusi joystick tenuto durante Admin, dropdown, spawn atomico e pausa. Su Pine Creek sono stati eseguiti i drag touch sintetici dell’intero secondo giro.
- I pesanti ferali con e senza artigli registrano un solo contatto localizzato alla distanza di prova e zero colpi quando il bersaglio è assente.
- Il video di gioco dura 17,97 s ed è stato decodificato per intero. Mostra navigazione nei lotti, due combo con sette contatti complessivi e sprint con salto. È stato ripreso prima del raggruppamento finale dei modelli, con medesime scene, asset e collisioni. Il Movie Maker ha segnalato risorse audio ancora attive in chiusura. Il file MP4 ha audio AAC e video H.264 validi.
