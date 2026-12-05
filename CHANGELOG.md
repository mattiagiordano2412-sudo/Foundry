# Changelog

## Quartiere sul mare · 0.8.1 (39)

- Il Lido non è solo una passerella: l’arenile ha attività raccolte a gruppi, una fascia di dune alberate, edifici bassi a bordo strada ed edifici più alti alle loro spalle.
- Nuova strada ad anello da 340 m collegata alla rete esistente, mantenendo i punti di sosta regionali. Continuità dei percorsi a piedi e dei raccordi della build 38 conservata.
- Materiali di sabbia, riva e dune distinti e accessi lasciati liberi da alberi e attrezzature. Niente asset di GTA.

## Lido attraversabile e quartieri differenziati · 0.8.0 (38)

- Passeggiata sul Lido di 281 m, tre raccordi fra arenile e passeggiata alta, padiglione percorribile e lato sport con rimessa.
- Forme, altezze, usi e finiture diverse tra viali, Marina residenziale, lato di lavoro del molo e terrazze sul mare; nuove soglie e campate su entrambi i lati delle basi costiere.
- Include anche il cammino Pine Creek–Hood e i sei spazi attraversabili del candidato 37, oltre ai controlli dei pedoni in entrambi i sensi.

## Quartieri attraversabili · 0.7.9 (37, candidato)

- Mercato e officina nell’Hood oltre la vecchia cinta, casa del parco e cammino continuo al ponte di Pine Creek.
- Portico della banchina, atrio del deposito e passaggio pubblico agli Studi.
- Spazi verificati con l’input del personaggio; i tratti dei pedoni sono validati in entrambi i sensi.

## Giro della mappa a livello strada · 0.7.8 (36)

- Rive dei due laghi raccordate al terreno al posto delle superfici blu sospese, con vegetazione da sponda.
- Lido con percorsi e pergolati, revisione su quattro lati dei blocchi Art déco e ingressi adattati all'altimetria delle Colline.
- 120 margini pedonali rifiniti secondo il quartiere, nuovi margini degli Studi e test ripetibile della mappa da strada.

## Meteo dinamico della mappa unica · 0.7.7 (35)

- Dieci condizioni di base in fronti graduali, con nebbia dipendente dalla geografia e neve sotto quota termica.
- Acqua, asfalto e terreno reagiscono: i ristagni, il fondo bagnato e la neve non scompaiono al termine della precipitazione.
- Cielo, piante, visibilità, audio e lieve grip variabile; previsione nella pausa e anteprime nel pannello di sviluppo. Regia del prologo intatta.

## Facciate e continuità del progetto · 0.7.6 (34)

- Le finestre sono centrate su ogni parete e non si troncano per effetto della ripetizione. Le terrazze e i balconi seguono le linee dei piani reali.
- Infissi, toni di facciata, finiture e proporzioni distinguono le famiglie e gli edifici vicini.
- Memoria di progetto versionata in [docs/project-memory](docs/project-memory/README.md).

## Fuga e quartieri abitati · 0.7.5 (33)

- La fuga comincia a piedi dopo lo scontro. Le pattuglie rimangono sulla strada e continuano fino allo scalo; gli agenti presidiano i furgoni. Il protagonista si volta verso l’inseguimento mentre si aggrappa al treno.
- I pedoni si distribuiscono su più isolati, usando marciapiedi e percorsi effettivi. Le attività e l’abbigliamento cambiano con il quartiere.
- Otto famiglie di edifici per Metropoli, coperture e facciate più riconoscibili nella Hood, pavimentazione e sedute civiche fuori dai passaggi principali.

## Superfici della mappa unica · 0.7.4 (32)

- Più grana e variazioni sul terreno, sulle strade e sulle pavimentazioni. Lastre, riparazioni, tombini, foglie e vegetazione variano fra città, Hood, Pine Creek e paesaggio.
- La rotazione orizzontale è abilitata in entrambi i versi su iPhone e iPad; i pulsanti e la minimappa seguono l’area libera intorno alla tacca.

## Prologo all’alba · 0.7.3 (31)

- Tronchi delle conifere prolungati dietro la chioma, fondi delle chiome chiusi anche a distanza e tronchi delle latifoglie raccordati.
- Radura con aghi, foglie, ciuffi, radici e legno caduto; breccia e piccoli detriti allo scalo.
- Nuova apertura bassa all’alba, stacco in prima persona con il battito delle palpebre e finale con carrello più ampio. [Descrizione tecnica](docs/FOUNDRY-PROLOGUE-DAWN.md)

## Pine Creek e Hood · 0.6.0-beta.7

- Rivisti i cicli di camminata, corsa e sprint ferale, con appoggi più leggibili.
- Nuove curve per gli attacchi, passo direzionale durante pugni e fendenti a terra e verifica del contatto su palmo e nocche. [Ricerche e misure](docs/MOVIMENTO.md#revisione-beta-7)

## Pine Creek e Hood · 0.6.0-beta.6

- Aggiunte 14 auto guidabili e una scrambler. Su touch, avvicinati alla portiera e premi Sali. Usa il joystick e il pulsante Freno per guidare. [Posizioni e comandi](docs/VEICOLI.md)

## Pine Creek e Hood · 0.6.0-beta.5

- Corrette le transizioni fra camminata, corsa e frenata. I piccoli dislivelli non avviano più una posa di atterraggio.
- Il corpo segue il bersaglio per tutto il colpo e lo mantiene nelle combo finché è raggiungibile.
- Focus rallenta gli NPC al 65% della velocità normale. Sistemati i comandi e lo stato delle ondate in città.

## Pine Creek e Hood · 0.6.0-beta.3

- Aggiunti sentiero del lago, sosta picnic e belvedere a Pine Creek, con ponte e segnaletica verso la hood.
- La hood arriva a quattro isolati. Il varco del giardino collega il campetto al cortile dell’officina e al vicolo di ritorno.
- Aggiunti materiali e grafiche ImageGen, una minimappa nord in alto e confronti dalla visuale del giocatore. [Percorsi e verifiche](docs/PINE-CREEK-HOOD-REVISION.md)

## Pine Creek e Hood · 0.6.0-beta.2

- La strada di contea collega Pine Creek ai due isolati della hood passando dal bosco, con un ritorno dal campetto attraverso il vicolo.
- Aggiunti il kit Blender modificabile, cinque GLB per Godot, l’atlante ImageGen e due catture di gioco. [Guida e verifiche](docs/HOOD-BETA.md)

## Pine Creek · 0.6.0-beta.1

- Aggiunta una cittadina forestale con strada, distributore a due accessi, tre cabine, bosco e circuito pedonale. La pausa collega la beta alla vecchia arena.
- Aggiunti kit Blender, 21 GLB e quattro tile diffuse originali con mipmap. La scena usa istanze per gli alberi e il sottobosco e regola ombre e risoluzione nei profili grafici.
- La navmesh segue gli ingombri della cittadina. Gli NPC cercano dall’ultima posizione vista, si separano negli spazi stretti e usano una posa di ricognizione. Gli appoggi sfumano al rallentamento.
- Aggiunte ondate da 2, 4, 6 e fino a 8 avversari sul pannello Admin di Pine Creek. Lo spawn rispetta gli ingombri e il limite globale.
- Aggiunti un test dell’anello con NPC e touch simulato, regressioni delle collisioni ad alta velocità e strumenti per la cattura e il benchmark grafico.

## Alpha 0.5.0 · Combat Overhaul 2.0

- Sprint bipede a 6,10 m/s, transizione ferale dopo 1,30 s di velocità sostenuta, ciclo di galoppo e punta di 10,60 m/s. Lo stato aereo conserva la velocità orizzontale e consente di riprendere il ferale all'atterraggio.
- Pulsante Pesante, sei pesanti di terra, calci con contatto del piede, pesanti aerei, quattro attacchi contestuali ferali e otto sequenze L/H per modalità. Carica e colpi mantengono sweep e reazioni localizzate.
- L'admin usa il routing touch nativo durante pausa e pannelli. Aggiunto **Spawn All Types** nella scheda Spawn per generare una formazione con tutti gli archetipi e riservare le posizioni prima di crearli.
- Il Combat Animation Lab espone sequenze miste, stato del salto, appoggi, velocità e carica dello sprint. [Note e verifiche](docs/COMBAT-OVERHAUL-2.md)

## Alpha 0.4.1 · Braccia e orientamento delle lame

- Aumentato il volume di braccio e avambraccio del protagonista lungo l’intera sezione. La sagoma si assottiglia gradualmente verso spalla e pugno. Le zone colpibili delle braccia seguono il nuovo spessore. [Confronto della sagoma](docs/previews/alpha-arm/braccia-rotonde.jpg)
- Raffinata la forma della mesh del protagonista su entrambe le braccia. Il profilo esterno rientra verso il gomito, la transizione fra le articolazioni è distribuita su più superficie e il polso si raccorda al pugno con una rastremazione più morbida. [Confronto ravvicinato](docs/previews/alpha-arm/profilo-braccia.jpg)
- Coordinati gomito, avambraccio e polso durante preparazione, impatto e recupero. Nei pugni diretti il braccio si estende vicino all’impatto e il polso rimane allineato al carico.
- Le mosse armate puntano la linea effettiva della lama, tenendo conto dell’asse del socket e della punta curva. Rivisti l’asse discendente dei diagonali, l’apertura del rovescio, l’estensione in aria e la guardia della mano libera.
- Ricampionate le pose nel file Blender e nel GLB del protagonista. Il preset iOS usa la versione 0.4.1.

## Alpha 0.4 · Revisione delle animazioni

- Ricostruiti idle, camminata e corsa bipede con appoggi più estesi e fasi distinte di carico e spinta. Riviste preparazione del salto, raccolta in aria e compressione in atterraggio.
- Aggiunto il passaggio progressivo e automatico dalla corsa allo sprint a quattro appoggi. Usa la velocità effettiva, soglie con isteresi e una finestra della falcata. Mani e piedi seguono il terreno con correzioni a peso variabile.
- Rielaborati i polsi in estrazione e retrazione, la guardia con lame estratte e l’orientamento durante la locomozione. Il Lab visualizza linea centrale, punta e sweep. Il contatto con gli ostacoli segue la curvatura visibile della lama.
- Rivisti i 24 attacchi moderni, il passaggio di appoggio fra colpi e il recupero a vuoto. La gestione delle combo usa il catalogo e le finestre esistenti.
- Aggiunti idle per Brute, Runner, Guard, Gunner e Coward. Rivisti anche postura del Brawler, preparazione dei colpi, schivate e reazioni localizzate. Il rinculo segue l’emissione dell’impulso. Il primo fotogramma di rialzata usa direttamente la posa fisica campionata.
- Aggiunti confronti video ripetibili e controlli di regressione per l’estensione della gamba, l’appoggio delle mani, l’allineamento delle lame, la mira e la continuità del ragdoll.

## Alpha 0.3 · Advanced Enemy AI

- Aggiunti NPC attivi con percezione visiva e sonora, memoria finita, Utility AI, NavMesh, morale, energia, personalità configurabili e quattro difficoltà.
- Training Dummy, Brawler, Gunner, Brute, Runner, Coward e Guard armato o disarmato condividono il rig. La libreria aggiunge 70 azioni dei nemici e uno sprint quadrupede opzionale del protagonista.
- Aggiunti coordinamento locale, attacchi corpo a corpo, parate e schivate, mira arcade, munizioni, ricarica e perdita dell'arma durante una caduta o la resa.
- Undici regioni virtuali registrano danno e direzione. Protezione IK della zona colpita, appoggi contestuali, massa per archetipo, inciampi, ragdoll e rialzata da posa fisica.
- Aggiunti spawn configurabile, gruppi autonomi, AI Inspector, overlay e Damage & Reaction Lab. I bersagli iniziali restano passivi per facilitare il testing del combattimento del protagonista.

## Alpha 0.2.1 · Profilo e fluidità

- Corretti la giunzione ascellare e i pesi di braccia, fianchi e bacino per conservare la silhouette durante la torsione. I due modelli restano mesh continue sul rig esistente.
- Distribuita la spinta dei colpi tra bacino e busto. L'arto libero accompagna il recupero, i polsi completano l'estrazione con tempi leggermente diversi e il piede di appoggio segue la finestra effettiva del colpo.
- La falcata prosegue quando si inizia a muoversi durante l'estrazione, il recupero di un colpo o l'assestamento dopo un salto in corsa. I piedi seguono la rampa durante l'appoggio.
- La guardia con artigli sfuma verso l'idle e il Combat Animation Lab può riprendere entrambi i lati. La barra mostra anche la fase di estrazione, retrazione e guardia.
- Aggiunti test di deformazione e stabilità su sequenze lunghe di input. Inclusi un confronto video di profilo a due velocità e fotogrammi affiancati.

## Alpha 0.2 · Combat Overhaul

- Aggiunti 24 attacchi, 10 pose e transizioni e 6 animazioni dedicate agli artigli sul rig esistente. Conservate le 48 clip precedenti del protagonista e le 18 dei bersagli.
- Sostituito l'avanzamento ciclico con sei percorsi deterministici, diramazioni direzionali, buffer singolo, collegamento dal follow-through, recuperi per contatto o fendente a vuoto.
- Il pulsante di attacco riconosce pressione breve, pressione prolungata, corsa e salto. Le nuove reazioni dei bersagli tengono conto di zona, direzione e perdita di equilibrio.
- Estrazione e retrazione hanno varianti da fermo, in movimento e in guardia. In movimento il filtro dell'AnimationTree applica il gesto al busto, alle braccia e ai polsi.
- Migliorate risoluzione e ordinamento dei contatti lungo la traiettoria, con deduplicazione per impatto e interruzione contro gli ostacoli.
- Aggiunto Combat Animation Lab con riproduzione delle clip e delle combo, bersaglio opzionale, tre camere, velocità 1×, 0,5×, 0,25× e visualizzazione dei contatti.
- Aggiornati preset APK e anteprima Web. Il sorgente Alpha 0.1 resta disponibile nell'archivio della release precedente.
