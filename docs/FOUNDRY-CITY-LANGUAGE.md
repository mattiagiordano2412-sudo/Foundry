# Linguaggio architettonico di Metropoli

Il problema non era un numero basso nel menu: si leggevano a colpo d’occhio gli stessi parallelepipedi, con finestre, tetti e insegne intercambiabili. Il pass sostituisce le sagome e gli ingressi sugli stessi lotti: non richiede una nuova mappa oppure nuove carreggiate.

| Dove | Segno della zona | Dettagli coerenti |
| --- | --- | --- |
| Civico | porticati, colonnati e cornicioni bassi, con qualche palazzo a gradoni | ingresso riparato sotto il portico, piede delle colonne, mensole e fanali a muro |
| Finanziario | piani arretrati, zoccolo scuro, vetrate più alte e piccoli attici | ingresso unico leggibile invece di una vetrina commerciale ripetuta; ferri, mensole, pannelli sul retro |
| Mercato e canale | case-bottega strette, allineate in cortina ma con altezze diverse; magazzini con tetto vero a falde | espositori del mestiere: libri e cornici, caffè, frutta, riparazioni; soglia corta, niente casse messe in strada |
| Marina | terrazze a gradoni con parapetto che torna al muro, superfici chiare e marcapiani | appoggi e fianchi dei balconi visibili anche in scorcio; alcune botteghe, non un negozio a ogni ingresso |
| Distretti di servizio | tetti a dente di sega, portoni a rullo e vetrate alte | brevi pedane di carico, tubi e prese d’aria sulla parete, non sul marciapiede |
| Collina e borgo | verande, falde, proporzioni più basse | finestre e ingressi distinti, pali della veranda con appoggio effettivo, fondamenta estese sul lato a valle |

La scelta per zona è deterministica ma non cicla nello stesso ordine su una strada. Il pass riprende 1.736 lotti: 73 portici, 44 déco, 49 uffici a gradoni, 432 gruppi di case-bottega, 177 terrazze, 369 fronti a falde del canale, 186 officine e 406 verande nel profilo mobile. Nelle attività commerciali si leggono 118 nomi e sei famiglie di vetrina, senza trasformare ogni piano terra in un negozio. I dettagli sono appoggiati o solidali al fabbricato; piccole geometrie e finestre condividono mesh già raggruppate e il rendering mobile limita finiture secondarie e numero di balconi.

Verifica: `godot --headless --path . --fixed-fps 60 --script res://tests/city_architecture_test.gd -- --island-mobile`. Confronta la firma dei nove assi originali, misura la varietà per distretto e verifica 1.931 tratti con raggi orizzontali sulla carreggiata. Non sostituisce una passeggiata su un iPhone fisico.
