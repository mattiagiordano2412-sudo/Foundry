# Cast parlante del capitolo 1

Base editor `d6072fd1eeb8fca2dadb6f9e17a710b2834d5935`. Ramo `codex/chapter-one-speaking-cast`. Checkpoint iniziale `d3f2b4a`.

| Personaggio | ID riservato | Profilo Civilian |
| --- | --- | --- |
| Rod Swan | 12016 | 1,79 m, figura snella, riga grigia, montatura tonda e completo blu con cravatta |
| Duke James Jr. | 12017 | 1,62 m, spalle più larghe, ricci corti, giacca verde e sciarpa tabacco |
| Reclutatore | 12018 | 1,72 m, visiera ruggine, giacca marrone con carrè chiaro |

I tre usano il corpo, la posa neutra `idle_neutral` e i generatori di capelli e tessuti di `Civilian.fit()`. Soltanto Swan usa una faccia con montatura. I profili evitano la geometria di borse o cinghie. Swan usa lo stesso profilo e ID in entrambe le scene.

## Agganci sul checkpoint iOS 131

Riferimento `01b2646dbf2ef9a36fa3e129055f22dd14b7c230`, sotto `release/ios131-overlay/`.

1. Copiare `scripts/story/chapter_one_speaking_cast.gd` nell'overlay e importarlo nello stesso percorso `res://scripts/story/`.
2. Nel controller dell'overlay aggiungere il preload `const SpeakingCast := preload("res://scripts/story/chapter_one_speaking_cast.gd")`.
3. In `advance_offers` sostituire solo il costruttore dell'attore al motel con `SpeakingCast.spawn(self, at_grade(motel + offset), &"swan" if is_swan else &"recruiter")`.
4. In `advance_base` sostituire solo il costruttore del contatto con `SpeakingCast.spawn(self, pin_at + beside * (1.08 if is_swan else -1.08) - heading * .25, &"swan" if is_swan else &"duke")`.

Il controller editor mostra lo stesso delta. Nel controller 131 restano i suoi agganci di salvataggio e la rimozione ritardata del contatto alla fine della battuta. La donna dell'Oasis usa ancora il costruttore esistente.

## Verifica Godot

`tests/chapter_one_speaking_cast_test.gd` controlla cache, profili e accessori. Con `--capture-dir` rende tre PNG a 640×360 con la stessa posa, camera e luce. I replay dell'editor controllano Rod e il reclutatore al motel, poi Rod e Duke su caricamento da `BASE`, con soglia di prova al motel quando mancano gli ingressi. Ripetere sul PCK 131 i passaggi in prossimità delle porte vere e ricontrollare la battuta finale.
