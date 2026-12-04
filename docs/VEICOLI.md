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

## Revisione delle 14 auto dalle schede di riferimento

La revisione parte dalle differenze riscontrate fra le tavole originali e il commit `41cbc4d`. Ogni auto ha sezioni trasversali proprie per carrozzeria e cabina, una distribuzione dei volumi distinta e punti ruota coerenti con il suo profilo. Le guarnizioni contornano aperture reali nei pannelli. Attraverso i vetri si leggono sedili, cruscotto e volante. Le finiture di vernice sono ritarate a partire dalle texture ImageGen già approvate. Le 14 auto passano complessivamente da 797.408 a 443.546 triangoli nei GLB, grazie soprattutto ai profili continui delle modanature e alla semplificazione del battistrada.

[Confronto modello per modello](previews/vehicles/reference-pass/confronto-14-auto.jpg) · [Sagome a larghezza normalizzata](previews/vehicles/reference-pass/sagome.jpg) · [Misure in CSV](previews/vehicles/reference-pass/misure.csv)

| Modello | Revisione |
| --- | --- |
| Pickup | Cofano con fronte più alto, cabina verticale, cassone profondo, paraurti avvolgente e pneumatici con spalla più alta. |
| Fuoristrada | Tetto piatto, coda verticale, luce libera maggiorata, gomme larghe tassellate e calandra più alta a sette feritoie. |
| Station wagon | Cofano piatto, tetto allungato, vetri posteriori squadrati, fari doppi, paraurti grigio e barre basse. |
| SUV | Fiancate più profonde, spalle sui passaruota, ruote più grandi, calandra larga e fendinebbia incassati. |
| Furgone da lavoro | Cabina corta, vano alto e a pareti quasi verticali, specchi grandi, giunzione del portellone in tinta e paraurti nero spesso. |
| Utilitaria anni ’90 | Forma trapezoidale, cofano corto, fari e indicatori distinti, modanature scure e cerchi stampati. |
| Compatta | Carrozzeria più corta e stretta con tetto ovoidale, occhi ovali, presa d’aria curva, fianchi puliti e tinta pastello. |
| Berlina usata | Tre volumi più netti, cabina rialzata, calandra a listelli e finitura opaca con patina sui bordi bassi. |
| Lowrider | Cofano largo, coda lunga con pinne che partono dai parafanghi, cromature, quattro fari e fascia bianca sulla gomma. |
| Muscle car | Cofano più spesso, presa raccordata, spalle posteriori larghe, calandra nera con quattro fari e pneumatici più larghi. |
| Coupé sportiva | Parafanghi separati dal fianco, tre bocche frontali incassate, prese laterali, sottoporta rialzati, fari inclinati e gomme ribassate. |
| Taxi | Muso più alto, finestrini rettilinei, fiancate e paraurti robusti, lanternino alto e fascia a scacchi. |
| Furgoncino | Sbalzo anteriore corto, vano merci più verticale, paraurti in plastica scura e copricerchi piccoli. |
| Monovolume | Cabina in avanti, terzo vetro laterale, sedili visibili, muso morbido con fari ovali e paraurti crema. |

Le sagome su fondo uniforme isolano il contorno. Il rapporto altezza/larghezza è una verifica ripetibile. La valutazione comprende anche forma dei volumi e dettagli delle tavole, con una prospettiva della reference stimata. La maschera delle reference è stimata dal colore e può includere una parte dell’ombra a contatto con le ruote. Lo scarto medio del rapporto altezza/larghezza scende da 0,113 a 0,072. La compatta ha il guadagno maggiore e passa da 0,655 a 0,739 rispetto a 0,782 nella reference. Gli scarti residui maggiori sono quelli di coupé sportiva e lowrider, rispettivamente 0,103 e 0,101. Il test di gioco verifica ingresso, uscita, sterzo, rotazione delle ruote, freni e scarichi per tutta la flotta.

## Parabrezza e frontali

La revisione usa le nuove schede di confronto e prende come base il commit `a999b72`. I parabrezza delle 14 auto hanno profili dedicati, con larghezze separate alla base e in sommità, angoli raccordati, guarnizioni continue e trasparenza regolata per modello. Il bordo scuro alla base copre l’attacco del vetro al cofano. I tergicristalli seguono la curvatura della superficie.

[Parabrezza a confronto con la reference](previews/vehicles/windscreens/parabrezza.jpg) · [Frontali e profili prima e dopo](previews/vehicles/windscreens/frontali-e-profili.jpg) · [Inclinazioni e altezze in CSV](previews/vehicles/windscreens/inclinazioni.csv)

| Auto | Controllo sul parabrezza e correzione della carrozzeria |
| --- | --- |
| Pickup | Vetro eretto con angoli raccordati, cofano rialzato, fari quasi quadrati e indicatori sottostanti. |
| Fuoristrada | Apertura quasi rettangolare e inclinazione conservata, griglia più alta, protezioni grigie e attacchi sul paraurti. |
| Station wagon | Vetro trapezoidale con inclinazione moderata, cofano più orizzontale, fari e ambra nello stesso gruppo. |
| SUV | Montanti più inclinati, cofano spesso e frontale su due livelli, con fendinebbia tondi. |
| Furgone da lavoro | Parabrezza alto, più inclinato, con spalle del tetto raccordate e paraurti più avvolgente. |
| Utilitaria anni ’90 | Cornice trapezoidale più inclinata e cofano più spesso, con gruppi ottici faro-indicatore. |
| Compatta | Vetro avvolgente con bordo superiore curvo, raccordo continuo col tetto, fari ovali e presa d’aria incassata. |
| Berlina usata | Montanti più inclinati, cofano rialzato e fari a corpo unico con indicatore. |
| Lowrider | Cornice cromata e curva, cofano piatto più alto, quattro lenti maggiorate e paraurti cromato più profondo. |
| Muscle car | Vetro più basso e inclinato, cofano più spesso, alloggiamento nero e quattro fari maggiorati. |
| Coupé sportiva | Cabina ribassata, parabrezza più disteso e bombato, lenti allargate e prese laterali più verticali. |
| Taxi | Parabrezza trapezoidale più inclinato, tre volumi più leggibili, paraurti più profondo e scacchiera estesa. |
| Furgoncino | Parabrezza più inclinato con spalle morbide, cofano corto e lenti più alte. |
| Monovolume | Vetro alto e inclinato, tetto più morbido, muso raccordato con lenti ovali e paraurti crema. |

Le misure sono ricavate dal vetro esportato in Godot. L’angolo è calcolato sulla linea al centro della superficie, dal punto più basso a quello più alto, rispetto alla verticale. I gradi descrivono i modelli prima e dopo. Delle reference è disponibile la vista a tre quarti, che viene usata per un confronto visivo della cornice e dei raccordi. Le viste frontali e laterali di Godot permettono di controllare l’inclinazione e la curvatura con la stessa camera e la stessa luce.

## Frontali riprogettati

La parte anteriore dei 14 modelli è ricostruita a partire dal perimetro del cofano e del paraurti. I profili in `tools/blender/vehicle_pipeline/nose_profiles.py` definiscono la sagoma, la curvatura frontale e le aperture di ogni auto. `front_surface.py` raccorda il frontale ai passaruota e costruisce le sedi di calandre, prese d’aria e gruppi ottici. Le lenti a più elementi hanno separazioni geometriche tra fari e indicatori.

La tavola mostra il confronto con la reference e con la revisione `8b12309`. Le immagini di Godot prima e dopo usano la stessa camera e la stessa luce. Le finiture riusano l’atlante ImageGen esistente. La variazione dell’enamel è stata ridotta per evitare macchie ripetute sui pannelli grandi.

[Tavola dei 14 musi](previews/vehicles/fronts/confronto.jpg)

`review_vehicle_models.gd` accetta `--all-angles` per le 12 viste di ogni auto, incluse la vista da sotto e le due pose con lo sterzo a fine corsa. `--orbit` aggiunge il giro attorno al veicolo. Le immagini controllano i raccordi della carrozzeria, gli attacchi degli specchietti, i passaruota e la posizione delle ruote. La reference rappresenta le auto a tre quarti. Le altre viste servono al controllo della geometria.

### Proporzioni a tre quarti

Per la revisione successiva ad `aa5fb68`, ogni frontale ha un profilo proprio di larghezza, altezza, arretramento delle spalle e raccordo ai parafanghi. Larghezza della carrozzeria, sbalzo e base del parabrezza sono stati corretti per modello. L’interasse e il raggio delle ruote sono rimasti gli stessi.

In `reference_front_landmarks.json` sono registrati i centri dei mozzi, l’altezza della gomma vicina e i punti del cofano, del muso e della lente rilevati sulla tavola. `review_vehicle_models.gd -- --match-reference` usa le ruote per calibrare la vista ortogonale in Godot. `compose_front_proportions.py` accosta le catture e, con `--baseline-project`, confronta il bordo proiettato dei GLB con quello della reference. Le misure in pixel descrivono questa inquadratura e dipendono anche dal modo in cui l’illustrazione rappresenta la prospettiva.

[Auto 01–07](previews/vehicles/fronts/proporzioni-1.jpg) · [Auto 08–14](previews/vehicles/fronts/proporzioni-2.jpg) · [Scarti dell’ingombro frontale](previews/vehicles/fronts/ingombro-frontale-proiettato.csv)

### Carrozzerie viste da tutti i lati

I raccordi tra cofano e parafanghi sono stati smussati a partire dalla versione `1bab992`. I profili di coda e delle vetrature sono in `tools/blender/vehicle_pipeline/coachwork_profiles.py`. I profili posteriori estendono lo stile della reference a tre quarti anteriore. Le giunzioni di portiere, le fasce laterali e i bordi dei passaruota seguono le superfici della carrozzeria. Le barre sul tetto hanno piedini ancorati al tetto e i terminali di scarico sono collegati al sottoscocca.

| Auto | Controllo e correzione |
|---|---|
| Pickup | Cassone aperto con fianchi formati, fondo nervato e sponda con maniglia. |
| Fuoristrada corto | Cofano raccordato alle spalle alte, bordi protettivi ai passaruota e coda corta con barra scura. |
| Station wagon | Cofano disteso, ottiche posteriori orizzontali e barre sul tetto più basse. |
| SUV familiare | Spalle anteriori più piene, portellone avvolgente e fanali posteriori alti. |
| Furgone da lavoro | Due porte posteriori con chiusura e cerniere, fari verticali e fascia di protezione. |
| Utilitaria anni ’90 | Vetri laterali rastremati, lamiera sopra i passaruota e bordo del portellone arrotondato. |
| Compatta cittadina | Superficie continua dell’abitacolo, finestrini laterali più ampi e coda ovale. |
| Berlina usata | Giunzione del bagagliaio, ottiche posteriori orizzontali e usura aderente al sottoporta. |
| Lowrider | Cornici brillanti, coda con pinne e due ottiche per lato. |
| Muscle car | Cofano raccordato alle spalle, traversa scura posteriore e tre elementi ottici per lato. |
| Coupé sportiva | Presa laterale sagomata sulla fiancata, fanali sottili e diffusore con doppio scarico. |
| Taxi | Scacchi modellati sulla lamiera, portiere leggibili e bagagliaio a tre volumi. |
| Furgoncino | Porte di carico asimmetriche, fanali arrotondati e paraurti corto. |
| Monovolume | Vetratura curva, coda bicolore e guide del tetto aderenti. |

`compose_coachwork_review.py` accosta le catture prima e dopo dalla stessa camera Godot per ogni auto. La rassegna include i sei lati principali, quattro viste a tre quarti e le due pose a fondo sterzo.
