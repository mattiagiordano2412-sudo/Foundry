# Prima missione di Duke

Il modulo e la scena di prova sono un progetto Godot 4.7.2 indipendente. La geometria e i personaggi della prova rappresentano il percorso. Il runtime 163 resta la fonte per confermare porte, quote, collisioni e interazione della campagna.

## Checkpoint giocabile

```sh
godot --headless --editor --path . --import
godot --path . -- --touch
profile=$(mktemp -d)
XDG_DATA_HOME="$profile" godot --headless --path . --fixed-fps 60 \
  --script tests/duke_playthrough.gd -- --touch
```

Il primo giro touch supera accettazione volontaria, apertura delle battute, scala, salto, artigli, ritiro e consegna a Duke. Restano da provare il salto mancato, il riavvio a processo separato e il funzionamento degli agganci sul PCK 163.

## Punto d'aggancio fornito nel kit della 163

Versione 0.11.5. Il kit indica `res://scenes/island/unhinged.tscn` e `res://scripts/story/chapter_one.gd`. Dopo il benvenuto, attendere `Chapter.COMPLETE == 10`, fazione `duke` salvata, fine del congedo, rilascio del comando di interazione e restituzione dei comandi normali. Solo allora rendere disponibile l'incontro facoltativo. La porta indicata dal kit è a `(33.0, 3.184, 171.4)`, lato +Z. Il salvataggio della missione appartiene a `duke_first_job`.

Nella prova il comando è il pulsante **Azione**, oppure **G**. Il modulo riceve dal gioco il normale comando di missione e il risultato del contatto con gli artigli. Per il collegamento al sorgente manca il progetto completo da cui derivano il controller del capitolo, il dispatcher mondo/HUD e i dati editabili della Hood nella 163. L'overlay differenziale fornito riguarda i rilievi della Hood.
