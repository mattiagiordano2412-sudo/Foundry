extends Node3D
## A local response outside the installed shop. All props are visual only.
const Sedan := preload("res://assets/vehicles/used_sedan.glb")
const Siren := preload("res://assets/prologue/task_force_siren.wav")
const APPROACH_SECONDS := 1.65

var origin: Vector3
var stop_at: Vector3
var elapsed := 0.0
var lamps: Array[OmniLight3D] = []
var lenses: Array[StandardMaterial3D] = []

func arrive(shop: Node3D, sound: bool) -> void:
	var entrance: Vector3 = shop.world_point(&"entry")
	var out := shop.global_basis.z.slide(Vector3.UP).normalized()
	var along := out.cross(Vector3.UP)
	var space := get_world_3d().direct_space_state
	var has_roadside := false
	for side: float in [1.0, -1.0]:
		var curb := entrance + out * 5.2 + along * (4.6 * side)
		var incoming := curb + along * (6.0 * side)
		var curb_grade := ground(space, curb)
		var incoming_grade := ground(space, incoming)
		if curb_grade.is_finite() and incoming_grade.is_finite():
			var clearance := PhysicsRayQueryParameters3D.create(
				incoming_grade + Vector3.UP, curb_grade - along * (2.1 * side) + Vector3.UP, 1)
			if space.intersect_ray(clearance).is_empty():
				origin = incoming_grade
				stop_at = curb_grade
				has_roadside = true
				break
	# Pine Fuel's close forecourt is fenced. Use its visible road shoulder
	# only when the entire vehicle envelope fits throughout the approach.
	if not has_roadside and shop.name == &"FuelShopRobbery":
		var candidate := clear_shoulder(space, entrance, out, along)
		if not candidate.is_empty():
			origin = candidate[0]
			stop_at = candidate[1]
			has_roadside = true
	if has_roadside:
		global_position = origin
		look_at(stop_at, Vector3.UP, true)
		add_child(Sedan.instantiate())
	else:
		# A wall or narrow forecourt can hide the car. Spill light and sound
		# from outside the doorway without placing a sedan through geometry.
		stop_at = entrance + out * 3.8
		origin = stop_at
		global_position = origin
	for index in 2:
		var tint := Color("#396dff") if index == 0 else Color("#ff353c")
		var point := Vector3((index - .5) * .70, 1.70, -.19)
		var lamp := OmniLight3D.new()
		lamp.position = point
		lamp.light_color = tint
		lamp.omni_range = 10.0
		add_child(lamp)
		lamps.append(lamp)
		if has_roadside:
			var shape := BoxMesh.new()
			shape.size = Vector3(.66, .13, .20)
			var lens := StandardMaterial3D.new()
			lens.albedo_color = tint.darkened(.34)
			lens.emission_enabled = true
			lens.emission = tint
			shape.material = lens
			var bar := MeshInstance3D.new()
			bar.position = point
			bar.mesh = shape
			add_child(bar)
			lenses.append(lens)
	if sound:
		var audio := AudioStreamPlayer3D.new()
		audio.stream = Siren
		audio.unit_size = 9.0
		audio.max_distance = 55.0
		audio.volume_db = -6.0
		add_child(audio)
		audio.play()
	flash()

func clear_shoulder(space: PhysicsDirectSpaceState3D, entrance: Vector3, out: Vector3, along: Vector3) -> PackedVector3Array:
	var hull := PhysicsShapeQueryParameters3D.new()
	var bounds := BoxShape3D.new()
	bounds.size = Vector3(1.95, 1.45, 4.65)
	hull.shape = bounds
	hull.collision_mask = 1
	for site: Vector2 in [Vector2(15, -4), Vector2(17, 4), Vector2(13, 14)]:
		var curb := entrance + out * site.x + along * site.y
		var forward := -along if site.y > 0 else along
		var safe := true
		var marks := PackedVector3Array()
		for step in range(9):
			var where := curb - forward * (4.0 - float(step) * .5)
			var floor := ground(space, where)
			if not floor.is_finite() or absf(floor.y - entrance.y) > .6:
				safe = false
				break
			hull.transform = Transform3D(Basis.looking_at(forward), floor + Vector3.UP * .84)
			if not space.intersect_shape(hull, 1).is_empty():
				safe = false
				break
			marks.append(floor)
		if not safe:
			continue
		var visibility := PhysicsRayQueryParameters3D.create(entrance + Vector3.UP * 1.66, marks[-1] + Vector3.UP * 1.4, 1)
		if space.intersect_ray(visibility).is_empty():
			return PackedVector3Array([marks[0], marks[-1]])
	return PackedVector3Array()


func ground(space: PhysicsDirectSpaceState3D, point: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .8, point - Vector3.UP * 1.4, 1)
	var hit := space.intersect_ray(query)
	if hit.is_empty() or Vector3(hit.normal).y < .85:
		return Vector3.INF
	return Vector3(hit.position) + Vector3.UP * .02

func flash() -> void:
	var on := int(elapsed / .24) % 2
	for index in lamps.size():
		var energy := 4.2 if index == on else .03
		lamps[index].light_energy = energy
		if index < lenses.size():
			lenses[index].emission_energy_multiplier = energy

func _process(delta: float) -> void:
	elapsed += delta
	var t := minf(elapsed / APPROACH_SECONDS, 1.0)
	global_position = origin.lerp(stop_at, 1.0 - pow(1.0 - t, 3.0))
	flash()
