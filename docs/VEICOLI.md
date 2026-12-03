# Veicoli di Alpha Sandbox

Apri il progetto in Godot 4.7.2 e premi **F5**. Dallo spawn di Pine Creek, la County Road costeggia le cabine e il distributore e passa per il Ponte del Pino prima di arrivare alla Hood. Avvicinati a un fianco del veicolo per vedere il comando di salita. Puoi scendere a velocità di passo quando c’è spazio libero accanto al veicolo.

[Design delle 14 auto](previews/vehicles/reference-auto.png) · [Design della scrambler](previews/vehicles/reference-scrambler.png) · [Confronto di guida in Godot](previews/vehicles/confronto.mp4)

| Comando | Desktop | Touch |
| --- | --- | --- |
| Sali o scendi | **E** | **Sali** o **Scendi** |
| Accelera | **W** | Joystick in alto |
| Rallenta e poi innesta la retromarcia | **S** | Joystick in basso |
| Sterza | **A/D** | Joystick a sinistra o a destra |
| Frena | **Spazio** | **Freno** |

## Dove trovarli

| # | Veicolo | Posizione | Risposta |
| --- | --- | --- | --- |
| 1 | Pickup da lavoro arancione | Pine Creek, piazzola segnata di Pine Fuel accanto al Mart | Spinge alla partenza, il retrotreno si allarga sotto gas. |
| 2 | Fuoristrada corto verde oliva | Pine Creek, spiazzo a nord del sentiero del lago, sul ramo a est della County Road | Sospensioni lunghe e molta presa sullo sterrato. |
| 3 | Station wagon petrolio | Pine Creek, a lato del vialetto basso verso la cabina 01 | Ripresa tranquilla e sterzo progressivo. |
| 4 | SUV familiare sabbia | Pine Creek, lato sud del vialetto delle cabine vicino alla County Road | Sospensioni morbide e rollio in curva. |
| 5 | Furgone da lavoro avorio | Pine Creek, accesso di servizio sul retro del Mart | Raggio di sterzata ampio e frenata lunga. |
| 6 | Utilitaria anni ’90 lilla | Pine Creek, piazzola vicino alla panchina fra il vialetto basso e la cabina 02 | Motore tranquillo, sterza stretto. |
| 7 | Compatta cittadina azzurra | Hood, lungo il minimarket all’ingresso della via commerciale | Sterzo rapido e frenata secca. |
| 8 | Berlina usata bordeaux | Hood, lato residenziale della strada commerciale oltre il campetto | Equilibrata, più progressiva della compatta. |
| 9 | Lowrider viola | Hood, sul lato della strada davanti al campetto | Corpo basso e risposta morbida, perde slancio sullo sconnesso. |
| 10 | Muscle car rossa | Hood, nel vicolo sul retro dell’officina | Forte in accelerazione, la coda si apre se dai gas in curva. |
| 11 | Coupé sportiva verde | Hood, lungo il tratto centrale della via principale, di fronte al lato residenziale | Grande presa su asfalto e risposta precisa. |
| 12 | Taxi giallo | Hood, sul lato dei negozi all’altezza del campetto | Sterzo progressivo e transizioni più lente. |
| 13 | Furgoncino delle consegne menta | Hood, sul retro del minimarket lungo la via di servizio | Spunto pronto, risposta meno precisa nelle svolte ravvicinate. |
| 14 | Monovolume lampone | Hood, piazzola residenziale in fondo alla via principale | Partenza dolce, sterzo leggero e sospensioni comode. |
| 15 | Scrambler oliva con sella marrone | Raccordo, sulla banchina dopo il cartello del Ponte del Pino andando verso la Hood | Inclinazione progressiva in curva e bilanciamento automatico a bassa velocità. |

## Blender, ImageGen e GLB

Il [sorgente Blender](../tools/blender/sources/vehicles/fleet.blend) contiene le 15 collezioni editabili, con materiali impacchettati, parti separate e pivot delle ruote. I [GLB di gioco](../assets/vehicles) accorpano le parti statiche per ridurre il costo di rendering e mantengono separati i pivot sterzanti e quelli di rotazione. Sulla moto anche il pilota resta separato, così appare solo dopo la salita.

Le due tavole ImageGen guidano forma e palette. Gli inserti smaltati usano isole UV senza sovrapposizioni e due PNG allineati da 1024 × 1024, il [layout UV](../tools/blender/sources/vehicles/fleet-uv.png) e la [guida degli spigoli](../tools/blender/sources/vehicles/fleet-edges.png). Per rigenerare il colore inviali a ImageGen in quest’ordine e aggiungi come ultimo input la tavola di stile. Chiedi al modello di mantenere posizione e allineamento delle isole, dipingere solo colore piatto, continuare tinta e usura sulle smussature ed escludere avorio e rosso diagnostici dal risultato. Salva il risultato come `fleet-enamel-imagegen.png`. L’allineamento e la sfumatura dei margini si applicano in `prepare_paint.py`. Le carrozzerie ripetono un campione di pigmento con bordi continui ricavato dallo stesso risultato. Vetro, metallo, gomma e fanali usano materiali condivisi.

```sh
blender -b --python-exit-code 1 --python tools/blender/vehicle_pipeline/export_guides.py -- /tmp/alpha-fleet-uv.json
python3 tools/blender/vehicle_pipeline/prepare_paint.py /tmp/alpha-fleet-uv.json --guides
python3 tools/blender/vehicle_pipeline/prepare_paint.py /tmp/alpha-fleet-uv.json
blender -b --python-exit-code 1 --python tools/blender/build_vehicles.py
godot --headless --path . --editor --import
```

## Verifica in gioco

Il filmato registra le quattro corse nella stessa scena, con lo stesso punto di partenza e la stessa traiettoria di riferimento. La frenata misurata parte sulla County Road e termina scendendo sotto 5,7 m/s, prima della svolta verso il sentiero del lago. Ogni mezzo prosegue sullo sterrato e si ferma.

| Veicolo | Velocità dopo 2 s | Spazio di frenata | Deriva laterale massima | Inclinazione massima |
| --- | --- | --- | --- | --- |
| Compatta cittadina | 32,6 km/h | 5,75 m | 0,38 m/s | 1,0° |
| Pickup da lavoro | 35,8 km/h | 10,48 m | 1,92 m/s | 4,8° |
| Muscle car | 47,5 km/h | 13,39 m | 2,27 m/s | 5,0° |
| Scrambler | 41,5 km/h | 8,48 m | 0,92 m/s | 30,5° |

Il test verifica per tutti e 15 un percorso pedonale dallo spawn e percorre gli ultimi metri fino alla portiera con il personaggio. Inietta poi eventi touch per salire, sterzare, accelerare, frenare e scendere in uno spazio libero. La validazione touch è simulata, senza dispositivo fisico.

```sh
godot --headless --path . --fixed-fps 60 --script tests/drivable_fleet_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tools/validation/compare_vehicles.gd -- --empty
godot --path . --disable-render-loop --fixed-fps 60 --resolution 896x504 --script tools/validation/compare_vehicles.gd -- --capture --empty --record --output=/tmp/vehicle-comparison
```

## Revisione dei modelli e animazioni

Le tavole mostrano ogni reference accanto al modello precedente e a quello aggiornato. I render di Godot usano lo stesso angolo e la stessa luce tra prima e dopo. La scala nell’immagine cambia per mantenere tutto il veicolo nell’inquadratura.

- [Confronto delle 14 auto](previews/vehicles/confronto-14-auto.jpg)
- [Confronto della scrambler di lato e a tre quarti](previews/vehicles/confronto-scrambler.jpg)
- [Animazioni, fumi e frenate in Godot](previews/vehicles/animazioni.mp4)

| Veicolo | Elementi rivisti rispetto alla reference |
| --- | --- |
| Pickup | Cabina rialzata, cassone aperto, griglia e fanali separati, cerchi in acciaio. |
| Fuoristrada | Muso a sette fessure, fari tondi, profilo alto, battistrada a tasselli. |
| Station wagon | Profili cromati, fanali a doppio riflettore e tetto lungo con barre. |
| SUV | Cabina più alta, calandra argento, fari sdoppiati e fendinebbia. |
| Furgone da lavoro | Tetto alto addolcito, parabrezza più verticale e pannelli ciechi con nervature. |
| Utilitaria anni ’90 | Cornici scure, gruppi ottici rettangolari e fasce sui fianchi. |
| Compatta | Frontale ovale, fanali sporgenti e tondi, presa d’aria bassa separata dal paraurti. |
| Berlina usata | Sottoporta e labbri con patina ImageGen ispirata alla foto, modanatura e indicatori color ambra. |
| Lowrider | Quattro fari, coda con pinne, profili cromati e gomme a fascia bianca. |
| Muscle car | Presa sul cofano, fascia nera con quattro fari, scarichi doppi. |
| Coupé sportiva | Fari affilati, bocche laterali e alettone ribassato. |
| Taxi | Fascia a scacchi su due file, luce sul tetto e cerchi stampati. |
| Furgoncino | Parabrezza più verticale, pannello cargo stampato e paraurti scuri. |
| Monovolume | Fascia avorio continua, tetto curvo, barre e gruppi ottici verticali posteriori. |
| Scrambler | Serbatoio oliva con inserto ocra, sella cucita, faro protetto, molle visibili e silenziatore rialzato. |

### Controllo delle proporzioni

La misura confronta altezza e larghezza del contorno proiettato. Per le auto si usa la vista anteriore a tre quarti. Per la scrambler si misura anche il profilo. Le catture di Godot escludono ombra e pavimento. Le reference hanno una prospettiva propria e i valori descrivono le immagini, quindi vanno letti insieme alle tavole.

Sulle 14 auto lo scarto assoluto medio dal rapporto della reference scende da 0,154 a 0,112. La station wagon è la più vicina in questa misura, con uno scarto di 0,029. La coupé resta il caso più distante fra le auto, a 0,156, e ha guadagnato solo 0,002. La compatta passa da 0,589 a 0,656, rispetto a 0,782 nella reference. La scrambler passa da 0,569 a 0,600 di profilo, rispetto a 0,639 nella reference. La larghezza della parte alta peggiora nel taxi e nella vista a tre quarti della scrambler, anche se la loro sagoma complessiva si avvicina nel rapporto altezza/larghezza.

[Risultati per tutti i modelli in CSV](previews/vehicles/misure-sagome.csv)

I parabrezza anteriori trasparenti mostrano sedili, cruscotto e volante modellati. Il materiale e la forma dei vetri laterali seguono il profilo di ogni cabina.

Le ruote girano in base allo spostamento reale e cambiano verso in retromarcia. Gli pneumatici interni ed esterni percorrono distanze diverse in curva. Sulla scrambler, ruota anteriore, manubrio, forcella, parafango e faro sterzano sullo stesso snodo inclinato. Carico, rollio e beccheggio muovono la carrozzeria. Le animazioni funzionano mentre si guida usando i pivot Blender esportati e i segnali della simulazione in Godot.

Ogni terminale è un punto di emissione del modello. Colore, frequenza e densità variano per veicolo e seguono il gas. La polvere parte dal contatto delle ruote posteriori con lo sterrato. Il fumo resta nello spazio del mondo quando il veicolo sterza. Gli effetti usano una sola mesh istanziata per veicolo con un massimo di 25 particelle durante l’emissione. I fanali reagiscono a freno e retromarcia.

Il test della flotta verifica tutti i pivot e gli scarichi importati, la rotazione in movimento, lo sterzo, la frenata e l’emissione dal punto modellato. Le inquadrature di confronto si riproducono in Godot con `tools/validation/review_vehicle_models.gd` e si impaginano con `tools/validation/compose_vehicle_review.py`.
