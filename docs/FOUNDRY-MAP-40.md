# Build 40 · Dalla Marina alle Colline

Questa build integra due lavori sulla stessa isola: Marina e la ricostruzione dell'ovest fatta da Codex sul ramo dedicato. Il Lido di build 39 resta presente. Non è una dichiarazione che la mappa sia pronta o che il gioco raggiunga il livello visivo usato come riferimento.

## Marina
- Strade e luoghi che prima si vedevano isolati vengono uniti da tre percorsi pedonali continui: Marina interna → mercato coperto → riva, variante nel giardino e ritorno verso l'accesso al Marina Club. In tutto sono circa 595 m di traccia, non nuove strade carrabili. Quattro passaggi dipinti sui raccordi sfruttano il suolo esistente senza bloccare gli automobilisti.
- I fronti verdi e bassi delimitano le nuove piazze e inquadrano il percorso verso il mare. Dal viale si passa dalle attività di quartiere alle botteghe di lavoro e alle rimesse basse. Il mercato è attraversabile con il personaggio normale; il campo esistente rimane libero.
- Il Mercato delle Reti, il Giardino della Darsena e la Terrazza delle Barche sono siti aggiuntivi per gli abitanti. Non rimpiazzano i vecchi siti e non alzano il limite mobile della popolazione.
- La fusione con l'ovest ha spostato alcuni lotti procedurali al di fuori della zona d'intervento, inclusi due muri a Marina rilevati con il controller; ora il percorso aggira entrambi. Riancorati i lotti in conflitto con i fronti esistenti, e il palmo che attraversava il mercato è stato spostato sul margine.
- Al Lido l'asse rimane guidabile nei due sensi, e il fondale alto è conservato cercando spazio accettabile vicino ai lotti originali, senza sovrapporsi a percorsi o carreggiata.

## Ovest
- Ramo di origine di Codex: `codex/foundry-west-rebuild`, a `448ef0f`. La [verifica dettagliata dell'ovest](foundry-west-review.md) spiega tracciati, nuclei e localizzazione delle nuove soglie.
- Arrivo lato pubblico al Porto, Galleria del Mercato, passeggiata e case sulle nuove terrazze delle Colline. Due itinerari carrabili e un percorso a piedi uniscono i tre quartieri; 44 fronti sulle strade quotidiane oltre ai nuclei centrali.
- I sei modelli del treno ripristinati da Codex corrispondono byte per byte agli asset locali che già entravano nelle IPA. Conservati nella fusione anche sul repository, senza cambiare la logica della scena introduttiva.

## Limiti aperti
Nessun test fisico su iPhone. I replay verificano i percorsi predisposti, non ogni strada né la resa finale. Le viste brevi a pari camera mostrano vere mesh e istanze di Godot in un renderer offline, non il gioco sullo schermo del telefono. Molti retri e intere vie di raccordo hanno ancora vuoti, e alcuni piazzali del Porto e della periferia rimangono molto più semplici dei riferimenti. Il prossimo passaggio deve riprogettare un altro collegamento ordinario, non infittire di oggetti i luoghi già rivisti.
