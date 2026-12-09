extends RefCounted
## These IDs are reserved for the chapter-one speaking cast. Civilian.fit
## caches the body, hair, gear and material by ID, including across scenes.
const Civilian := preload("res://scripts/civilians/appearance.gd")
const PROFILES := {
	&"swan": {
		"id": 12016, "height": 1.79, "stride": .44, "frame": 2, "cut": 1,
		"face": 2, "hair": 1, "hair_color": Color("#757981"), "wardrobe": 10,
		"fabric": Color("#2c3c4c"), "trouser_tone": Color("#303741"),
		"accent": Color("#815551"), "prop": -1,
	},
	&"duke": {
		"id": 12017, "height": 1.62, "stride": .44, "frame": 8, "cut": 3,
		"face": 7, "hair": 7, "hair_color": Color("#302924"), "wardrobe": 9,
		"fabric": Color("#48584a"), "trouser_tone": Color("#333b3d"),
		"accent": Color("#aa8163"), "prop": -1,
	},
	&"recruiter": {
		"id": 12018, "height": 1.72, "stride": .44, "frame": 4, "cut": 2,
		"face": 3, "hair": 10, "hair_color": Color("#734d45"), "wardrobe": 16,
		"fabric": Color("#69534a"), "trouser_tone": Color("#323438"),
		"accent": Color("#ab9780"), "prop": -1,
	},
}

static func spawn(parent: Node3D, at: Vector3, role: StringName) -> Node3D:
	var actor := Civilian.new()
	actor.fit(PROFILES[role].duplicate())
	parent.add_child(actor)
	actor.global_position = at
	return actor
