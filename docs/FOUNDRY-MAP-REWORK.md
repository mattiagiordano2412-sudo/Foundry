# Alpha Sandbox · Strade riconoscibili
Primo passaggio sostanziale per itinerari giocabili, sopra la build 26 e il
passaggio di dettaglio locale. Non rimpiazza tutta la mappa, il prologo o
la guida.

- **Hood:** cinque fronti con funzione e aspetto diversi, insegne a bandiera,
  espositori, bordi del campo, nuovo arredo del Giardino del Pioppo, retro
  officine, una piazzetta laterale attraversabile con due pergole, e strade con cuciture, tombini e cordoli visivi. I lampioni già
  presenti sono collegati all'orologio notturno. Lo spazio di gioco del
  campetto e le porte rimangono liberi. Quattro ingressi residenziali
  hanno portali e numeri civici diversi senza restringere il passaggio.
- **Pine Creek:** distributore con nuova zona di sosta, tre giardini delle
  baite, portale del sentiero, camminamento sulla riva e costa del lago con più strati di vegetazione,
  rocce, acqua mossa dalla luce del ciclo e appoggi. L'ingresso al parco e il percorso di pesca restano aperti. Il Ponte del Pino
  ha protezioni solide ai bordi e la vecchia segnaletica è fuori dalla carreggiata.
- **Metropoli:** ampliamento della passeggiata con panchine, terrazze aperte,
  padiglioni collegati alla passeggiata e negozi a volumetrie diverse: facciate, finestre e insegne sono modellate anche sui lati. Le balconate dei mezzanini hanno ora
  un piano incastrato e parapetti che tornano sino alla facciata. Mercato Coperto e Piazza delle
  Maree hanno rivestimenti e piantumazioni diversi dal lungomare. Nella Valle, Canal Union ha un piazzale e due pensiline, e gli studi hanno un ingresso riconoscibile. I Giardini della Marea
  creano una sosta con una bussola a rilievo, aiuole asciutte, sedute e luci,
  unita ai sentieri esistenti senza occupare la carreggiata.
- I quattro ritrovi principali hanno percorsi e gesti locali per i civili,
  conservando gli ID, le reazioni e il budget. La minimappa indica il
  luogo nuovo più vicino senza coprire i comandi.
- La nuova geometria è suddivisa in celle e i modelli ripetuti sono
  istanziati con colori per istanza e materiali condivisi per limitarne il costo. Le geometrie decorative non hanno
  collisioni in mezzo ai percorsi. Collisori piccoli sostengono i nuovi
  ingressi e edifici ove servono. Ritocchi visivi non modificano i 400 ID
  dei residenti né il modello di guida.

## Fonti e preparazione
- **KayKit City Builder Bits**, Kay Lousberg, CC0:
  [archivio ufficiale e licenza](https://github.com/KayKit-Game-Assets/KayKit-City-Builder-Bits-1.0).
  Selezione di edifici senza basamento, panchine, cestini e oggetti stradali.
- **Ultimate Stylized Nature**, Quaternius, CC0:
  [pagina del pacchetto ufficiale](https://quaternius.com/packs/ultimatestylizednature.html).
  Vegetazione, rocce e fiori. Le texture sono ridotte a 512 px e le foglie
  usano un ritaglio, non trasparenza stratificata. I modelli mantengono le
  UV del pacchetto, ricentrate per l'uso in Godot.
- Vecchi dettagli Poly Pizza e skybox Poly Haven restano accreditati in
  FOUNDRY-DISTRICT-PROPS.md e FOUNDRY-DAY-NIGHT.md.
- Il Downtown City MegaKit è stato valutato, ma non inserito: i due set usati
  davvero sono quelli qui sopra. Non è stato importato un pacchetto intero
  né è stato alterato lo stile di tutta la città.
- Blender: `tools/blender/pack_district_atlas.py` ricrea gli atlanti
  selezionando gli oggetti dai pacchetti sorgente.
