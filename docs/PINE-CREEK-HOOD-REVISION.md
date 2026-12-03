# Pine Creek e Hood · Beta 0.6.0-beta.3

Apri `project.godot` in Godot 4.7.2 e premi **F5**. Parti da Pine Creek, accanto alla strada delle cabine. Il distributore e l’uscita per la hood si trovano a sud. Il sentiero del lago parte dal lato est della strada e torna al paese dopo il belvedere e l’area picnic. Seguendo la strada di contea verso sud-ovest si passa il ponte del Pino e si arriva alla via dei negozi.

Entra nel campetto dal varco su strada. Il varco **Giardino**, sul lato opposto, porta alla passeggiata dietro gli isolati. Prosegui tra pergolato, officina e cortile del murale, poi rientra dal vicolo dietro i negozi. Le uscite per il porto e le altre zone dell’isola restano chiuse.

[Checkpoint prima dei lavori](https://github.com/mattiagiordano2412-sudo/Foundry/tree/codex/hood-before-map-revision)

## Scala e percorrenza

Il test ha usato il controller del gioco in modalità camminata, con velocità nominale di 2,25 m/s e lo stesso punto di partenza e arrivo nelle due versioni. Il giro di confronto passa da distributore, cabine, anello del bosco, strada e campetto. Il nuovo giro aggiunge il sentiero orientale e torna dal secondo varco del campo, attraverso il giardino e il vicolo.

| Percorso | Distanza | Tempo di movimento |
| --- | ---: | ---: |
| Beta salvata, giro breve precedente | 286,60 m | 2:08 |
| Beta salvata, con gli stessi punti di Pine Creek | 490,66 m | 3:40 |
| Revisione, con laghetto e ritorno dagli isolati nuovi | 780,93 m | 5:49 |

Il progetto usa metri. La capsula del personaggio misura 1,69 m, le porte circa 2,10 m e le auto 3,91–4,04 m. La carreggiata di contea misura 7,28 m. La via commerciale raggiunge 9,56 m, con marciapiedi larghi circa 2,3 m e cordoli raccordati di 12 cm. La strada urbana si estende oltre la chiusura precedente fino al giardino e al cortile dell’officina. I volumi degli edifici si mantengono fra due e tre piani.

## Materiali e mappa

- La hood usa tre mattoni, intonaco, cemento, asfalto e rappezzi, finitura del campo e metallo verniciato. A Pine Creek si aggiungono cedro, tegole, terreno del bosco e ghiaia. I due nuovi murales e le insegne **Mercato** e **Forno 24** provengono da una generazione separata. Gli atlanti originali sono in `tools/blender/sources`.
- `prepare_map_materials.py` ritaglia le immagini, raccorda i bordi ripetibili e regola i colori. Le superfici principali usano UV in metri e mipmap. Le ombre sono calcolate dalla scena Godot.
- `hood.blend` raccoglie sette gruppi di asset. `forest_town.blend` contiene il catalogo con cabine, pergola picnic, tavolo e belvedere. I GLB sono in `assets/environment/hood` e `assets/environment/forest_town`.
- La minimappa riprende fondo scuro, strade chiare, bosco verde e ingombri grigi della reference. Pine Creek passa alla mappa le stesse coordinate che usa per posare strade, viottoli e cabine. Il quartiere esporta i tracciati da Blender e li converte con la trasformazione della scena istanziata. Il nord corrisponde a `+Z`. La freccia bianca resta al centro e segue l’orientamento del personaggio. Le forme statiche vengono renderizzate una sola volta in una texture che scorre sotto la freccia.

## Catture in Godot

| Vista | Prima | Dopo |
| --- | --- | --- |
| Distributore | [Prima](previews/hood-beta3/prima/01-distributore.png) | [Dopo](previews/hood-beta3/dopo/01-distributore.png) |
| Cabine | [Prima](previews/hood-beta3/prima/02-cabine.png) | [Dopo](previews/hood-beta3/dopo/02-cabine.png) |
| Raccordo | [Prima](previews/hood-beta3/prima/03-raccordo.png) | [Dopo](previews/hood-beta3/dopo/03-raccordo.png) |
| Via commerciale | [Prima](previews/hood-beta3/prima/04-via-commerciale.png) | [Dopo](previews/hood-beta3/dopo/04-via-commerciale.png) |
| Campetto | [Prima](previews/hood-beta3/prima/05-campetto.png) | [Dopo](previews/hood-beta3/dopo/05-campetto.png) |

[Laghetto](previews/hood-beta3/dopo/06-laghetto.png) · [Giardino](previews/hood-beta3/dopo/07-giardino.png) · [Cortile](previews/hood-beta3/dopo/08-cortile.png) · [Layout iPhone simulato](previews/hood-beta3/dopo/09-iphone-layout.png) · [Video integrale del giro a 6×](previews/hood-beta3/giro.mp4)

Le coppie usano le stesse coordinate, altezza della camera di 1,58 m, direzione e campo visivo. Il video percorre il tragitto completo con la fisica del gioco. La registrazione è accelerata a 6×.

## Verifica riproducibile

```sh
godot --headless --editor --path . --import
godot --headless --path . --fixed-fps 60 --script tools/validation/review_hood_revision.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/hood_route_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/forest_town_test.gd -- --empty
godot --path . --disable-render-loop --fixed-fps 60 --resolution 896x414 --script tools/validation/review_hood_revision.gd -- --capture --phone --reduced
godot --path . --disable-render-loop --fixed-fps 60 --resolution 896x414 --script tools/validation/review_hood_revision.gd -- --capture --benchmark --reduced
```

Il test touch usa una finestra orizzontale 896×414 con rientri simulati per la zona sicura. Controlla la separazione da pulsanti e joystick, inietta tocco e trascinamento nel joystick e verifica orientamento, scorrimento e corrispondenza fra ingresso della hood e campetto. Il benchmark confronta quattro inquadrature fisse con OpenGL Compatibility e Mesa llvmpipe, in profilo ridotto a 896×414. Misura il rendering con lettura della viewport. Sono stati raccolti 28 campioni per versione.

| Versione | Mediana | P95 | Draw call mediane |
| --- | ---: | ---: | ---: |
| Beta salvata | 130,61 ms | 197,46 ms | 294 |
| Revisione con minimappa precalcolata | 152,46 ms | 255,36 ms | 356 |

La mappa estesa costa più della beta precedente nel renderer software. Il pacchetto di risorse del preset iOS è stato esportato e avviato in Godot da riga di comando. La verifica su iPhone fisico resta da fare.

Per rigenerare la libreria servono Pillow e NumPy. Per esportare gli asset servono Blender 4.3 e il progetto completo.

```sh
python3 tools/blender/prepare_map_materials.py
blender -b --python tools/blender/build_hood.py
blender -b --python tools/blender/build_forest_town.py -- --extension
```
