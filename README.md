# UNHINGED · Isola giocabile

Premi **F5** in Godot 4.7.2 per entrare nella città ricca e raggiungere la coupé blu. Premi **E** vicino alla portiera. In auto usa **WASD** e **Spazio** per frenare. Su touch usa il joystick e i pulsanti **Sali**, **Freno** e **Scendi**. La minimappa è orientata a nord.

La build iPhone attiva il profilo grafico dell’isola a 30 FPS con rendering 3D al 76% della risoluzione. La corsa e i balzi ferali usano la locomozione rivista della beta di Foundry. Il personaggio si gira e si abbassa per salire o scendere. Aspetta la fine della transizione per riprendere i comandi.

[Densificazione, percorso e verifiche](docs/unhinged-densificazione.md) · [Mappa di partenza](docs/isola.md) · [Vista dell’isola](docs/previews/island/09-isola.png) · [Crediti della mappa](docs/crediti-isola.md)

# Pine Creek e Hood · Beta 0.6.0-beta.3

Dallo spawn di Pine Creek raggiungi le cabine, il distributore e il sentiero del lago. La strada di contea porta alla hood, con quattro isolati, la via commerciale e il campetto. Il varco verso il giardino porta al cortile dell’officina e al vicolo di ritorno. **Pausa → Vai all’arena di prova** apre l’arena con i suoi bersagli e strumenti. **Admin → Avvia / ferma ondate** attiva gli scontri progressivi di Pine Creek.

[15 veicoli guidabili, posizioni e comandi](docs/VEICOLI.md) · [Revisione, video e confronti](docs/PINE-CREEK-HOOD-REVISION.md) · [Beta precedente](docs/HOOD-BETA.md) · [Changelog](CHANGELOG.md)

Sprint ferale con continuità del salto, pulsante Pesante e combo L/H. Apri **Admin → IA e fazioni → Spawn** per generare tutti gli archetipi. [Note, misure e confronti](docs/COMBAT-OVERHAUL-2.md)

La patch **0.4.1** corregge la piega tra avambraccio e polso e allinea le lame alle traiettorie dei fendenti. [Confronto di profilo](docs/previews/alpha041/braccio-e-lame.jpg)

Sandbox 3D in terza persona per Godot 4.7.2. Include movimento analogico, salto fisico, due moveset con branching, quattro artigli retrattili e bersagli passivi con ragdoll. La corsa passa automaticamente da due a quattro appoggi. L’arena di prova si apre con tre bersagli passivi. Per provare gli NPC attivi, apri **Admin → IA e fazioni**. **Due fazioni** genera due gruppi che si affrontano autonomamente. [Revisione Alpha 0.4](docs/ALPHA-04.md) · [Guida IA](docs/ALPHA-03.md)

## Avvio

Apri `project.godot` con Godot 4.7.2 e attendi l’importazione. **F5** apre UNHINGED. Per aprire direttamente Pine Creek e Hood o l’arena, usa **F6** dalla rispettiva scena. Puoi anche raggiungere Pine Creek e Hood dal menu Pausa di UNHINGED. Esegui questi comandi dalla radice del progetto.

```sh
godot --headless --editor --path . --import
godot --path .
```

Per partire con la mappa vuota aggiungi `-- --empty` al comando di avvio.

| Azione | Desktop | Touch |
| --- | --- | --- |
| Movimento | WASD | Joystick sinistro |
| Telecamera | Mouse | Trascinamento nella zona destra libera |
| Corsa | Shift | Corsa, interruttore predefinito |
| Sprint a quattro appoggi | Tieni Shift e mantieni una corsa veloce in avanti | Attiva Corsa una volta e mantieni il joystick spinto in avanti |
| Salto | Spazio | Salto |
| Attacco | Clic sinistro | Attacco |
| Attacco pesante | Clic destro | Pesante |
| Combat Animation Lab | F2 | Admin → Laboratorio combattimento |
| Damage & Reaction Lab | F1 → IA e fazioni | Admin → IA e fazioni |
| Estrazione o retrazione | Q | Artigli |
| Admin | F1 | Admin |
| Pausa | Esc | Pulsante Ⅱ |

Avvicinati abbastanza perché mano, piede o lama raggiungano il bersaglio. Premi **Attacco** o **Pesante** durante il gesto per mettere in coda il colpo successivo. Su desktop resta disponibile anche la pressione prolungata del clic sinistro. In corsa, nello sprint e in salto i comandi selezionano gli attacchi contestuali. Lo stato degli artigli cambia al termine della transizione. In anteprima web, fai clic sulla superficie di gioco per acquisire il mouse. `touch_run_toggle` in `scripts/tuning.gd` permette di usare Corsa come pulsante da tenere premuto.

## Build mobile

Installa i template di esportazione della **stessa versione di Godot**. Il preset **Android Debug** usa il template APK standard con ABI arm64 e x86_64. Nell'editor imposta i percorsi a JDK e Android SDK in **Editor Settings → Export → Android**. Per questa build sono stati usati OpenJDK 21, Android Build Tools 35.0.1 e i template 4.7.2. Il template dichiara target SDK 36.

```sh
mkdir -p build
godot --headless --path . --export-debug "Android Debug" build/pine-creek-0.6.0-beta.1-debug.apk
apksigner verify --verbose build/pine-creek-0.6.0-beta.1-debug.apk
adb install -r build/pine-creek-0.6.0-beta.1-debug.apk
```

Per iOS apri il progetto su macOS con Xcode e i template Godot. Nel preset **iOS** configura il Team ID Apple e un bundle identifier per il team. Esporta il progetto Xcode e usa **Signing & Capabilities** per scegliere team e provisioning. Compila su un dispositivo oppure archivia da Xcode per produrre un IPA firmato. In Cloud è disponibile il preset. La build iOS richiede gli strumenti Apple e un team autorizzato.

## Sorgenti e verifiche

[Guida al combattimento Alpha 0.2](docs/COMBAT-02.md) · [Changelog](CHANGELOG.md) · [Confronto PRIMA/DOPO](docs/previews/combat-before-after.mp4)

[Revisione del profilo e del movimento 0.2.1](docs/PROFILO-021.md) · [Video di profilo PRIMA/DOPO](docs/previews/profile-before-after.mp4)

- Modelli Blender modificabili in [tools/blender/sources](tools/blender/sources). GLB usati a runtime in [assets/characters](assets/characters).
- [Architettura e animazioni](docs/ARCHITETTURA.md), [validazione e limiti](docs/VALIDAZIONE.md), [risorse e licenze](docs/RISORSE.md).
- [Revisione del movimento, misure e confronto prima/dopo](docs/MOVIMENTO.md).
- [Rendering di studio e catture di gioco](docs/previews).

```sh
godot --headless --editor --path . --import
godot --headless --path . --fixed-fps 60 --script tests/forest_town_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/sandbox_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/combat_overhaul_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/combat_soak_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/enemy_ai_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/admin_input_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/sprint_jump_test.gd -- --empty
godot --headless --path . --fixed-fps 60 --script tests/combat_soak_test.gd -- --empty --rivals
python3 tools/validation/validate_assets.py
blender -b --python-exit-code 1 --python tools/blender/check_source.py
blender -b --python-exit-code 1 --python tools/blender/check_profile_weights.py
```

Per rigenerare i modelli installa i pacchetti in `tools/blender/requirements.txt` in un ambiente Python locale. Blender usa `python3` dal PATH per il campo della mesh, oppure il percorso specificato in `ALPHA_PYTHON`. I file .blend contengono le azioni nel Dope Sheet e i binari GLB contengono le clip campionate. Sul rig modificabile, attiva la collezione **Pose controls** per mostrare i target e i poli. Le proprietà `IK_Foot_*` e `IK_Hand_*` miscelano il controllo FK con quello IK.

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r tools/blender/requirements.txt
ALPHA_PYTHON="$PWD/.venv/bin/python" blender -b --python-exit-code 1 --python tools/blender/build_character.py
python3 tools/validation/build_audio.py
blender -b --python-exit-code 1 --python tools/blender/render_review.py -- --technical
```

Dopo aver rigenerato i sorgenti base, esegui questi comandi per ricostruire le librerie Alpha 0.4.

```sh
blender -b --python-exit-code 1 --python tools/blender/build_action_library.py
blender -b --python-exit-code 1 --python tools/blender/build_action_library.py -- --player
blender -b --python-exit-code 1 --python tools/blender/build_arcade_blaster.py
blender -b --python-exit-code 1 --python tools/blender/render_icon.py
```

Per aggiornare la mesh del protagonista sul rig esistente con le sue azioni, usa questo comando.

```sh
ALPHA_PYTHON="$PWD/.venv/bin/python" blender -b --python-exit-code 1 --python tools/blender/build_action_library.py -- --player-skin
```
