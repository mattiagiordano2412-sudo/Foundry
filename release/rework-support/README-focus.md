# Unhinged — Focus guida di storia

Owns new isolated scripts only. No campaign, settings, save format, minimap or
ability-effects files were modified.

## Integration into 131 overlay

Copy `scripts/story/chapter_one_focus_trail.gd` and (for the existing longer
story legs) `scripts/story/chapter_one_focus_roads.gd` into the exact 131 overlay
mini-project before importing/exporting. Retain generated UID sidecars if the
project records them. Integrate both `.gd.remap` and `.gdc` paths.

Example chapter hooks:
- Preload the guide, instantiate a member, then `add_child(guide)` and
  `guide.install(world)` once from `install`.
- On the active story objective only, call `guide.set_goal(point, anchors)`.
  Pass this separately from map-pin visibility so “Trova un posto dove stare”
  can keep the motel hidden from UI while Focus still guides there. Turning
  Focus off hides the route without changing the saved objective.
- Rail arrival can omit anchors; initial shelter should pass the actual arrival
  marker and `Vector3(-1922,1.48,-810)` (Oasis driveway) before the objective.
  The latter may be offered under neutral discovery text without pin/title
  reveal. Looking for the window should target the **standable spot outside**
  it, not an interior or the window center above playable grade.
- For old Archipelago long legs, preload `FocusRoads` and cache
  `to_pine_fuel()`, `to_oasis_after_pine_fuel()`, and
  `to_base(&"swan")` / `to_base(&"duke")`. Pass the appropriate route only
  while in that phase of the story. These are geometry specific, not a
  universal GPS. Confirm positions after the neighborhood redesign.
- Call `set_guidance_enabled(story_hud_visible)` at HUD changes; block it
  while subtitles are replaced by an in-engine cutscene or modal.
  `clear_goal()` whenever no live story objective remains, including debug
  rehearsal or chapter complete. The guide independently gates pause, admin,
  blocked control, death, and Focus deactivation.

## Evidence

- `tests/focus_trail_test.gd`: 10 isolated Godot tests, including side route
  around a physical wall and no guide over absent floor.
- `tests/probe_campaign_focus.gd`: dynamically loads module on the versioned
  131-farewell pack, with an isolated home. Validates train/driveway/motel
  supports and actual ability gate. This is the same level geometry as the
  shipped baseline, not a final integrated revised build.
- `tests/probe_campaign_focus_roads.gd`: validates local route solves on
  256 sample positions across four real road legs. Samples are not an
  uninterrupted joystick drive, and there is no device FPS certification.
- `tests/capture_focus_motel.gd`: captures on/off from one same-map camera
  using the actual world Focus action. Old chapter UI still appears in the
  captures; do not present these as the new chapter cinematic/progression.

Standalone test:

```bash
XDG_CACHE_HOME=/tmp/focus-cache XDG_CONFIG_HOME=/tmp/focus-config XDG_DATA_HOME=/tmp/focus-data \
  godot --headless --path . --fixed-fps 60 --script tests/focus_trail_test.gd
```
