# Prima missione di Duke

Il modulo e la scena di prova sono un progetto Godot 4.7.2 indipendente. La prova dà accesso alla base, all'officina e al cortile con una geometria dedicata. Il PCK della build 163 è stato caricato per verificare il vero benvenuto e l'aggancio successivo.

## Avvio e replay

```sh
godot --headless --editor --path . --import
godot --path . -- --touch
godot --headless --path . --script tests/duke_state_test.gd

for route in roof side miss; do
  profile=$(mktemp -d)
  args=()
  if [ "$route" != roof ]; then args+=("--$route"); fi
  XDG_DATA_HOME="$profile" godot --headless --path . --fixed-fps 60 \
    --script tests/duke_playthrough.gd -- --touch "${args[@]}"
done
profile=$(mktemp -d)
for flags in '--save' '--resume --side' '--done-check'; do
  read -r -a args <<< "$flags"
  XDG_DATA_HOME="$profile" godot --headless --path . --fixed-fps 60 \
    --script tests/duke_playthrough.gd -- --touch "${args[@]}"
done
```

I replay inviano pressioni e trascinamenti touch al viewport. Partono dalla base dopo il benvenuto, raccolgono la borsa usando scala e artigli oppure il passaggio a terra, poi tornano fisicamente da Duke. Il replay del salto mancato risale dal lato della strada e usa l'accesso di servizio. Riapertura a processo separato verificata dal salvataggio presso l'officina e dopo la chiusura. Dal bivio della prova, il tetto ha richiesto 446 tick (7,43 s) e la via a terra 480 tick (8,00 s), compresi i tempi di interazione del replay.

Per registrare la prova dal vivo con Godot grafico, usare un profilo vuoto e il replay del tetto con `--write-movie duke.avi --fixed-fps 30`, senza `--headless`. La prova ha comandi desktop **WASD**, **G**, **Spazio**, **Q**, **clic** e **F**. Il modulo definitivo riceve dal gioco il normale comando di missione e il risultato del contatto con gli artigli.

## Punto d'aggancio verificato nel PCK 163

Versione 0.11.5. Nel runtime autentico, `res://scenes/island/unhinged.tscn` possiede il controller `res://scripts/story/chapter_one.gd`. Dal ramo Duke, attendere `Chapter.COMPLETE == 10`, fazione `duke` salvata, fine del congedo, rilascio del comando di interazione e restituzione dei comandi normali. Solo allora rendere disponibile l'incontro facoltativo. La porta reale è a `(33.0, 3.184, 171.4)`, lato +Z. Salvare la missione nel campo `duke_first_job`; il writer della campagna deve aggiornare atomicamente quel campo prima di cambiare l'obiettivo.

```sh
cat Unhinged-163-runtime-Godot.pck.part00 Unhinged-163-runtime-Godot.pck.part01 \
  > Unhinged-163-runtime-Godot.pck
python3 tests/check_runtime163.py Unhinged-163-runtime-Godot.pck qa-duke-after-motel.gd
```

Il test accetta soltanto il PCK con SHA-256 `11a179fdc78e5d274ffeb5ec5a0c316a4d5277e10330a9f08a0d0bd1daef3262`. Ripete le 37 verifiche del kit e aggiunge 8 controlli. Parte dal ritorno al motel. Come nel kit, raggiunge il fronte della base con una posizione di prova, poi usa i comandi touch reali per il benvenuto e per camminare dopo. L'accettazione del modulo usa un writer di prova in memoria, così il salvataggio nativo e il PCK restano intatti.

## Riprendere l'integrazione

Il checkpoint 163 modifica il terreno di quattro rilievi della Hood a partire dal PCK 162 con SHA-256 `e022daf1de3b48638e49fd5fdb2137b3a187c8b1003b6d2932d0ea24e77675d5`. Quel delta non contiene i sorgenti completi di mappa e campagna. Per integrare servono la revisione o lo snapshot editabile corrispondente alla build, in particolare `scripts/story/chapter_one.gd`, `scripts/island/island.gd` e la geometria sorgente della Hood. In quel checkout collegare il campo di salvataggio, il dispatcher del comando missione e i personaggi/marker del cortile senza consumare il comando del congedo. Restano da verificare i passaggi in scala reale e le porte dell'officina. Un nodo candidato effettivamente presente nel PCK è `WorkshopBlock/07_workshop_block`, a `(38.91, 4.601, 118.7)`, circa 53 m dalla porta di Duke. La sua percorribilità come obiettivo della missione resta da collaudare.

Le prove della missione completa si riferiscono alla scena isolata. La prova sul runtime 163 verifica il punto di aggancio. Il collaudo usa input touch su Godot Linux.
