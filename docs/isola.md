# Prima mappa giocabile di UNHINGED

La scena principale apre ora la [regione v5](unhinged-v5.md). I percorsi di questa scheda descrivono l’isola compatta, disponibile con il parametro `--island-legacy`.

Apri [la scena dell’isola](../scenes/island/unhinged.tscn) in Godot 4.7.2. Dalla radice del progetto puoi avviarla con:

```bash
godot --headless --editor --path . --import
godot --path . -- --island-legacy
```

Dallo spawn accanto al marciapiede della città ricca, avvicinati alla portiera della coupé blu e premi **E**. Guida verso nord fino al raccordo del lido. Da lì il circuito costiero collega porto, spiaggia, margine della foresta, Piccola Città e quartiere sud-ovest. Il raccordo interno attraversa il centro dell’isola, costeggia l’aerodromo e raggiunge la strada del Deposito Sud. I cartelli e la minimappa indicano le diramazioni.

| Zona | Cosa cercare | Catture in Godot |
| --- | --- | --- |
| Porto | Gru arancione, carico su più livelli, magazzini e piazzale sul molo | [Banchina](previews/island/01-porto.png), [nave](previews/island/01b-nave.png) |
| Foresta | Sentiero del Pino, ponte di legno, cascata e salita al belvedere | [Ponte e cascata](previews/island/02-foresta.png) |
| Città ricca | Piazzale della fontana, banca, torri vetrate e marciapiedi | [Piazza delle Maree](previews/island/03-citta-ricca.png) |
| Città povera | Officine in mattone, furgone, cortile di carico e campetto | [Officine](previews/island/04-officine.png) |
| Spiagge | Passeggiata del lido, scale, ombrelloni e promontorio del faro | [Discesa al lido](previews/island/05-spiaggia.png), [passeggiata](previews/island/05b-passeggiata.png) |
| Base militare | Hangar, torre di controllo, piazzale e radar | [Aerodromo](previews/island/06-aerodromo.png) |
| Base criminale | Capannoni, piazzale, recinzioni e deposito | [Deposito Sud](previews/island/07-deposito-sud.png) |
| Piccola Città | Distributore, case basse, campanile e campi | [Distributore](previews/island/08-piccola-citta.png), [campanile](previews/island/08b-campanile.png) |

[Revisione e confronto con le reference](confronto-isola.md) · [Vista geografica, nord in alto](previews/island/09-isola.png) · [Avvio con HUD e minimappa](previews/island/10-avvio.png)

## Verifica ripetibile

```bash
godot --headless --path . --fixed-fps 60 --script tests/unhinged_map_test.gd
godot --headless --path . --fixed-fps 60 --script tests/drivable_fleet_test.gd
```

Il primo test entra nella coupé tramite il comando veicolo, percorre il circuito costiero e le diramazioni interne fino a Piccola Città, frena e scende. Verifica anche il raccordo del porto nei due sensi usando il furgone esistente. Usa poi il personaggio per salire e scendere la scala, attraversare il ponte e verificare il marciapiede. Il secondo test verifica i controlli touch per la flotta nella mappa precedente. Le catture usano il renderer Compatibility, a circa 1,7 m dal suolo, con una vista aggiuntiva dall’alto.

Le posizioni di motel e tracciato ferroviario sono provvisorie. La proprietà narrativa dell’aerodromo resta aperta. La mappa è dedicata agli esterni. Gli hangar e i portoni di carico visibili includono spazi di servizio. La navigazione dei pedoni IA sull’intera isola e le prestazioni su dispositivi mobili restano da verificare.
