# Foundry world art integration, build 73

Resumes Codex's world-art head `890f145` and integrates the playable prologue from `1f91c5a`. The branch is separate from the default ref and the old working refs. The standalone prologue is retained, and the freight access is shared with the single open-world island.

## Changes

- Six linked urban groups add 19 composed towers and 60 medium-scale blocks on existing streets. The far towers, middle rows and storefront-sized foreground use separate scales. Borgo and Lido add three lower frontages each. Parcel selection respects roads, grade, reserved landmarks and paths, so some suggested positions were rejected; no darsena-outside buildings were placed.
- Seven surveyed Marina waterfront lots now receive a terrain-following pavement collar, plus connections between the fronts and the embankment. Selected existing buildings on the western arc get additional stepped residential tiers without losing their ground-floor uses. Urban contact pavement has been widened where it does not conflict with protected lots and roadway.
- Facade pigment, blue glass, amber occupied windows, lit lamp lenses and animated bay reflections have a broader day/night contrast. Lamp emission works on existing batched fixtures and the existing four-light mobile pool, rather than adding an OmniLight for each window or fixture. Ground color avoids small repeating macro grids.
- Removed known ordinary decorative car proxies, including equivalent parked mesh props in infill and plain-box display vehicles. Marked parking and the 30 cars wired into the shared fleet are retained. The Task Force roadblocks in the prologue are required story obstacles, not civilian dummy cars.

## Review and limitations

Captures use Godot 4.7.2 running its real desktop compatibility renderer at fixed locations and hours, with the mobile profile. Review script: `tools/validation/review_world_art_preview.gd`; `FOUNDRY_ART_SHOTS` can select captured views. Not iPhone screenshots. The sharper near-scale urban character in the supplied images is **not** reached: the western silhouette still thins toward the bay edge, the smaller side streets need authored storefronts and sidewalk detail, and the quay still needs more varied light and architecture, especially at medium distance. Keep these areas open; do not label them accepted based on superficial similarity or passing geometry tests.

The exact iOS resource pack is tested in Godot; attachment, device temperatures, frame time and visual quality still need actual iPhone validation. The app package is unsigned for user signing.
