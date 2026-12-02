# Risorse, provenienza e licenze

| Risorsa | Provenienza |
| --- | --- |
| Mesh, rig, animazioni, materiali e audio della sandbox | Asset originali prodotti nel repository. Le sorgenti Blender e gli script consentono modifiche e rigenerazione. |
| Inquadrature dei personaggi e proporzioni | Le immagini allegate dall’utente guidano il design. Gli allegati restano nella conversazione. |
| Godot e template d’esportazione | Motore distribuito con licenza MIT. [Licenza del motore](GODOT-LICENSE.txt) · [Avvisi di terze parti](https://godotengine.org/license/) |
| Blender, Python, NumPy e scikit-image | Dipendenze della pipeline disponibili separatamente. [Blender](https://www.blender.org/about/license/) · [Python](https://docs.python.org/3/license.html) · [NumPy](https://numpy.org/doc/stable/license.html) · [scikit-image](https://scikit-image.org/docs/stable/license.html) |

## Reference di sviluppo

- Il resoconto di Gang Beasts sulle regolazioni della fisica dei personaggi ha guidato la revisione delle cadute. Il trailer indicato non era riproducibile durante il lavoro in Cloud. [Post ufficiali](https://gangbeasts.game/posts/) · [Trailer indicato](https://www.youtube.com/watch?v=tNgCy92QWZY)
- La scheda GDC di David Rosen descrive l’uso di tecniche procedurali insieme alle pose chiave. La scheda GDC sulla locomozione mette in relazione i vincoli del passo, i cambi di direzione e lo scivolamento percepito. Consultati i testi delle sessioni. I video indicati sono rimasti indisponibili. [An Indie Approach to Procedural Animation](https://www.gdcvault.com/play/1020583/An-Indie-Approach-to-Procedural) · [Animation Driven Locomotion for Smoother Navigation](https://gdcvault.com/play/1016028/Animation-Driven-Locomotion-for-Smoother)
- La documentazione Godot ha guidato la sincronizzazione delle clip, l’uso del simulatore, i test di sweep, il monitoraggio degli ID touch e la scelta Compatibility. [AnimationTree](https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html) · [Ragdoll](https://docs.godotengine.org/en/stable/tutorials/physics/ragdoll_system.html) · [ShapeCast3D](https://docs.godotengine.org/en/stable/classes/class_shapecast3d.html) · [Renderer](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) · [InputEventScreenTouch](https://docs.godotengine.org/en/stable/classes/class_inputeventscreentouch.html)
- Gli estratti del manuale Blender sulla retopologia e i materiali Blender Studio sulla meccanica del corpo hanno integrato le prove di rimodellazione, distribuzione del peso e anticipo del salto. [Manuale Blender](https://docs.blender.org/manual/en/latest/) · [Remeshing](https://docs.blender.org/manual/en/dev/modeling/meshes/retopology.html) · [Animation Fundamentals](https://studio.blender.org/training/animation-fundamentals/)

## Alpha 0.3

Il blaster a impulsi, il suono sintetizzato del blaster, l'icona e le 71 nuove azioni sono originali del progetto. Anche l'accessorio del Gunner e le pose dei personaggi usano sorgenti Blender in `tools/blender/sources`. I materiali tecnici citati nella [guida Alpha 0.3](ALPHA-03.md) sono riferimenti di produzione.


## Pine Creek

Il kit ambientale è originale. Le raccolte modificabili sono in `tools/blender/sources/forest_town.blend`. Le parti esportate in GLB si trovano in `assets/environment/forest_town`. L’atlante diffuse di asfalto, legno, terra e prato è stato creato con ImageGen per la beta. Il sorgente e la preparazione dei tile sono nel repository. Le insegne riportano nomi fittizi e usano il font dell’interfaccia Godot.
