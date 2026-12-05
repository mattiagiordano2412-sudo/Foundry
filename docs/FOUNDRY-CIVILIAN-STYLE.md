# Civilian cast: 20 uptown + 20 street
Based on the population branch at c6a193765a86e34a26d71021fd5fd64b890184b5.
These are in-place overrides for 40 of the 400 stable identities, not extra
spawns. The original wardrobe, routes and IDs for the other 360 are unchanged.

- Downtown financial boulevard: ten looks built around coats, blazers and knits.
- Marina: ten more evening and waterfront looks, with linen and restrained colors.
- Hood: seven shop-area, seven court-area and six workshop-area looks. Denim,
  hoodies, varsity, track and utility wear. Neighborhood is not a behavior flag.
- Each row authors a personality hook, outfit and accessories. The existing AI
  uses each row's walking speed, endpoint pause, notice delay and temper. The
  hook and text describe the character; they do not add scripted jobs or dialogue.

## Handoff for district distribution
Keep stable resident ID and present 400 unique records. The style override is
keyed by ID; if you change catalog storage, apply the profile after loading the
resident with its original ID, instead of deriving overrides from the spawn slot.
Treat district_style (uptown / street) as a wardrobe hint only. Use temper and the
existing threat perception rather than filtering reactions or aggressiveness by
group. Natural commuters and outliers are intentional. The routine pause is
optional; unmodified residents use the existing default. Routes, schedules,
world streaming, car placement and map geometry are not changed by this patch.

Verification: run tests/civilian_district_cast_test.gd in Godot headless. For
identical before/after cameras, run tools/validation/review_district_cast.gd on
the base and on this branch with a writable output directory after --.
