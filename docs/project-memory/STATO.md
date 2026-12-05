# Stato e continuità

Aggiornato il 5 dicembre 2026. Godot 4.7.2, renderer Compatibility, progetto Alpha Sandbox / Foundry. Il nome definitivo del gioco non è deciso. GitHub: `mattiagiordano2412-sudo/Foundry`.

## Base verificata
- **0.7.5 / build 33**, sorgente `55cc30afbf5ef580eb5dc56c3f050430e61f2e9a`, ramo `codex/foundry-pursuit-and-streets`. IPA non firmata consegnata. Mantiene mappa unica, rotazione orizzontale nei due versi, prologo alla ferrovia, pedoni distribuiti e otto famiglie di edifici.
- **0.7.6 / build 34**, sorgente `5648388c37cb0d877b01318723263e7bd20fcaf9`, ramo `codex/foundry-facades`: revisione delle finestre e delle palette, con questa cartella di memoria.
- **0.7.7 / build 35**: meteo dinamico sulla mappa unica, con pausa che mostra condizioni e previsione. Non sostituisce la luce della scena introduttiva.
- **0.7.8 / build 36**: primo giro di revisione a livello strada, [diario delle ispezioni](../FOUNDRY-STREET-QA.md). Ramo di lavoro `codex/foundry-street-polish`; seguiranno ulteriori passaggi.
- **0.8.1 / build 39**: [rifacimento del Lido](../FOUNDRY-LIDO-39.md), spiaggia, dune e città nello stesso insieme. La mappa non è finita.
- **0.8.2 / build 40**: [Marina e ovest integrati](../FOUNDRY-MAP-40.md) sul ramo `codex/foundry-street-polish`. Lavoro di Codex su Centro, Colline e Porto integrato invece di rifare gli stessi lotti. Prossima priorità: percorso ordinario di collegamento in un'area ancora debole (ad esempio retro di Studi → Deposito → case della valle), valutato sia dall'insieme sia a terra.
- **0.8.3 / build 41**: [collegamento Valle e ora blu](../FOUNDRY-MAP-41.md). Il nuovo asse usa il ponte pedonale esistente; quattro attraversamenti e fronti sui due lati senza confondere le tre aree. Continuare sulle vie ordinarie di Piccola Città verso Foresta e sui passaggi fra densità diverse, non rincorrere un singolo landmark.
- **0.8.4 / build 42**: [rifacimento della darsena](../FOUNDRY-MAP-42.md) e integrazione del [passaggio artistico di Pine Creek](../FOUNDRY-ART-TEST-42.md). Lo stile si valuta sul fronte, non per oggetti aggiunti. I ritocchi successivi dovranno correggere tessuti ordinari e verde legato agli ingressi del quartiere, non tornare a promuovere fazzoletti singoli come se la mappa fosse finita.
- **0.8.5 / build 43**: [isolati dietro la darsena e Piazza del Sale](../FOUNDRY-MAP-43.md). Revisione dei volumi intermedi e degli spazi a terra. La mappa richiede ancora lavoro: spostare il prossimo passaggio artistico su un altro quartiere, non ricominciare dalla darsena.
- **0.8.6 / build 44**: [Piazza del Sale a livello giocatore](../FOUNDRY-MAP-44.md). La biblioteca è stata ridisegnata; la piazza ha più quote a terra e serve ingressi veri. Applicare la stessa regola dei marciapiedi e dei livelli alle altre zone urbane, senza dichiararle già corrette.
- **0.8.7 / build 45**: [Salita dei Pini e palme della Marina](../FOUNDRY-MAP-45.md). Prima applicazione della regola dei marciapiedi al pendio delle Colline; vecchie palme riposizionate nel giardino della Marina, fuori dall’officina.
- **0.8.8 / build 46**: [Via delle Botteghe nella Hood](../FOUNDRY-MAP-46.md). I due accessi di mercato e officina hanno un nuovo collegamento pedonale e fronti con usi differenti, senza rifare il campetto o cambiare il quartiere degli NPC.
- **0.8.9 / build 47**: [strada principale della Hood, riferimenti di Davis e Forum Drive](../FOUNDRY-MAP-47.md). Nuova sequenza barbiere, campetto, botteghe e soglie; marciapiedi, cordoli e rampe alla quota del gioco.
- **0.9.0 / build 48**: [oltre il campetto](../FOUNDRY-MAP-48.md). Nuovo raccordo fra la strada esistente, il retro del campetto, le corti e la fascia verde, senza un taglio netto al bordo della scena.
- **0.9.1 / build 49**: [cemento alle soglie e attacco urbano di Valle](../FOUNDRY-MAP-49.md). Sistemata la continuità del cemento sui quattro lati dietro il campetto; nuova strada abitata alla prossima zona, presso il raccordo.
- **0.9.2 / build 50**: [fronte est di Valle](../FOUNDRY-MAP-50.md). Cemento sui quattro lati, due nuovi edifici fra quelli esistenti e marciapiede continuo per oltre 100 m.
- **0.9.3 / build 51**: [strada dei capannoni al Deposito](../FOUNDRY-MAP-51.md). Officine senza tetti sovrapposti, piazzali di carico, marciapiede e collegamento al percorso degli Studi.
- **0.9.4 / build 52**: [secondo passaggio al Deposito](../FOUNDRY-MAP-52.md). Pareti, coperture e funzioni distinte; terrazza della mensa collegata fisicamente al marciapiede.
- **0.9.5 / build 53**: [strada pedonale del retroporto](../FOUNDRY-MAP-53.md). Il percorso aggira il terminale e collega tre fronti con usi distinti e cemento alle soglie.
- **0.9.6 / build 54**: [retroporto operativo e raccordo per Pine Creek](../FOUNDRY-MAP-54.md). Caratterizzazione dei piazzali del Porto e passaggio dalla strada urbana al bosco, con rampa, fermata, cemento alle soglie e terra vera nei tratti verdi.
- **0.9.7 / build 55**: [dal mercato alle corti della Piccola Città](../FOUNDRY-MAP-55.md). Nuovo percorso continuo, accesso al chiosco e corte rialzata, senza sostituire mercato e case esistenti.
- **0.9.8 / build 56**: [isolato della Piccola Città rifinito dopo il feedback sui vuoti](../FOUNDRY-MAP-56.md). Fronti occupati, giardini delimitati e raccordi oltre i limiti del precedente intervento.
- **0.9.9 / build 57**: [materiali e smussi condivisi](../FOUNDRY-MAP-57.md). Cambiamento trasversale alle zone, non rifacimento di tutti i modelli. Confronti Piccola Città, Porto, Centro e Pine Creek.
- **0.9.10 / build 58**: [luce, acqua, silhouette e dettagli dalle reference](../FOUNDRY-MAP-58.md). Panorami volumetrici precalcolati, riflesso direzionale, fronde a due distanze, vetrate calde e bordi della cascata.
- **0.9.11 / build 59**: [bordi in cemento contro le facciate e via dei Cordai](../FOUNDRY-MAP-59.md). Collegamento tra giardino e terrazza della Marina, portico percorribile e regola applicata ai fronti urbani generati; gli asset su misura restano da controllare singolarmente.
- Il giocatore firma e installa l’IPA da sé: pubblicare il file IPA diretto, non chiedergli di estrarre uno ZIP. Specificare se sono stati verificati solo il pacchetto e i replay oppure anche l’installazione fisica. Non confondere i rami con quello predefinito.
- La build 33 ha superato i replay Godot di prologo, inseguimento a veicolo fermo, NPC, percorsi, architettura e rotazione. Mantiene 400 residenti persistenti e limite mobile di 16 corpi attivi. Questi risultati non provano il framerate sul dispositivo.

## Riprendere il lavoro
1. Leggere il feedback più recente e [FEEDBACK-APERTO.md](FEEDBACK-APERTO.md).
2. Partire dalla build indicata, preservare gli altri rami e controllare il confronto con l’ultima build consegnata.
3. Prima di chiudere: aggiornare questa pagina e il feedback con cosa è cambiato e quali verifiche mancano.

Vedi anche [recap della build 33](../FOUNDRY-BUILD33-REVIEW.md) e [allineamento del prologo all’alba](../FOUNDRY-PROLOGUE-DAWN.md).
