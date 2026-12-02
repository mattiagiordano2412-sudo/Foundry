# Alpha 0.2 · Combat Overhaul

## Baseline

La cattura PRIMA è stata prodotta dalla copia Alpha 0.1 aggiornata al passaggio di revisione del movimento. Sono passati i 51 controlli della build di partenza. Il rig e la pesatura sono stati controllati con Blender. Il GLB originario campiona le pose a 60 Hz. Le curve tra pose sono Hermite nello script Blender e lineari o a gradini sui campioni del GLB.

| Alpha 0.1 | Risultato dell'audit |
| --- | --- |
| Pugno | Sinistro 0,533 s, destro 0,567 s, pesante 0,767 s. Sequenza ciclica che avanza a fine clip. |
| Artigli | Fendenti 0,583–0,733 s, stoccata 0,667 s. Estensione e retrazione condividono la durata di 0,333 s. |
| Input | Evento di pressione, buffer di 160 ms, attacco ammesso a terra, corsa attenuata durante il cambio degli artigli. |
| Contatto | Campioni delle mani/lame, sweep e limite contro ambiente. Un bersaglio per ID di attacco, indipendentemente da eventuali seconde mani. |
| Reazione | Clip direzionali e molla, passo di sostegno, ragdoll a 15 corpi e rialzo dalla posa fisica. |

## Comandi

| Intenzione | Comando |
| --- | --- |
| Attacco rapido | Tocca e rilascia Attacco, oppure clic breve |
| Combo | Ripeti Attacco durante il gesto. Il buffer accetta un singolo comando successivo. |
| Diramazione | Mantieni il joystick di lato durante un collegamento con più uscite |
| Pesante | Tieni Attacco per circa 220 ms a terra |
| In corsa | Premi Attacco con Corsa attiva e direzione di movimento |
| In aria | Premi Attacco durante il salto, una sola volta per volo |
| Pugni o artigli | Tocca Artigli oppure premi Q. Durante un attacco si attende il recupero prima di cambiare modalità. |

I percorsi A, B e C avanzano in ordine dopo una pausa di circa un secondo dall'ultima sequenza. Il Lab consente di selezionare un percorso direttamente.

| Modalità | Percorso A | Percorso B | Percorso C |
| --- | --- | --- | --- |
| UNARMED | Jab sinistro, cross destro, gancio sinistro | Jab destro, cross sinistro, montante | Jab sinistro, doppio pugno, pesante |
| CLAWS | Fendente sinistro, fendente destro, diagonale sinistro | Diagonale destro, fendente destro, doppio fendente | Fendente incrociato, inverso, rotazione |

Collegamenti aggiuntivi portano fino a cinque attacchi. Il [catalogo](../assets/combat/catalog.json) contiene attacchi, precedenze e uscite, finestre delle mani, recuperi e condizioni. Un collegamento inizia dopo l'ultima finestra di contatto, con una miscela dalla posa visibile. Il personaggio conserva la velocità controllata durante rincorsa e attacco aereo. La traslazione fisica usa la collisione del controller.

## Pose, collisioni e passaggi di revisione

- Prima revisione. Aggiunti profili separati per la traiettoria delle mani, contro-rotazione del bacino, spalle sfalsate, appoggio del piede e recupero dopo il colpo. La revisione delle curve ha evidenziato una chiusura tardiva del fendente rotatorio. Nei doppi colpi il busto conservava troppo a lungo la preparazione della prima mano.
- Seconda revisione. Anticipato il completamento della rotazione e trasferito il peso verso la seconda mano nei colpi doppi. Allungata l'apertura dei movimenti laterali e differenziata l'entrata del fendente incrociato e inverso. Ordinati i contatti per posizione lungo lo sweep prima di applicare la deduplicazione.
- Gli artigli si muovono come quattro geometrie rigide innestate nelle mani. La progressione della lama e il cue metallico condividono il tempo della clip. Durate 400–467 ms in apertura e 350–383 ms in chiusura. Quando il personaggio si muove la maschera lascia parametri e fasi delle gambe al BlendSpace.
- Lo sweep campiona la posa già applicata alla mesh. Le finestre possono essere simultanee o sequenziali per mano. Due lame nello stesso impatto valgono un contatto per bersaglio. Un doppio attacco con due finestre può colpire due volte. Un muro tronca il percorso e può avviare il recupero.
- Il bersaglio usa altezza, zona e direzione del contatto per la reazione. Le spinte consecutive riducono l'equilibrio. Il ragdoll precedente riceve il momento d'urto dalla posa corrente.

## Combat Animation Lab

Apri con **F2** o da **Admin → Laboratorio combattimento** nella build debug. Scegli una clip e premi Riproduci. Le combo A/B/C usano il moveset della clip selezionata. Il bersaglio è opzionale. Le viste frontale, di lato e a tre quarti, le velocità 1×, 0,5× e 0,25× e gli overlay permettono di ispezionare posa, finestre di contatto e traiettorie.

## Verifiche e limiti

Le 40 nuove animazioni del protagonista sono presenti nel GLB e nelle azioni del sorgente Blender. Gli indici e gli attributi delle mesh del protagonista e dei bersagli coincidono byte per byte con la baseline. Anche i campioni delle 66 clip precedenti coincidono per osso e canale.

Passati 51 controlli di regressione e 34 controlli combat dedicati. Sono inclusi i sei percorsi, tenuta del pulsante, rincorsa e attacco aereo in entrambi i moveset, cambio modalità durante una combo, contatto su più bersagli, muri, reazioni consecutive, 100 cicli degli artigli, spawn di 36 bersagli e input touch concorrenti.

La griglia di prova ha verificato il contatto di tutti i 24 attacchi contro un bersaglio passivo. La correzione della rotazione applica la posa IK prima di ruotare l'intero rig, così le lame seguono realmente la traiettoria in scena. Il fendente rotatorio ha raggiunto 15 posizioni su 15 nella griglia frontale del test con distanze fra 0,63 e 1,04 m.

```sh
godot --headless --path . --fixed-fps 60 --script tools/validation/check_contact_grid.gd -- --empty
```

Le tavole mostrano per ogni attacco preparazione, contatto nominale e follow-through da tre viste. Il video comparativo riprende percorsi giocati in Godot e una reazione del bersaglio. La qualità del frame pacing, la risposta audio e l'ergonomia del tocco sui dispositivi fisici richiedono ancora una prova. La configurazione iOS richiede Xcode e provisioning. L'APK Android è stato esportato e la firma è stata verificata con apksigner.

## Riferimenti consultati

La ricerca ha usato descrizioni di presentazioni, interviste, note degli sviluppatori e materiali didattici accessibili dai risultati indicati. I video su YouTube non sono stati riprodotti in Cloud.

- Insomniac e Rocksteady per la continuità fra pose di attacco e la varietà delle entrate. [Marvel’s Spider-Man 2, Animation Summit](https://gdcvault.com/play/1034543/Animation-Summit-Thwips-and-Hugs) · [Descrizione PlayStation di Arkham Knight](https://www.youtube.com/watch?v=9hm-z2d3D64)
- Sloclap per meccanica del corpo, rapidità e separazione delle azioni. [Intervista agli sviluppatori di Sifu](https://www.unrealengine.com/developer-interviews/old-boy-john-wick-sifu-the-design-of-a-pak-mei-master) · [Blender Studio, Animation Fundamentals](https://studio.blender.org/training/animation-fundamentals/)
- High Moon e il resoconto sul lavoro di Raven per l'opposizione fra armi e mani libere, la personalità dei fendenti e le entrate con slancio. [Deadpool, Sean Miller](https://blog.playstation.com/2013/03/07/deadpool-on-ps3-madness-is-his-method/) · [X-Men Origins Wolverine, hands-on](https://www.gamespot.com/articles/x-men-origins-wolverine-hands-on/1100-6207495/)
- Boneloaf e Wolfire per la reazione smorzata e l'uso delle correzioni procedurali sopra pose originali. [Note ufficiali di Gang Beasts](https://gangbeasts.game/posts/) · [David Rosen, GDC](https://www.gdcvault.com/play/1020583/Animation-Bootcamp-An-Indie-Approach)
