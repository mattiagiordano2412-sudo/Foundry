# Alpha 0.2.1 · Profilo e fluidità

La superficie del braccio si univa al fianco al di sotto del gomito. Durante un diretto o un fendente alcune facce del busto seguivano l'avambraccio. La nuova mesh raccorda il braccio nella zona della spalla. I pesi assegnano il busto, le braccia e le gambe a zone distinte e sfumano nella parte effettiva di ogni articolazione. I file Blender e GLB mantengono le 88 clip del protagonista, le 18 dei bersagli e i punti di ancoraggio delle quattro lame.

## Esame del profilo

Nel test Blender, il modificatore usa la deformazione lineare dei modelli GLB in gioco. Per ciascuna clip, fino a undici pose distribuite lungo l'azione misurano il rapporto fra la lunghezza deformata e quella di riposo degli spigoli in due zone. La tabella riporta il massimo del 99º percentile fra le pose campionate. Un valore di 1× corrisponde alla lunghezza di riposo.

| Clip | Fianco 0.2 | Fianco 0.2.1 | Bacino 0.2 | Bacino 0.2.1 |
| --- | ---: | ---: | ---: | ---: |
| Diretto destro | 5,64× | 3,53× | 4,89× | 1,55× |
| Pesante con artigli | 6,97× | 3,17× | 5,88× | 1,66× |
| Attacco in corsa con artigli | 6,41× | 3,03× | 5,33× | 1,70× |
| Ciclo di corsa | 3,15× | 1,83× | 2,68× | 1,91× |
| Atterraggio duro | 4,45× | 1,98× | 3,79× | 2,01× |

Nella fascia di riposo esaminata, il peso massimo dell'arto superiore sul fianco passa da 0,984 a 0. Le mesh rimangono continue e chiuse con quattro influenze massime per vertice. Il budget risultante è entro 15.000 triangoli per il protagonista e 8.000 per il bersaglio. La piega sotto il braccio resta visibile quando la spalla e il busto ruotano molto. Il video usa le stesse angolazioni e la stessa illuminazione di studio sui due asset. Le riprese di studio mostrano le clip in place.

[Video affiancato](previews/profile-before-after.mp4) · [Fotogrammi di controllo](previews/profile-before-after.jpg)

## Verifica in gioco

**F2** apre il Combat Animation Lab su desktop. Su touch, apri **Admin → Laboratorio combattimento**. Prova **Lato SX** o **Lato DX**, scegli `unarmed_cross_right` o `claw_heavy_attack` e riproduci a 0,25×. Torna nella sandbox e prova Artigli e movimento insieme, poi prova un colpo a vuoto seguito da un passo e un salto in corsa.

```sh
blender -b --python-exit-code 1 --python tools/blender/check_profile_weights.py
godot --headless --path . --fixed-fps 60 --script tests/sandbox_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/combat_overhaul_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tools/validation/check_contact_grid.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/combat_soak_test.gd -- --empty
```

Il test prolungato genera sequenze ripetibili di input, pause e rallentamenti, con gruppi tra 12 e 36 bersagli. Per ripetere una prova specifica, usa `--soak-seed=4217` e `--soak-frames=12000` dopo il separatore `--`. La prova Web usa Chromium con touch emulato. La prova dei comandi e delle prestazioni su uno smartphone reale è ancora da effettuare.

Per registrare i fotogrammi a finestra attiva:

```sh
godot --path . --resolution 960x540 --fixed-fps 60 --script tools/validation/review_profile.gd -- --empty --capture --sequences --capture=/tmp/alpha-profile-review
```
