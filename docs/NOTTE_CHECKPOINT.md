# Sessione notturna – Alpha Sandbox

- Data UTC: 2026-12-02T22:55:07Z
- Ramo: forest-town-beta
- Base Cloud: 580f18eaf4eb48426f5a5814dfaefe6b745274a2. Il checkout non aveva HEAD né remoti. Il commit radice conserva i file locali già presenti. I build ignorati sono rimasti sul disco.
- Godot 4.7.2, Blender 4.3.2. Profili esistenti Android Debug, iOS e Web Preview.
- La 0.5.0 avvia scenes/sandbox/sandbox.tscn. Nessuna scena della cittadina nel checkout.
- Artefatti precedenti: /workspace/shared/Showcase/Showcase-Pugni.mp4 e Showcase-Artigli.mp4.
- Ultimo comando verificato: git switch -c forest-town-beta.
- Prossimo passo: costruire la sezione strada/distributore/cabine/bosco sul controller esistente, avviarla in Godot e committare il primo percorso.

## Milestone 1 – Sezione avviabile

- File: scenes/forest_town/forest_town.tscn, scripts/forest_town, kit GLB e sorgente Blender.
- Ultimo comando verificato: godot --headless --path . --quit-after 80 res://scenes/forest_town/forest_town.tscn -- --empty.
- La scena ha avviato il controller originale e il percorso di base. Prime catture Godot in /tmp/forest-first, ottenute con Xvfb/llvmpipe.
- Revisione visiva: eccesso di luminosità, cartelli sovradimensionati, terreno senza dettaglio. Le due immagini della Libreria non sono sul filesystem di questa sessione.
- Prossimo passo: testare l'anello col controller, applicare le texture, rifinire la luce e collegare navigazione, NPC e ondate.
