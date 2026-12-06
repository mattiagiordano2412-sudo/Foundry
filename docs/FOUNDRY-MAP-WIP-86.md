# Marina reflections and civic/market frontage review

This is a work checkpoint, not a released package. Preserve the unified island, story start, fleet and residents. Main integration stays independent.

## Marina reflection

The regional ocean now samples a real reflected-camera render of selected existing, above-water Marina meshes. The renderer excludes the ocean and regional terrain, reuses the scene, and renders to a small viewport when the shore is in view. It no longer paints lines of simulated coast lights in the Marina. Buoyancy, wave geometry, swimming, collision and vehicle behavior were not modified.

With the native Godot compatibility renderer, the real-view test registered 107 colored pixels from a diagnostic object and zero after it was hidden. The low daytime, sunset and night shots show reflected architecture. Rendering was verified on the desktop compatibility backend with the mobile profile; physical iPhone frame cost remains untested.

The actual render uses a mobile target of about 320 by 180 with at most eight refreshes per second. Architecture is not duplicated to create the reflection world. The final candidate passed the existing day/night, weather and prologue tests.

## Civic centre and market

From the same large island, the new pass fills lawful gaps along the western streets, the north corridor and the market edge. An actual collision/road/grade survey guided the placements. The civic fountain, market, pavement lines and effective floor levels stay in their original places. Model families, roofs and frontage receive more variety without reproducing the Marina everywhere.

The targeted suite found 16/16 physical building roofs, 9 height tiers, 55 articulated masses, 72 facade/public sections and roughly 2,783 m² of surfaced landings. The player reached all 13 sampled thresholds, and could still follow the original civic square to market route. City-wide reference fidelity, mobile cost and regressions are not inferred from these local pass numbers.

Matched views: civic aerial, fountain height, market approach, and existing downtown car camera. Compare at the exact same scene hour and projection.
