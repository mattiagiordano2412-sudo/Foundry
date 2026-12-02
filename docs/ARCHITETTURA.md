# Architettura

## Asset

Il protagonista misura circa 1,72 m. La testa del corpo a superficie continua ha un diametro di circa 0,53 m. La mesh nasce da un campo implicito con raccordi morbidi, quindi passa attraverso rilassamento, decimazione e distribuzione dei pesi lungo gli spigoli. L’asset esportato contiene una superficie skinnata per il corpo e due per il volto. Il bersaglio usa una variante a risoluzione ridotta con materiale rosso ossido e volto neutro. L’importer genera LOD geometrici.

Il rig esportato contiene 25 ossa, incluse quattro sedi degli artigli. Le versioni Blender includono anche target e poli IK per mani e piedi. Le clip sono in-place. La traslazione del bacino incide sulla posa interna mentre il controller muove il corpo nel mondo.

## Runtime

| Componente | Responsabilità |
| --- | --- |
| `SandboxInput`, `SandboxHUD` | Stato analogico condiviso, input desktop, ID touch, HUD mobile e pannelli |
| `SandboxHero` | Corpo cinematico, trazione, salto, orientamento, ancoraggio dei piedi e integrazione |
| `MotionGraph`, `SecondaryPose` | BlendSpace1D sincronizzato, cadenza, one-shot, IK di terreno, inclinazione e reazioni smorzate |
| `OrbitCamera` | Orbita, smoothing e collisione a sfera contro l’ambiente |
| `ClawRig` | Stati, richieste differite, rivelazione progressiva della lama rigida e clipping contro l’ambiente |
| `SandboxCombat`, `HitSweep` | Combo, finestre attive, sweep, identificatori e deduplicazione |
| `SandboxDummy`, `PhysicalPuppet` | Salute, impatto direzionale, ragdoll di 15 corpi e ripresa |
| `DummySpawner`, `SandboxDebug` | Spawn con verifica di spazio, limiti, tracciati, collider e hurtbox |
| `ImpactFeedback`, `SandboxTuning` | Cue audio, feedback opzionali e configurazione del gameplay |

Godot Physics gira a 60 Hz. Velocità reale e cadenza guidano la locomozione. L'IK usa la fase effettiva del BlendSpace per acquisire un appoggio per piede e attenuarlo durante il distacco. La posa finale viene pubblicata nel tick fisico prima dell'aggiornamento delle hurtbox e della lettura delle mani. I colpi usano la mano o cinque campioni longitudinali per lama. Ogni campione spazza la distanza percorsa nel tick. L’ambiente limita la traiettoria prima della verifica delle hurtbox e può interrompere l’attacco con una clip di recupero.

Torace, testa e bacino rispondono con smorzamenti distinti alle accelerazioni, ai cambi di direzione e agli impatti. Le transizioni fra azioni conservano una copia dell’ultima posa pubblicata e la miscelano verso l’ingresso del gesto successivo. [Revisione del movimento](MOVIMENTO.md)

| Layer | Uso |
| --- | --- |
| 1 | Ambiente e muri |
| 2 | Capsule cinematiche di protagonista e nemici |
| 4 | Hurtbox delle parti animate |
| 8 | Corpi simulati del ragdoll |

Un impatto leggero guida una reazione a clip, una molla di torsione del busto e, se abilitata, la spinta del corpo. La caduta parte dalla posa animata di transizione con impulso localizzato e vincoli conici. I corpi del ragdoll collidono con l’ambiente. La simulazione è esclusa fra i segmenti dello stesso personaggio per evitare conflitti nel rig compatto. Il rialzo controlla lo spazio e miscela le trasformazioni fisiche verso la clip supina o prona.

## Catalogo delle clip

| Gruppo | Clip |
| --- | --- |
| Idle | `idle_neutral`, `idle_combat_fists`, `idle_combat_claws`, `idle_variation_01`, `idle_variation_02` |
| Movimento | `walk_cycle`, `walk_start`, `walk_stop`, `run_cycle`, `run_start`, `run_stop`, `turn_left`, `turn_right`, `pivot_180`, `strafe_left`, `strafe_right`, `walk_backward` |
| Salto | `jump_takeoff`, `jump_airborne`, `jump_fall`, `jump_land_soft`, `jump_land_hard` |
| Pugni | `punch_left`, `punch_right`, `punch_alternating`, `punch_heavy`, `punch_recovery` |
| Artigli | `claws_extend`, `claws_retract`, `claws_slash_left`, `claws_slash_right`, `claws_slash_diagonal`, `claws_double_slash`, `claws_thrust`, `claws_recovery` |
| Reazioni | `hit_react_light`, `hit_react_medium`, `hit_react_heavy`, `hit_react_left`, `hit_react_right`, `hit_react_front`, `hit_react_back`, `stumble`, `fall_front`, `fall_back`, `ragdoll_transition`, `get_up_front`, `get_up_back` |

Le 48 clip sono in `player.glb`. Il GLB del bersaglio contiene le 18 clip di riposo e reazione. Le clip laterali e all’indietro sono disponibili per una locomozione a orientamento vincolato. Il controller attuale orienta il personaggio verso il moto. La combo alternata usa le clip individuali e la finestra dei comandi. Le clip `fall_*` costituiscono pose di riferimento. Le cadute in gioco usano la simulazione fisica.

## Pannello Admin

Disponibile nell’editor e nelle esportazioni debug, con `enable_admin` attivo. Include spawn di 1, 5, 10 e 20 nemici, limite configurabile, rimozione, reset, salute infinita, cura, reazioni fisiche e recupero ragdoll. Include velocità 0,25×, 0,5× e 1×, modalità 30 FPS, FPS, stato di animazione, collider, hurtbox e traiettorie.
