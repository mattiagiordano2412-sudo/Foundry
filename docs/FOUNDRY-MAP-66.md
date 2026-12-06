# Foundry 0.9.18 / iOS build 66

## Piazza delle Maree to Galleria del Mercato

The market had already received a new court. Looking back from it exposed an abruptly empty strip at the civic square approach, an unmarked crossing and bare ground between the side and rear elevations. A terrain and collision survey of the unified map was used to find a route around retained buildings, not through their footprints.

CivicMarketLink66 makes a walk of roughly 98 m legible at ground level. Limestone joins the existing civic square with thin inset green-blue guides. Existing carriageway edges define the zebra marking and its approaches. On the other side, clay bands through pavers identify the quieter service passage and turn into the retained east side of the market court. Planters sit outside the movement line; the market end wall retains its original geometry, windows and entrances and gains mounted fixtures on its verified side plane. This adds no road or collision shapes, no fake doors and no point lights. Terrain, road alignment, mission, weather, vehicle roster, NPC settings and authored routes are unchanged.

First and last points (regional map coordinates): (-1196, -313), (-1182, -250). View the published QA comparison at the original camera positions for the full route, not just the market courtyard. Forested grounds and the adjacent road are not repaved. The opposite gray wall and larger surrounding open areas remain simpler than this route.

## Checks

The map is loaded from the exported iOS PCK in Godot mobile mode. Civic market arrival and return, existing market/Hood, existing wharf approach, western place language, unified travel and prologue are checked separately. The isolated route test temporarily disables pedestrian collisions to test only geometry. Source before/after uses the map's actual mesh geometry with an offline renderer; lighting, sky and shader fidelity are not device proof. No physical iPhone install or frame rate was measured.
