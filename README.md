# La borsa dell’officina

Prima missione di Duke, caricata come estensione della mappa originale di Unhinged 0.11.5 (build 163). Richiede Godot 4.7.2 e il PCK integrale verificato dal kit Workbench. Il PCK rimane separato dal codice. Il launcher apre la scena originale e aggiunge l’incarico al vero personaggio di Duke dopo il benvenuto. Si cammina liberamente fino al comando Parla. Il tasto del gioco su desktop è G.

Il test del kit parte dal salvataggio pre-benvenuto. Un giocatore che usa il launcher deve raggiungere il ramo Duke perché l’incarico diventi disponibile. Usa un profilo di gioco di lavoro per le prove personali.

```sh
python3 preflight/preflight.py /percorso/Unhinged-163-runtime-Godot.pck
./run.sh /percorso/Unhinged-163-runtime-Godot.pck
./test.sh /percorso/Unhinged-163-runtime-Godot.pck
```

Per ripetere lo screenshot dalla base, usa lo script di cattura nel kit locale con un profilo XDG distinto e un display grafico. La cattura viene effettuata dal viewport originale dopo il benvenuto. Su software Mesa si può aggiungere `--rendering-method gl_compatibility`.

```sh
profile=$(mktemp -d)
DUKE_CAPTURE="$PWD/Hood-163-base-Duke.png" XDG_DATA_HOME="$profile/data" \
  XDG_CACHE_HOME="$profile/cache" XDG_CONFIG_HOME="$profile/config" \
  godot --disable-render-loop --fixed-fps 60 --resolution 1280x720 \
  --main-pack /percorso/Unhinged-163-runtime-Godot.pck \
  --script "$PWD/preflight/capture.gd" -- --island-mobile --empty
```

## Integrazione e collaudo

- L'officina è il nodo `07_workshop_block` a `(38.91, 4.601, 118.7)`. La rampa di servizio porta sul tetto. Da lì il giocatore può scendere nel cortile o usare la seconda rampa. Il percorso a terra entra dal lato ovest dell’officina. Il giocatore torna alla stessa base attraverso la Hood.
- L'interazione usa il comando missione nativo e la sua area touch. La scena usa camera, personaggio, joystick e HUD presenti nel PCK.
- I passaggi della missione vengono scritti in `user://duke_first_job.cfg` con sostituzione atomica. L’accettazione salva un checkpoint vicino a Duke. Dopo la raccolta, il checkpoint riparte dal cortile con l’obiettivo di rientro. Il gioco continua a gestire il salvataggio della campagna.
- I test della missione pilotano i comandi touch esistenti. Dopo il benvenuto attraversano fisicamente la stessa mappa e ritornano al contatto senza salti di posizione. Una prova aggiuntiva sbaglia il salto dalla rampa e recupera la borsa passando da terra.

Dal bivio vicino alla rampa, la prova touch ha impiegato circa 13,4 secondi di simulazione scendendo dal tetto e 17,2 secondi sul percorso a terra. La simulazione usa l’input touch della 163 in Godot su Linux.
