# Internal map checkpoint 77 (not a release)
Base: build 76. This is a working revision, not the finished map.

Six real West Marina parcels were inserted with five roof heights, separate awnings/pilasters, different glazing and names. The solver rejects occupied parcels, lanes, existing walks and bad grades. Terrain-following forecourts and five connections into the existing walking network fill the bare gaps visible at the southern West Quay seam. Built 1,727 paving tiles (batched) and 151.0 m of linked paths. Existing cars, streets and map topology stay intact.

Godot pack: all six buildings grounded; 68/68 route support probes, 5/5 paths traversed with normal input; urban fabric, unified world and prologue passed. Capture script includes the same fixed foot angles in both versions under FOUNDRY_ART_SHOTS=fronte-ovest,passaggio-ovest,riva-ovest at 17:15 / 21:15. Real comparison confirms the gap around the old orange building is paved and now has a facing street-side frontage. The transition still lacks a deliberate edge where it meets open land, ground-floor decoration remains thin, and screenshots do not yet meet the references. This is not a full map pass.

## Acceptance checks still open
- In each urban neighborhood: complete blocks with continuous access (not scattered lots), no dirt or grass between occupied facades and public sidewalks except designed beds or parks, and enough ground-floor depth to read at player height.
- Distinct city silhouettes and connected public space, real geometry and material variation visible in daytime and playable lighting at night. Not equivalent if only a few hand-picked cameras improve.
- Audit from street, driving height and above in Centro, Marina, Lido, Porto, Hood, Valle and their transitions. Compare to the approved reference with matching lighting and critique residual differences. Preserve neighborhoods' distinct visual identity.
- Retest prologue, vehicles, residents and the joined loop; compare draw calls and frame times, state clearly if physical iPhone test is unavailable.
- Checkpoint and builds stay internal until the entire map pass is finished and verified.
