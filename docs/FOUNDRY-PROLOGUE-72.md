# Prologue chase pass, build 72 (0.9.24)

Base: build 71, `85e0bc57e33fa1c9b76f6073b1914dfa38f29f2e`. This is a separate prologue branch. It does not carry the unpublished Lido lighting experiment or Codex's city remodel.

- Freight access takes the outer yard loop instead of the direct shortcut. The measured road from the getaway start increases from 328.4 m to 382.5 m. The objective now follows the next sector of the route, then moves to the pull-in.
- The trailing unit gains on a moving player. A second unit performs a single, visible crossing from one side of the road to the other, leaving the opposite edge open. The response is a bounded nudge rather than a lock or guaranteed crash.
- After dismounting, the playable yard route bends through a service opening and a longer walkable ramp to the railcar. The freight rolls into place while three agents pursue the character. In the fixed input replay the yard was 32.6 m and 14.9 seconds, with a successful escape after two hits.
- The grab is a 1.64-second authored sequence: planted boots, anticipation, first hand, second hand, and steps onto separate rungs. On departure, the player remains fixed to the wagon while turning toward the pursuers. No additional ending beyond the existing departure.
- Parked vehicle visuals use actual tyre contact samples; the collision body remains upright, so this does not change driving physics. Moving patrol visuals also bank with the grade. Static map props and city art are outside this pass.

## Verification

The exact exported iOS resource pack passed the full Godot touch prologue replay (including the close drive-by crossing, parking, foot pursuit, staggered grips, ~93° head turn, and end signal), the stall-pressure scenario, parked tyres on a compound slope, standard downhill handling, and unified-world traversal. The mobile profile is used for engine tests, not an actual iPhone. The IPA is unsigned.
