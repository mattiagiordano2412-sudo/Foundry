# Unhinged · cinematic chapter QTE

Components:
- `scripts/ui/chapter_qte.gd` (+ .uid): a drawn full-screen interruption using Cemento Vivo fonts. Outer ring and wide lower bar count down, inner ring fills with valid actions. There is no imported GTA artwork or branding.
- `patches/pine-fuel-from-131.patch`: apply to the exact 131-source overlay under its `release/ios131-overlay` root. Connects rescue touch/keys to the existing native mission command. The real shop still owns proximity, minimum interval, failure, victory, film and same-frame persistence.
- `tests/chapter_qte_test.gd`: unit-style viewport with real synthetic Godot touch/key events.
- `tests/pine_fuel_fullscreen_replay.gd`: walking from Pine Fuel exterior into the existing cutscene, opening the full-screen QTE then winning or (--timeout) timing out with valid saved stage. Optional QTE_SNAPSHOT path captures the actual scene.
- `tests/pine_power_cut_at_qte.gd`: existing shipped campaign replay used to verify hard-exit exactly inside the legitimate victory signal and clean reopen.

## Van integration
Add the Control to a CanvasLayer above the HUD. Then `begin_swipe(steps, seconds, hud.desktop)`, connect `resolved(success)` before opening, and call `advance_swipe(delta)` from the actual gameplay tick. Every right sweep must release before the next, ignores motion dominated by y and keyboard autorepeat. No runtime gesture hacks or physical input synthesis. For actual pause call `set_suspended(true)`, then false on resume; abort, change scene or scene replacement should use `close()` (no outcome emitted). Wire resolution only to the vehicle-state owner. The module does not script the crash or vehicle physics.

## Selective PCK integration
Artifact `qte-exact131-polish.pck` is a test variant, not an IPA. It changes only:
```
scripts/island/island.gdc
scripts/ui/chapter_qte.gd.remap
scripts/ui/chapter_qte.gdc
```
Keep original exact baseline available. Do not copy the full editor/mini project into a release. The localized Arena attachment only needs to merge the three compiled resources after combining with any newer island hooks; it does not replace shop scripts. Godot desktop synthetic touch/keyboard verification does not certify performance on signed iOS hardware.
