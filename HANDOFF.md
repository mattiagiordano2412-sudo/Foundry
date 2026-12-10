# I nomi del quartiere

## Base e riproduzione

- Sorgente iniziale del capitolo preso da `Unhinged-164-Kit-Codex-v2.zip` al commit `526869b`. Il ramo privato è `codex/duke-story-164`.
- Godot 4.7.2. Gioco originale 0.11.6, PCK 164 con SHA-256 `bc24f17a1ff8f392672db18d57ce8e901e85ae9a9fa95698ffb6f4060b7820cb`.
- La prima scena nuova si anima dopo che il giocatore preme Parla a conclusione del benvenuto originale. Il modulo lascia montati la Hood, il giocatore, i comandi e l’HUD della 164.
- Copiare il PCK 164 verificato alla radice come `Unhinged-164.pck`. Per recuperarlo senza il workspace, prendere le due parti del PCK 163 dal Drive di progetto, concatenarle e usare la copia del kit al commit `526869b`. Le parti originali sono sul Drive del progetto. [Parte 00](https://drive.google.com/file/d/1HJeSclxbUqQRejz2_88nKU8GEuLvADlt/view) · [Parte 01](https://drive.google.com/file/d/1HD_nr2waLRCJRaDQ3S30gUeb8KAh9wxd/view) La ricostruzione richiede gli script originali di quel commit.
- Il launcher del candidato è Godot con `--main-pack`. Il repack aggiorna esclusivamente gli script Duke. I file grandi restano nel PCK di partenza.

```bash
base_kit=$(mktemp -d)
git archive 526869b | tar -x -C "$base_kit"
python3 "$base_kit/ricostruisci.py" /percorso/Unhinged-163-runtime-Godot.pck
cp "$base_kit/Unhinged-164.pck" Unhinged-164.pck
python3 repack.py /percorso/Duke-Candidato.pck
godot --main-pack /percorso/Duke-Candidato.pck -- --island-mobile
bash qa.sh /percorso/Duke-Candidato.pck roof
bash qa.sh /percorso/Duke-Candidato.pck miss
bash qa.sh /percorso/Duke-Candidato.pck jam-reload
bash qa.sh /percorso/Duke-Candidato.pck reload
bash qa.sh /percorso/Duke-Candidato.pck life
```

## Regia

| Scena | Cosa deve capire il giocatore | Inquadratura e ritorno al controllo |
| --- | --- | --- |
| Il registro | La borsa contiene nomi e indirizzi di persone del quartiere. Duke si fida abbastanza da affidarla al protagonista. | Campo medio al portone. Duke indica la posta in gioco ed Eli conosce le due vie. Il GPS compare al termine dell’ultima battuta. |
| La saracinesca | Dopo l’approccio dall’alto o a terra, la saracinesca cade e blocca la borsa. | La camera di gioco resta attiva. Si sente il colpo del pannello. Dopo la radio di Eli si cerca il fermo giallo, lo si solleva e si torna alla borsa. |
| Sotto protezione | Duke si espone per mandare via la Task Force. | Il giocatore deve raggiungere l’interno. Campo laterale sul portone e sulla Jeep. Duke prende il posto sulla soglia, parla col pattugliatore e lo fa allontanare. Si torna al controllo dentro la base. |
| La foto | Il protagonista sceglie di affidare la foto a Duke. Eli chiede informazioni prima di dare una risposta. | Inquadratura ravvicinata e foto del gioco originale. Il giocatore ripone il registro, sente un frammento di telefonata, poi può ascoltare la risposta su Joanne e tornare al gioco libero. |

## Candidato e registrazione

Il candidato finale ha SHA-256 `e7920c3a464891a092f733868789bf4db1de031346880d41ae22f47fea4bd824`. Le riprese di apertura, officina e foto usano il candidato precedente al pianerottolo. Il confronto con la Task Force è stato ripreso di nuovo con l’inquadratura finale. Una registrazione in Godot grafico parte dal checkpoint reale del benvenuto in un profilo isolato con input touch. Il flag di registrazione abilita la cattura delle nuove scene e del gameplay al cortile. Per ricatturarle, usare un display grafico con Godot 4.7.2.

```bash
profile=$(mktemp -d)
XDG_DATA_HOME="$profile/data" XDG_CACHE_HOME="$profile/cache" XDG_CONFIG_HOME="$profile/config" \
  godot --disable-render-loop --disable-vsync --audio-driver Dummy --fixed-fps 12 \
  --rendering-method gl_compatibility --resolution 854x480 --write-movie "$PWD/Duke-scene.avi" \
  --main-pack /percorso/Duke-Candidato.pck --script "$PWD/tests/playthrough.gd" \
  -- --island-mobile --roof --record-scenes
```

Il montaggio da Godot dura 1 minuto e 25,5 secondi, a velocità normale, con sottotitoli e audio di gioco. Le riprese partono dalla base. Il video intervalla gli estratti per passare tra i luoghi già percorsi con l’input touch.

| Tempo | Contenuto controllato |
| --- | --- |
| 00:00 | Il registro e l’ingresso di Eli |
| 00:22 | Discesa al cortile, saracinesca e fermo |
| 00:33 | Consegna e invito a mettersi al riparo |
| 00:41 | Ripresa rifatta della pattuglia con Duke visibile sulla soglia |
| 01:03 | Foto, telefonata e conseguenza finale |

Per ripetere la sconfitta dopo la raccolta in un profilo isolato usare `godot --headless --fixed-fps 60 --main-pack /percorso/Duke-Candidato.pck --script "$PWD/tests/retry.gd" -- --island-mobile`.

## Stato

- Sul PCK finale ho completato il giro touch dal tetto e il ritorno fino al gioco libero. Ho verificato la sconfitta dopo la raccolta, il ritorno dei comandi, il GPS e il ripristino di un solo Duke. Un salvataggio dei Servizi mantiene la navigazione originale.
- Sui candidati precedenti alla correzione della camera e della sconfitta ho completato il passaggio a terra, il recupero dopo il salto mancato, la pausa, le riaperture con la saracinesca bloccata e dopo aver raccolto la borsa. Ho riaperto anche dopo il completamento.
- Durante la prima revisione è comparso il livello verde ausiliario del protagonista. La camera nuova usa la maschera nativa di visibilità. La ripresa sullo stesso portone mostra il personaggio normale.
- Le prove usano Godot Linux e input touch sintetizzati. Il collaudo su iPhone è ancora da fare.

- Una prova grafica a 60 Hz ha rilevato un arresto sul labbro della copertura. Il candidato aggiornato collega rampa e tetto con un pianerottolo a quota 7,94 m.

- La prima inquadratura della pattuglia faceva vedere la Jeep e l’agente mentre il pilastro copriva Duke. Il secondo campo copre il dialogo tra i due sulla soglia. Il test di sconfitta aveva rilevato che il respawn nativo rimuove il contatto. Il modulo lo ripristina dalla stessa funzione nativa appena tornano i comandi e conserva il registro già raccolto.
