# Unhinged — Chapter 1 iOS integration checkpoint

This directory is an overlay checkpoint, **not** a standalone Godot project or an iPhone build. The editor history outside it is not the shipped Archipelago build. Do not use it to replace build 130 or merge it over the editor blindly.

## Verified play flow

Original 0.9.82 build 130 geometry and assets retained. Chapter 1 adds freight arrival, Oasis Motel, the Task Force van and billboard, the intervention at Pine Fuel, witness clip, choice of Swan or Duke, and the respective base arrivals. Both paths give protection and lead to the same clue about Joanne. No Chapter 2 changes.

The included chapter scripts are the integrated versions used in the Archipelago release candidate. The island integration only installs the chapter at the authored freight exit, calls it from the existing HUD/input loop, and keeps a debug robbery rehearsal separate from the campaign. Do not take the editor's shop script over the shipped Pine Fuel scene.

## Save fix / replay

Codex's editor reproduction is in the parent commit `d1c742f`. The Archipelago-specific test here walks the real Pine Fuel interior and sends actual touchscreen inputs. Run it on Linux with an isolated, empty user-data directory (it hard-stops **its own** test process, on purpose):

```sh
profile=$(mktemp -d)
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
godot --headless --main-pack ./chapter_candidate.pck --script ./pine-power-cut.gd -- --cut-now
# Intentional interruption; re-use the same profile:
godot --headless --main-pack ./chapter_candidate.pck --script ./pine-power-cut.gd -- --readback
```

Expected: `RESOLVED ... disk=RETURN`, then `READBACK ... disk=RETURN live=RETURN shop=DORMANT controls_blocked=false`. The pre-fix candidate reported `ROBBERY` at both points. With a fresh profile, `--abandon` must stay at `ROBBERY`. Smoke tests use Godot/Linux with simulated iPhone inputs; device signing, installation and frame rate are not covered.

### Final objective clarity
Codex checkpoint f9533f5: four existing HUD details, no marker/state/input changes.
`live-briefs.gd` runs against the assembled versioned pack via isolated profiles. Use
`--island-mobile -- <crash|robbery|return|base-swan|base-duke>`. It checks actual loaded
controllers and HUD data at near, distant on-foot and distant in-vehicle inputs.
The iOS executable/resources are from the shipped base; no on-device certification.
