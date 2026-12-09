# Audit del checkpoint dopo la rapina

Base `d6072fd1eeb8fca2dadb6f9e17a710b2834d5935`. Ramo `codex/chapter-one-release-audit`. Audit del checkout Godot, con il Mercato del Ponte installato. Il PCK 130 non è stato usato.

## Riproduzione

Il replay parte da un profilo isolato già al checkpoint `ROBBERY`. Imposta la posizione di prova all'ingresso e poi vicino al bancone, come nel test dell'incontro. L'avvio e tutte le pressioni del QTE passano dal normale tasto **G**. Il caso `--cut-now` termina soltanto il proprio processo Godot con SIGKILL durante il segnale di risoluzione. Non usare un profilo di gioco reale.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
godot --headless --path . --fixed-fps 60 --script tests/chapter_one_robbery_power_cut_audit.gd -- --empty --island-mobile --cut-now
# Uscita attesa su Linux: 137. Tenere la stessa directory per il riavvio.
godot --headless --path . --fixed-fps 60 --script tests/chapter_one_robbery_power_cut_audit.gd -- --empty --island-mobile --readback
```

Per il controllo, ripetere su una nuova directory senza `--cut-now`. L'opzione `--abandon` usa il reset ordinario durante la presa e controlla che la fase salvata resti `ROBBERY`.

## Prima evidenza

Sul normale replay del QTE il segnale di successo arriva mentre il file contiene ancora `ROBBERY`. Il primo ciclo successivo scrive `RETURN`.

```text
RESOLVED venue=MarketShopRobbery lethal=false shop=RESOLVED disk=ROBBERY
NEXT_TICK disk=RETURN
```

L'audit riproduce quel confine. La conferma è in RAM mentre il checkpoint precedente è ancora l'unico disponibile su disco.

## Correzione minima da valutare

Salvare `RETURN` dalla risoluzione effettiva dell'incontro di storia. Lasciare l'indicazione per il motel e l'arrivo della polizia al passaggio successivo come effetti di presentazione. Mantenere il filtro per la prova admin e il tentativo di salvataggio in caso di errore di scrittura. Il segnale che conferma l'esito non dovrebbe lasciare il progresso giocato in attesa del prossimo tick.

## Prove da ripetere sulla 130

- Da Pine Fuel, chiudere il gioco subito dopo l'ultimo tocco del QTE e riaprire. Dopo la correzione, attendersi l'obiettivo di ritorno al motel. Ripetere dopo avere lasciato passare un tick e, separatamente, dopo aver annullato la presa.
- Per Rod e Duke, chiudere alla conferma touch e prima di partire per la base. Riaprire e verificare fazione, comandi e indicazione per la porta reale, senza rivedere il prologo. Un successivo arrivo deve completarsi una sola volta.
- Caricare una copia di un profilo precedente al capitolo con il prologo già sbloccato e senza sezione `chapter_one`. Verificare che dalla banchina si possa raggiungere il primo checkpoint mantenendo lo sblocco.
