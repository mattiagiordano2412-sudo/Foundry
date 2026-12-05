# Foundry 0.9.13 / iOS build 61: art direction in the existing map

First overnight implementation checkpoint against ten generated concepts from real build-60 frames. The concept sheets are art direction, not screenshots of this build.

## Actual implementation
- **Marina shop frontage:** lightweight real awnings, timber brackets, warm-framed lights and contrasting bands fit the existing tower's visible front and return. Terrain and tower body are unchanged.
- **Terrazza delle Barche:** the repaired continuous slab from build 60 gets authored stone courses and different coastal paving colors, terracotta and teal inlays, plus furnishing kept to the margins. No cuts in the walking collision.
- **Veleria:** lower joinery and rail, fixture mounts and eave rib details. The corrected original tree clearance is preserved.
- **Valle:** two loading bays on the long flank, painted rails and return frames, downpipes, stone base and two bounded beds. Existing doorway and foreground street remain.
- **East service front:** three shutter bays and metal sun shades with brackets, utility panels, plinth and actual downpipe leads into gratings. No new false entrances to unmodeled interiors.
- **Material workflow:** a four-swatch ImageGen atlas (coastal limestone, sandy stone, teal ceramic and terracotta), 512², packed with border padding by `tools/art/pack_street_tiles.py`. World-space staggered joints, atlas material sampled with explicit gradients, and the same wet/frost surface response. No new dynamic lights or gameplay collision for façade fittings.

## Next visual passes using the same concepts
1. Hood service routes, Centro street frontage and plaza, and Lido: add mass and continuous human-scale detail before tiny props. Use the existing road and pedestrian centerlines as keep-outs. Maintain stories, residents, original lots and turn-offs.
2. Port and Depot: add readable workfronts, warehouse cladding and trim, loaded or empty bays, hardscape transitions, no equipment in the route.
3. Pine Creek: coherent connected near/mid foliage and forest floor bands instead of isolated low-poly cones; keep the roadside playable and the valley city asphalt/aprons intact. Check lighting and foliage shadows at both noon and dusk, not just close-up.

Base build 60 fixes aren't reverted. Check `street_art_night_test.gd`, `audit_ground_fix_test.gd`, `marina_cordai_test.gd`, `unified_world_test.gd`, `borough_blocks_test.gd`, and `prologue_test.gd` on the exported pack. Software views are not footage or performance measurements from an iPhone.
