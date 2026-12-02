# Changelog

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
