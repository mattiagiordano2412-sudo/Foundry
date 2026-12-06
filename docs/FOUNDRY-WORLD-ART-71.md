# Foundry · Passata visiva della build 71

Base integrata `234be0b` (build 70) da `codex/foundry-street-polish`. Revisione del gioco `6e7c06a` sul ramo `codex/foundry-world-art`. Da Godot si entra in mappa tramite `scenes/island/unhinged.tscn`; il punto di avvio del gioco resta il prologo.

## Passate

1. **Rilievo, luce e acqua.** L’inventario della build 70 comprende 25 distretti civili, 132 sezioni stradali e 77 percorsi pedonali registrati. Nella prima cattura aerea il fondale intermittente produceva tasselli chiari ai bordi dell’isola. La geometria sommersa resta nella collisione, con una maschera solo visiva nel materiale. La foschia regionale è più leggera; cielo e mare cambiano lungo il ciclo esistente e rispondono ancora al meteo.
2. **Superfici, volumi e luce a terra.** La prima passata lasciava prospetti troppo piatti e strade spente di sera. Le torri di Downtown ricevono smussi, fasce e alcuni arretramenti. Le chiome compatte e gli imbotti vengono da un kit Blender condiviso. Intonaco, terracotta e calcestruzzo usano un’unica texture ImageGen da 512 px con campionamento UV separato. I lampioni esistenti alimentano una texture di luce diffusa sul suolo e sulle facciate basse. Il numero di luci dinamiche del preset mobile resta quello del gioco.
3. **Continuità fra isolati.** La seconda passata lasciava vuoti fra vari fronti. Sono stati inseriti 33 volumi lungo strade esistenti di Downtown, del Mercato, dietro Marina e sul collegamento orientale di Downtown. Le soglie si adattano alla quota, la Foce ha una diramazione piantumata e due volumi ereditati sono arretrati dalla carreggiata. Al prologo resta il mattino narrativo con una foschia più bassa. A Marina i riflessi spezzati seguono più da vicino il profilo dei lampioni.

## Verifica

- Il test di architettura conta 1.707 lotti nelle otto famiglie nella mappa aggiornata. La prova della build 70 contava 1.674 lotti e due ingombri sulle strade. La prova aggiornata trova zero ingombri su 1.954 raggi. Le prime nove arterie hanno lo stesso hash.
- Il test delle celle di facciata controlla 8.954 facce geometriche. Le aperture hanno margini validi sulle facce campionate.
- Percorsi continui con i comandi e le collisioni di gioco nella Foce, in Valle, alla Marina e fra Porto, Downtown e Colline. Il tratto della Foce è stato percorso nei due sensi, dal sentiero originario alla parte nuova.
- Verificati collegamento regionale verso la città costiera, guida con la flotta esistente, spiaggia, sentiero della cascata, meteo e prologo fino alla partenza del treno. Le prove sono eseguite su Godot Linux, anche con preset mobile. Frame time, temperatura e installazione richiedono un iPhone.
- In dieci viste Linux con preset mobile la build aggiornata registra circa il 3,2–4,6% di chiamate di disegno in più. Il numero di primitive sale fino all’1,7%. Sono contatori di scena a camera fissa, raccolti con `--render-counts`.
- Le 42 coppie sono prese alla stessa ora e dalla stessa camera nelle due build, comprese le viste di guida. Per il prologo la camera usa la quota del suolo e la luce narrativa. Le due reference della chat sono state usate per valutare le passate. Il PDF ne riporta i criteri e accosta le vere catture di Godot.

## Riproduzione

```bash
godot --path . --rendering-method gl_compatibility --resolution 1050x590 \
  --script res://tools/validation/review_world_art.gd -- /tmp/foundry-art-captures
godot --headless --path . --script res://tests/world_art_route_test.gd \
  --fixed-fps 60 -- --island-mobile
```

Il pacchetto risorse `Foundry-71-6e7c06a-iOS.pck` è stato esportato dal preset iOS dopo il consolidamento dei pack e avviato con Godot Linux su prologo e mondo aperto. SHA-256 `425e1b1a75b7737c533f0474f91c8feb907fb440dfb3c60088dc3245bb74aa95`. GitHub ha arrestato [il job per l’IPA](https://github.com/mattiagiordano2412-sudo/Foundry/actions/runs/47630658423) prima di assegnare il runner macOS per fatturazione o limite di spesa. Per riprendere la consegna dell’IPA non firmata usare il workflow `ios.yml` sul ramo e verificare lo SHA del run.

## Prossimo punto visivo

La Marina interna e la connessione fra i quartieri hanno ancora vuoti visibili dall’alto. Il cielo notturno è più vicino alla palette richiesta, ma in acqua e sulle strade il ritmo delle luci è meno continuo della reference. A quota strada restano essenziali i retro degli isolati, i piazzali di Porto e Deposito, l’Aerodromo, gli accessi verdi della Valle e il contorno ferroviario. Il checkpoint da cui riprendere è la prova della baia al crepuscolo e il percorso dal lungomare al secondo filare di isolati della Marina.
