class_name EnemyProfile
extends Resource

const LIBRARY := preload("res://assets/ai/profiles.json")
const TRAINING := &"training"
const DIFFICULTIES := [&"Training", &"Easy", &"Normal", &"Hard"]

@export var key: StringName
@export var label: String
@export var faction: StringName
@export var style: StringName
@export var color: Color
@export var speed := 2.45
@export var mass := 1.0
@export var size := 1.0
@export var width := 1.0
@export var health := 100.0
@export var sight := 13.0
@export var patrol := false
@export var armed := false
@export var magazine := 4
@export var accuracy := .75
@export var range_m := 10.0
@export var aim_speed := 1.0
@export var shot_pause := 0.0
@export var relocate_after_shot := false
@export var traits: Dictionary = {}

static func make(archetype: StringName) -> EnemyProfile:
	var profile := EnemyProfile.new()
	var entry: Dictionary = LIBRARY.data.profiles.get(String(archetype), LIBRARY.data.profiles.training)
	profile.key = archetype
	profile.label = entry.name
	profile.faction = StringName(entry.faction)
	profile.style = StringName(entry.style)
	profile.color = Color(entry.color)
	profile.speed = entry.speed
	profile.mass = entry.mass
	profile.size = entry.get("scale",1.0)
	profile.width = entry.get("width",1.0)
	profile.health = entry.health
	profile.sight = entry.sight
	profile.patrol = entry.get("patrol",false)
	profile.armed = entry.get("armed",false)
	profile.magazine = entry.get("magazine",4)
	profile.accuracy = entry.get("accuracy",.75)
	profile.range_m = entry.get("range",10.0)
	profile.aim_speed = entry.get("aim_speed", 1.0)
	profile.shot_pause = entry.get("shot_pause", 0.0)
	profile.relocate_after_shot = entry.get("relocate_after_shot", false)
	for i in LIBRARY.data.traits.size():
		profile.traits[StringName(LIBRARY.data.traits[i])] = float(entry.traits[i])
	return profile

func is_task_force() -> bool:
	return faction == &"task_force"

func individual(identity: int) -> Dictionary:
	var result := {}
	var variation := RandomNumberGenerator.new()
	variation.seed = identity*72931+int(hash(key))
	for attribute in traits:
		result[attribute] = clampf(float(traits[attribute])+variation.randf_range(-.075,.075),0,1)
	return result
