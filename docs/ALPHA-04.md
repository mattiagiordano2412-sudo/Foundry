# Alpha 0.4 · Revisione delle animazioni

La correzione è partita dalla scena di gioco della 0.3 estratta dall’archivio conservato in `build/alpha-0.3-source.zip`. Le riprese affiancate usano la stessa mappa, gli stessi input, una camera ripetibile e il tick a 60 Hz. Le esportazioni H.264 mostrano la sequenza a velocità normale e poi al 50%. Gli effetti di impatto e il tremolio della camera sono disattivati nelle riprese di studio.

## Confronti

- **Profilo.** Idle, passo analogico, passo pieno, corsa bipede, sprint automatico, ritorno al passo e frenata. Sulla 0.3 lo stesso input attiva la corsa bipede. [Video locomozione](previews/alpha04/locomozione-prima-dopo.mp4)
- **Tre quarti ravvicinato.** Estrazione, guardia, camminata armata, fendenti e retrazione. Nel Combat Animation Lab, **Traiettorie** mostra linea centrale e punta delle lame in azzurro e viola e gli sweep in ambra. [Video artigli](previews/alpha04/artigli-prima-dopo.mp4)
- **Profilo del combattimento.** Un percorso di tre pugni e uno di tre fendenti, con lo stesso input alla stessa fase dei colpi. [Video combo](previews/alpha04/combo-prima-dopo.mp4)
- **Reazioni.** Salto di corsa, colpo localizzato alla spalla e caduta con rialzata. La reazione è innescata alla stessa posizione e con lo stesso impulso nelle due versioni. [Video reazioni](previews/alpha04/reazioni-prima-dopo.mp4)
- **Fazioni.** Sedici NPC attivi osservati dalla telecamera di gioco durante approccio e prime azioni. [Video scontro](previews/alpha04/scontro-fazioni.mp4)
- **Archetipi.** Posture di riposo e transizioni durante le decisioni normali dei singoli NPC. [Scheda NPC](previews/alpha04/npc-posture.jpg)
- **Schede dei 24 attacchi.** Preparazione da davanti, contatto di lato e recupero a tre quarti. [Pugni 1](previews/alpha04/combat-unarmed-1.jpg) · [Pugni 2](previews/alpha04/combat-unarmed-2.jpg) · [Artigli 1](previews/alpha04/combat-claw-1.jpg) · [Artigli 2](previews/alpha04/combat-claw-2.jpg)

## Correzioni per passaggio

| Famiglia | Prima correzione | Verifica e correzione successiva |
| --- | --- | --- |
| Idle | Bacino rialzato, appoggi differenziati e respirazione sfalsata | Nella ripresa di profilo il braccio dominante dondolava ancora. Ridotte le oscillazioni parallele e introdotta una piccola sequenza di assestamento sfasata tra collo, testa e avambraccio. La guardia armata si rilassa conservando la direzione delle lame. |
| Camminata e corsa bipede | Ricostruiti contatto, carico, passaggio e spinta con più estensione della gamba portante | In profilo il passo recuperava il piede troppo in alto e la corsa accorciava il primo appoggio. Abbassato il recupero del piede libero, spostato il trasferimento laterale e rialzata la fase di assorbimento della corsa bipede. |
| Sprint quadrupede | Introdotto il raccordo automatico e separati carico, spinta e sospensione | Misurate mani troppo alte al centro del carico. Il bacino ora inclina prima la schiena, la spalla scende nello spazio raggiungibile dall’arto e la mano mantiene l’appoggio durante il rilascio del peso. Rifinita la cadenza della parte centrale della traiettoria dopo la misura dello scivolamento. |
| Artigli | Rivista la geometria del taglio a contatto con l’ambiente. Pose di presa e rilascio ridisegnate con traiettorie IK del polso | Nel ravvicinato la prima posa di presa chiudeva troppo il gomito e la mano poteva orientare la lama verso il fianco durante la falcata. Riviste l’apertura del polso e le direzioni durante il passo. In appoggio quadrupede la lama punta più avanti mentre il palmo riceve il peso. |
| Combo | Bacino meno abbassato, inerzia della testa ritardata e braccio libero attivo nel cambio di peso | La ripresa di profilo ha mostrato le caviglie sotto il piano durante il recupero a vuoto. Rifatta la posa di assorbimento con i piedi ricalcolati dopo lo spostamento del bacino. Differenziate le inclinazioni di jab, gancio, montante e fendenti. Conservato per pochi istanti l’appoggio del colpo precedente durante il collegamento. |
| NPC | Idle specifici e preparazioni dei colpi con stacchi e appoggi distinti | Ricalcolati i piedi dopo lo spostamento del bacino nelle reazioni localizzate. Allineata la canna del blaster al raggio nell’istante del fuoco. Rimossa una sovrascrittura della posa fisica sul primo frame di rialzata. Se la capsula eretta è ostruita, viene cercato un punto libero vicino al bacino. |

## Misure nella sandbox

- Camminata piena, tratto stabile di profilo. La mediana dell’angolo interno del ginocchio passa da **97,8° a 147,2°** per la parte centrale dell’appoggio. Il bacino sale da **0,503 m a 0,590 m** rispetto al controller. Nel test indipendente, con sprint automatico escluso, la deriva media al centro dell’appoggio è **0,028 m/s** al passo e **0,116 m/s** in corsa bipede.
- Sprint rettilineo pieno. Nella finestra centrale della mano, da 0,11 a 0,27 della fase di ciascuna mano, la prima revisione rimaneva a 26–27 cm dal controller. La posa finale porta entrambi i palmi a una mediana di circa **5,3 cm**, pari all’altezza del centro del pugno in appoggio. La deriva orizzontale mediana sugli intervalli consecutivi di questa finestra è prossima a zero nel rettilineo. Il risultato dipende dalla fase e dalla superficie. Avvicinamento, rilascio e curve consentono uno scorrimento controllato.
- L’innesco automatico richiede intenzione di corsa, appoggio a terra, velocità effettiva oltre **4,18 m/s** e direzione compatibile per almeno **160 ms**. L’uscita usa la soglia distinta di **3,42 m/s**. Salto, attacco, cambio degli artigli e perdita del terreno riducono la durata del raccordo. I parametri sono in `scripts/tuning.gd`.
- Nel recupero a vuoto dei due percorsi filmati, l’altezza minima della caviglia è passata da **2,9 cm a 9,6 cm** sopra l’origine del controller. Il nuovo valore corrisponde al riferimento della caviglia in appoggio.
- Protagonista e NPC conservano rig e modello. I GLB contengono **89** e **93** clip distinte, rispettivamente. Il controllo esamina anche le influenze del rig, le normali e la continuità delle mesh.

## Verifiche e limiti

- **In gioco.** Pose e transizioni della locomozione riviste da davanti, di profilo, da dietro e dalla camera della sandbox. Estrazione e retrazione confrontate a tre quarti. Combo complete, appoggi quadrupedi, interruzione per salto o artigli, reazione alla spalla, caduta, rialzata e combattimento di gruppo osservati in riprese Godot. Le schede dei colpi individuali isolano le pose. Il video delle fazioni usa le decisioni normali dell’IA.
- **In automatico.** 56 verifiche sandbox, 44 di combattimento e 50 di IA e sprint. Includono 100 cicli completi delle lame, contatti in corsa e salto, mira, 11 regioni di danno, ritmo delle combo, ostacoli, rampa, più puntatori touch, 36 manichini e contiguità della posa al passaggio dal ragdoll. La griglia frontale prova 15 posizioni per ciascuno dei 24 attacchi e conferma almeno un contatto valido per ogni mossa. Il soak con fazioni simula 10.800 tick.
- **Limiti dell’ispezione.** Il controllo visivo copre le azioni principali, le pose dei 24 colpi e sequenze rappresentative degli NPC. L’intera libreria GLB è stata scansionata per deformazioni e integrità. Le combinazioni rare di AI, ostacoli, angolazione e danno restano da provare individualmente. Le mani possono scorrere in ingresso e uscita dell’appoggio, soprattutto in curva. La fase centrale sul rettilineo è quella misurata.
- **Su dispositivo.** L’APK debug è stato esportato e la firma è stata verificata. Le prove touch usano eventi sintetici sullo stesso percorso di input della HUD. Restano da verificare su hardware reale frame pacing, risposta touch fisica e resa grafica. Il preset iOS è aggiornato. Compilazione e firma richiedono macOS, Xcode e provisioning.

## Riproduzione delle prove

Esegui i comandi da terminale dopo aver importato il progetto in Godot, su un display X11 o Wayland.

```sh
godot --path . --fixed-fps 60 --resolution 640x360 \
  --script tools/validation/review_alpha04.gd -- --empty \
  --scenario=gait --angle=side --capture=/tmp/alpha04-dopo
python3 tools/validation/encode_alpha04.py /tmp/alpha04-prima /tmp/alpha04-dopo /tmp/profilo.mp4
```

Usa `--headless` per generare il CSV delle pose senza immagini. Gli scenari `hands`, `combo`, `actions`, `stress`, `groups` e `profiles` usano rispettivamente prove di presa, combo, salto e reazioni, cambi in velocità, scontro di fazioni e archetipi. Le viste di studio includono `front`, `quarter`, `side` e `back`. `game` mantiene la camera della sandbox. Con `--axes` si attiva l’overlay degli artigli. Le suite automatiche e i controlli Blender sono elencati nel README.

I sorgenti Blender modificabili sono in `tools/blender/sources`. L’archivio `build/alpha-0.3-source.zip` conserva la versione precedente. Le misure e le riprese sono state eseguite su Godot 4.7.2 con renderer Compatibility e Mesa llvmpipe su Linux. Blender 4.3.2 ha esportato i rig.
