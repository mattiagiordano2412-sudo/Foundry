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

## Stato

- Il primo candidato ha completato il giro del tetto con touch dalla base, incluso il ritorno, la copertura, la foto e la notizia su Joanne.
- Il candidato successivo è passato dal salto mancato e dalla riapertura con la saracinesca bloccata. La versione in collaudo ha una nuova inquadratura d’apertura e una posizione di ripresa lontana dal pannello.
- Il ramo Servizi rimane quello originale. Il nuovo capitolo va ancora verificato contro un salvataggio Swan e su iPhone.
