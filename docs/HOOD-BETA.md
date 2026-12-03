# Pine Creek e Hood · Beta 0.6.0-beta.2

Apri `project.godot` in Godot 4.7.2, attendi l’importazione e premi **F5**. Dallo spawn di Pine Creek, segui la strada di contea verso il cartello **Hood / Campo basket**. Il raccordo curva a ovest, attraverso il bosco, fino alla via del minimarket. Entra al campetto dal varco verde sul lato della strada. Per tornare, esci dallo stesso varco, raggiungi il secondo attraversamento e passa dietro i negozi nel vicolo. Il vicolo sbuca vicino all’ingresso del quartiere.

La mappa di riferimento colloca la hood a sud-ovest e Pine Creek a sud-est. In questa beta si percorrono i due isolati, la strada di collegamento e Pine Creek. Le uscite verso città ricca, porto e resto dell’isola sono chiuse. Gli edifici sono visitabili dall’esterno.

[Via del Campo in gioco](previews/hood/01-via-del-campo.png) · [Campetto in gioco](previews/hood/02-campetto.png)

## Scene e sorgenti

- `scenes/hood/pine_creek_hood.tscn` è la scena di avvio giocabile. Eredita Pine Creek dal ramo `pine-creek-ios`, commit `35721f6`. L’uscita aperta e la luce più limpida appartengono alla variante a due zone. Gli abitanti e le ondate preesistenti restano a Pine Creek.
- `scenes/hood/hood.tscn` è il quartiere riutilizzabile. Il marker `PineCreekConnection` indica il punto di raccordo, a quota zero con asse stradale locale `-Z` e carreggiata di 7,28 m all’ingresso.
- `tools/blender/sources/hood.blend` contiene il quartiere in metri, con parti modificabili, smussi e texture incorporate. L’atlante ImageGen è in `tools/blender/sources/hood_texture_atlas.png`.
- I cinque GLB in `assets/environment/hood/` contengono strada, isolati, campo, vicolo e bordi. Per riesportarli dalla radice usa `blender -b --python tools/blender/build_hood.py`. Il generatore ricostruisce il kit da codice e dall’atlante. Per modifiche manuali al `.blend`, esporta da Blender mantenendo le origini e i suffissi Godot delle collisioni.

## Verifica

Il percorso in Godot ha coperto circa 286 m con il controller originale, dal punto di partenza di Pine Creek fino al campetto e ritorno passando per il vicolo. Il controllo verifica la salita sul marciapiede, il passaggio al varco e le collisioni di recinzione, auto, facciata e chiusura della strada. Il personaggio usa la capsula esistente da 1,69 m. Le porte misurano circa 2,10 m, le auto circa 4 m e il cordolo sale di 12 cm con raccordo camminabile.

```sh
godot --headless --editor --path . --import
godot --headless --path . --fixed-fps 60 --script tests/hood_route_test.gd -- --empty
godot --path . --disable-render-loop --fixed-fps 60 --resolution 1280x720 --script tests/hood_route_test.gd -- --capture --empty --output=/tmp/hood-captures
```
