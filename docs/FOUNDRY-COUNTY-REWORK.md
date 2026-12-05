# Revisione strutturale · Hood e Pine Creek
Base pubblica: build 36, commit 1f90048abfa1852588ff4e2898e17f5c11674a89.
Obiettivo del gioco: sembrare un luogo curato in ogni spostamento ordinario. La mappa attuale è un prototipo giocabile molto lontano dal livello finale. Non è un giro di oggetti e non va rilasciata una IPA a ogni piccolo passaggio.
## Quello che cambia
- Nel retro est dell'Hood, il lato del quartiere che prima finiva in un muro diventa una destinazione pedonale. Mercato coperto con spazi veri tra i banchi, officina a serranda aperta, due ingressi fisici collegati alla strada secondaria. Materiali, coperture e silhouette volutamente diversi. Nessun movimento delle strade esistenti, dei parcheggi, del campetto o dell'arrivo da Pine.
- Zona Pine: la casa del parco è percorribile da entrambe le porte. Il ritorno dell'anello del lago attraversa la struttura, e può proseguire verso la strada dal sentiero est già esistente. Dentro: tavoli di orientamento, scaffali, finestre sui lati e un passaggio libero, non una facciata finta.
- La vecchia parete invisibile da 116 m (ereditata dalla scena separata di Hood) fermava il personaggio davanti a entrambi i nuovi ingressi; è stata aperta solo nei due passaggi reali. Raccordati anche i muri visibili, altrimenti il giocatore sarebbe passato «dentro» alla muratura. I tratti laterali e la scena Hood legacy non sono stati aperti globalmente.
- Gli NPC possono usare più luoghi nella stessa zona senza rimpiazzare i percorsi esistenti e senza aumentare il limite mobile. L'apertura fisica è verificabile con i controlli reali, non con una telecamera che attraversa il muro.
## Cosa resta
- Il lavoro della giornata deve andare oltre queste aree. Passaggio successivo: Porto e Deposito. Costruire una sequenza entrata, soglia, attraversamento e rientro, partendo dagli assi dell'uso reale. Seguire anche un percorso a piedi utile di 4–5 minuti, con cambi di inquadratura al livello del giocatore. Ispezionare a orari diversi, non celebrare la semplice presenza degli asset.
- Altri punti non approvati: tratti periferici di Marina e Colline; piazzali degli Studi; margini ripetitivi del Lido; qualità delle texture a distanza. In Hood, il nuovo percorso pedonale non implica che tutti i fronti vecchi siano rifatti e la Via dei Servizi va giudicata anche da dietro.
- La grafica dell'anteprima offline non è la resa sul dispositivo. Quando si consegnerà un'altra IPA, va preparata dalla testa verificata, non da screenshot di una build intermedia.

## Secondo passaggio: strade di lavoro
- Porto: il portico Banchina Nord ha tre campate, ingresso dalla strada, percorso sotto copertura, due sportelli arretrati e visuale passante. Non sposta il molo o il percorso logistico.
- Deposito: atrio realmente attraversabile da entrambi i lati con pensiline e materiale di lavoro, lasciando la carreggiata libera. Nel primo test il raccordo invadeva la strada, nel secondo finiva dentro il fronte laterale: riposizionato e ritestato con i comandi.
- Studi: percorso dalla strada al piazzale pubblico, biglietteria e casting ai lati, accesso centrale attraversabile. I vecchi piazzali di servizio restano percorribili.
- 9 tratti a piedi verificati con l'input del personaggio, 49 m complessivi, 108 campioni di spazio libero e suolo continuo. Questi sono controlli dei nuovi spazi, non copertura dell'intera mappa. Il confronto viene dalle vere mesh della scena; non sostituisce un giro su un iPhone.
- Dopo il secondo passaggio: continuare nelle strade ordinarie fra questi nuovi luoghi; in particolare Colline, Marina e Lido. Correggere gerarchie dei materiali stradali, vegetazione fuori scala e giunzioni dei marciapiedi. Nei giri del pezzo successivo, misurare la coerenza di almeno un tratto continuo, non solo il centro dei luoghi ben riusciti.

La verifica della popolazione ha intercettato due direzioni di un segmento nel vecchio Hood che attraversava una parete importata da un lato solo. Ora ogni tratto viene verificato nei due sensi prima di essere assegnato. Nel replay: 1.428 collegamenti validati, otto passaggi assegnati, 129 residenti distinti incontrati e ancora massimo 16 attivi su mobile.


## Terzo passaggio: percorso e ponte tra Pine Creek e l’Hood
- Il collegamento già guidabile non aveva un percorso pedonale leggibile per tutto il tratto. Un nuovo cammino di 112,15 m parte dal vialetto delle cabine, segue la curva, attraversa il ponte e arriva all’imbocco dell’Hood, senza sovrapporre i campioni centrali alla corsia.
- Allargato il ponte ai lati, tracciata la parte pedonale e distinto lo sterrato dalle doghe. Conservata la corsia auto. Il replay ha intercettato il vecchio cartello che sbarrava la nuova traiettoria: il cartello è stato spostato e il personaggio ha attraversato tutto nei due sensi, 28 passaggi per verso e nessuna perdita di suolo. La mappa legacy non è stata allargata.
- Ricontrollo stradale dopo il ponte: percorrenza auto 317,54 m verso Hood e 318,14 m al ritorno, nell’unica scena.
- La build 36 resta quella mandata in chat. La build 37 è un candidato locale verificabile, da non inviare come mappa finita. I giri proseguono oggi: curare i tratti intermedi anche negli altri distretti. Un cammino o un portico non danno da soli densità, qualità e atmosfera a tutta la città.
