# Graybox delle Vele

Prototipo isolato dal runtime. Base editor `b79624c3c153c9c6f281ca28889fe5bb3e075b3d`. Riferimento iOS definitivo `a399d77bdb74729c29958927d4dcf4871a56118b`, consultato come sorgenti. Primo checkpoint `cb0bbc6`. La scena usa geometria di prova e i componenti dell'editor. Il porto, il riscontro, i contatti e il tempo di 36 secondi rimangono provvisori.

## Avvio

Dalla radice del progetto, dopo l'import Godot, lanciare direttamente la scena.

```sh
godot --path . res://scenes/prototypes/chapter_two_sandbox.tscn
godot --path . res://scenes/prototypes/chapter_two_sandbox.tscn -- --duke
```

WASD e mouse per muoversi e guardare, Shift per correre, Spazio per saltare e G per interagire. Aggiungere `--touch` agli argomenti della scena per il layout touch. Swan sblocca il varco dalla postazione frontale. Duke sale al pannello rialzato, apre la propria uscita e scende sul piazzale. Il varco centrale si abbassa al ritiro esplicito. La via dorata gira attorno al muro a terra. La via blu sale alla passerella e offre un salto breve o un ripiano di recupero. Entrambe arrivano alla stessa consegna, che si conferma con G o il pulsante missione.

Quando il tempo finisce, il varco si riapre e la cassa torna al punto «RITIRO / RIPROVA». Il giocatore torna lì con i comandi ancora attivi. Una pressione esplicita fa partire un nuovo tentativo. Esc o il pulsante pausa congelano il timer. La scena usa una macchina a stati in memoria e non è collegata al caricamento della campagna.

## Replay di verifica

```sh
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --path . --fixed-fps 60 --script tests/chapter_two_sandbox_test.gd -- --touch --swan --timeout
godot --headless --path . --fixed-fps 60 --script tests/chapter_two_sandbox_test.gd -- --touch --duke --upper
godot --headless --path . --fixed-fps 60 --script tests/chapter_two_sandbox_test.gd -- --touch --duke --upper --later-jump
godot --headless --path . --fixed-fps 60 --script tests/chapter_two_sandbox_test.gd -- --touch --duke --upper --use-shelf
```

Il replay usa eventi touch nativi, senza riposizionare il personaggio. Controlla la collisione del varco, la posa chiusa, la ripresa dopo la scadenza, i due stacchi e il ripiano senza salto, e la conferma al traguardo. Il confronto del profilo controlla esistenza e byte del file alla fine. Le prove sono state eseguite sia in directory vuote sia con una copia sentinella isolata. La main scene del progetto resta lo story boot. Il profilo touch Linux non è una prova su iPhone. Prima di scegliere la geometria di produzione restano da verificare gli spazi e l'accessibilità nel porto del PCK 131 e da approvare la motivazione diegetica della chiusura del varco.

## Incroci e misure

`--swan` e `--duke` selezionano solo l'ingresso. Nel replay `--upper` decide dove dirigere il joystick dopo il ritiro. Senza il flag il replay sterza verso il percorso a terra. La scena lascia entrambe le vie aperte a entrambi gli ingressi.

```sh
godot --headless --path . --fixed-fps 60 --script tests/chapter_two_sandbox_test.gd -- --touch --swan --upper --walk-only
godot --headless --path . --fixed-fps 60 --script tests/chapter_two_sandbox_test.gd -- --touch --duke --walk-only
godot --headless --path . --fixed-fps 60 --script tests/chapter_two_sandbox_test.gd -- --touch --duke --pause-during-shutter
```

| Ingresso → deviazione | Tempo attivo | Margine nel laboratorio |
| --- | ---: | ---: |
| Swan → passerella, sul ripiano a passo di camminata | 18,25 s | 17,75 s |
| Duke → via a terra, a passo di camminata | 15,05 s | 20,95 s |

Entrambi i tempi includono il primo tentativo nella direzione del varco chiuso, il ritorno verso l'imboccatura e la conferma touch al traguardo. Il timer esclude i 90 tick di pausa. Provata anche la pausa mentre la serranda scende. In quel caso si fermano movimento del giocatore, tempo residuo e serranda.

Sulla 131 esiste già l'incarico del Retificio. I due tragitti verso le Vele dove il joystick si è incastrato sono segnalazioni sulla mappa reale, fuori da questa riproduzione. Un raggio sulla mezzeria può passare anche quando la capsula del giocatore urta un bordo o non ha spazio per girare. Il collaudo futuro deve attraversare i tratti con joystick reale, provare gli accessi dai lati e verificare chi gestisce brief e comando missione quando l'incarico esistente è attivo. I 36 secondi e i margini misurati valgono solo per la graybox. [Incarico al porto nella 131](https://github.com/mattiagiordano2412-sudo/Foundry/blob/a399d77bdb74729c29958927d4dcf4871a56118b/release/ios131-overlay/scripts/island/island.gd#L202-L233)
