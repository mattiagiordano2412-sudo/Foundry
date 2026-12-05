# Direzione visiva e mondo

- Un’unica mappa giocabile. Metropoli, Pine Creek e Hood non vanno reinserite come mappe separate. Conservarne i collegamenti, un solo orologio, la minimappa e la continuità di guida e di popolazione.
- Linguaggio cartoon 3D e forme leggibili ispirate a Gang Beasts. Il riferimento a GTA è per densità, vita dei quartieri, regia e leggibilità del mondo; non significa copiare asset, marchi, palazzi o layout.
- Pine Creek è un paese forestale: legno, baite, sentieri, lago, stazione di servizio, vegetazione coerente. Hood è un quartiere popolare vissuto, non una caricatura del degrado: campetto, piazzetta, botteghe, cortili e officine. In Metropoli, distinguere centro civico, mercato, zona finanziaria, Marina, Porto e servizi attraverso sagome, materiali, insegne, spazi pubblici e stili d’uso.
- La diversità dei palazzi deve vedersi **a livello strada**: sagoma, infissi, ritmo, colori e materiali. Non contare come diversità una semplice variazione del tetto o del numero di vetrine. Evitare finestre troncate, elementi sospesi, balconi fuori sede, riparazioni o oggetti che sbordano in strada. Gli elementi a terra devono sembrare usati e avere un perché.
- I dettagli minuti vanno su terreno, marciapiedi e sentieri, con micro-materiali diversi e pochi elementi ben posizionati. Non riempire ogni piazza con lo stesso kit.
- Nella radura del prologo: tronchi lunghi in controluce, raggi caldi, foschia, terra coperta da aghi, felci e legno caduto. Questa è la barra qualitativa, non un filtro da estendere ovunque.
- Preferenza del giocatore: texture generate con ImageGen, guidate da UV e reference, poi validazione in Blender e Godot. Per nuovi modelli, reference prima, sorgente editabile quando possibile, esportazione GLB, licenze chiare e senza marchi.
- NPC: vestiti e comportamenti credibili per contesto, più isolati attivi e reazioni alle azioni. Uso del marciapiede e non semplice folla in un punto. Mantieni i 400 residenti persistenti e il limite mobile finché non c’è un test prestazionale che giustifica di cambiarlo.
- Flotta attuale: quattordici auto e una moto. Varianti di colore coerenti con il luogo; guida distinta per accelerazione, frenata, grip, sterzo e sospensioni. Non moltiplicare lo stesso modello solo con colori diversi.

- Meteo dinamico: fronti graduali, microclimi, neve in quota quando scende la temperatura, suolo che si bagna e asciuga col tempo. Il prologo conserva l’alba e la regia volute separatamente. [Sistema meteo](../FOUNDRY-WEATHER.md).
