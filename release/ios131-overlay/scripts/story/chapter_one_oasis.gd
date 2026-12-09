extends Node3D
## A small, readable roadside motel for the Archipelago map, not a second map.
const BACK := Color("#746d61")
const TRIM := Color("#213733")
const ROOF := Color("#333b3d")
const WALL := Color("#b1a08a")
const WINDOW := Color("#52646c")
const PAVEMENT := Color("#4c5050")
const LIGHT := Color("#f0be80")

func door_point() -> Vector3: return to_global(Vector3(-.95, .28, -2.05))
func window_point() -> Vector3: return to_global(Vector3(.65, .49, -2.57))
func bed_point() -> Vector3: return to_global(Vector3(-.87, .27, -4.85))

func in_room(at: Vector3) -> bool:
	var local := to_local(at)
	return local.z < -3.27 and local.z > -6.38 and absf(local.x) < 1.79 and local.y < 2.45


func dress(island: Node3D, entry: Vector3, front: Vector3) -> void:
	global_position = entry
	var flat := Vector3(front.x, 0, front.z).normalized()
	look_at(entry + flat, Vector3.UP, true)
	part(Vector3(0, -.06, -.1), Vector3(22.8, .165, 12.6), PAVEMENT)
	part(Vector3(0, .068, 1.03), Vector3(22.2, .125, 1.26), Color("#79766b"))
	for side in [-1, 1]:
		part(Vector3(side * 11.05, .06, -.06), Vector3(.21, .12, 12.5), Color("#7d796e"))
	part(Vector3(0, .13, -2.05), Vector3(20.8, .26, 2.45), BACK, true)
	for side in [-1, 1]:
		part(Vector3(side * 6.05, 1.65, -4.64), Vector3(8.30, 3.13, 3.55), WALL, true)
	build_room()
	part(Vector3(0, 3.31, -3.58), Vector3(21.3, .24, 5.48), ROOF)
	part(Vector3(0, 3.13, -.86), Vector3(21.3, .27, .19), TRIM)
	for side in [-1, 1]:
		part(Vector3(side * 6.05, .39, -2.847), Vector3(8.30, .61, .10), BACK)
	for i in range(5):
		var x := (i - 2) * 4.0
		var door_tint: Color = [Color("#273934"), Color("#414746"), Color("#4b433c"), Color("#263a36"), Color("#333b3d")][i]
		part(Vector3(x - .95, 1.29, -2.755), Vector3(.94, 1.98, .10), door_tint)
		part(Vector3(x - .95, 1.89, -2.686), Vector3(.64, .31, .035), WINDOW.darkened(.13))
		part(Vector3(x - .62, 1.22, -2.664), Vector3(.073, .045, .045), LIGHT)
		if i == 2:
			part(Vector3(x - 1.97, 1.61, -.9), Vector3(.15, 3.17, .15), TRIM)
			continue
		part(Vector3(x + .65, 1.78, -2.82), Vector3(1.69, 1.17, .11), BACK)
		part(Vector3(x + .65, 1.78, -2.753), Vector3(1.51, 1.0, .055), WINDOW.darkened(float(i % 3) * .12))
		if i % 2 == 0:
			part(Vector3(x + .24, 1.78, -2.716), Vector3(.19, .93, .013), Color("#827468"))
			part(Vector3(x + .37, 1.78, -2.719), Vector3(.043, .93, .017), Color("#6a5e58"))
		part(Vector3(x + .9, .92, -2.741), Vector3(.70, .31, .11), Color("#807d73"))
		for vent in range(3):
			part(Vector3(x + .9, .83 + float(vent)*.08, -2.677), Vector3(.56, .023, .017), Color("#4e504b"))
		part(Vector3(x + .65, 1.78, -2.708), Vector3(.045, 1.0, .037), WALL)
		part(Vector3(x + .65, 1.235, -2.71), Vector3(1.72, .12, .19), WALL)
		part(Vector3(x - 1.97, 1.61, -.9), Vector3(.15, 3.17, .15), TRIM)
		part(Vector3(x - .95, 2.57, -2.74), Vector3(.31, .12, .13), LIGHT, false, true)
		lettering("%02d" % (i + 1), Vector3(x - .95, 2.21, -2.737), .0029, 22, LIGHT)
	for x in [-9.3, -6.9, 5.0, 7.4, 9.8]:
		part(Vector3(x, .029, 3.7), Vector3(.086, .018, 3.5), Color("#aaa191"))
	part(Vector3(-7.3, 3.92, -1.32), Vector3(5.62, .9, .18), TRIM)
	lettering("OASIS MOTEL", Vector3(-7.3, 3.92, -1.217), .012, 36, LIGHT)
	part(Vector3(0, .165, -.94), Vector3(2.4, .18, .52), BACK, true)
	part(Vector3(8.15, .41, -.92), Vector3(1.52, .13, .52), Color("#676158"))
	for x in [7.64, 8.67]:
		part(Vector3(x, .205, -.92), Vector3(.11, .38, .32), TRIM)
	part(Vector3(9.53, .41, -.95), Vector3(.43, .81, .43), Color("#505149"))
	# Keep the front walkway and window approach clear. Dress only the edges.
	for x in [-9.0, -6.9, 6.7, 9.0]:
		part(Vector3(x, .12, -6.73), Vector3(1.48, .24, .48), BACK)
	for x in [-9.6, 9.2]:
		part(Vector3(x, .39, 2.8), Vector3(1.15, .78, .65), Color("#5d5344"), true)
		part(Vector3(x + .20, .84, 2.75), Vector3(.59, .15, .59), ROOF)
	for x in [-7.3, -6.25, 3.4, 4.65]:
		part(Vector3(x, .018, 2.64), Vector3(.61, .016, .34), Color("#6a6051"))
	# Spot sits on the clear side of the terrace, not inside the room shell.
	island.set_meta(&"story_motel_entry", to_global(Vector3(1.0, .03, -.03)))

func build_room() -> void:
	var plaster := Color("#807865")
	var wood := Color("#544a40")
	part(Vector3(0, .13, -4.64), Vector3(3.82, .26, 3.55), wood, true)
	part(Vector3(0, 1.65, -6.40), Vector3(3.83, 3.13, .14), plaster, true)
	part(Vector3(-.80, 1.65, -2.86), Vector3(2.22, 3.13, .16), plaster, true)
	part(Vector3(1.65, 1.65, -2.86), Vector3(.53, 3.13, .16), plaster, true)
	part(Vector3(.65, .27, -2.86), Vector3(1.42, .54, .19), wood, true)
	part(Vector3(.65, 2.86, -2.86), Vector3(1.42, .70, .16), plaster, true)
	part(Vector3(.65, .56, -2.86), Vector3(1.48, .065, .31), Color("#9b765b"))
	part(Vector3(.65, .23, -2.51), Vector3(1.33, .46, .42), wood, true)
	part(Vector3(1.30, 1.45, -2.71), Vector3(.11, 1.50, .10), Color("#797262"))
	part(Vector3(.06, 2.56, -2.68), Vector3(.40, .16, .08), Color("#655646"))
	part(Vector3(-.95, 1.43, -2.71), Vector3(1.17, .12, .09), wood)
	part(Vector3(-.95, 1.00, -2.71), Vector3(1.12, .12, .09), wood)
	part(Vector3(-.92, .42, -5.54), Vector3(1.09, .29, 1.70), wood, true)
	part(Vector3(-.92, .62, -5.54), Vector3(1.04, .13, 1.64), Color("#93917e"))
	part(Vector3(-.92, .74, -6.06), Vector3(.67, .12, .34), Color("#aba08c"))
	part(Vector3(.93, .48, -5.88), Vector3(.59, .43, .46), wood)
	part(Vector3(.93, .76, -5.88), Vector3(.23, .15, .21), LIGHT, false, true)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(.93, .86, -5.75)
	lamp.light_color = LIGHT
	lamp.light_energy = .66
	lamp.omni_range = 4.5
	add_child(lamp)
	part(Vector3(-.7, 2.57, -6.307), Vector3(.46, .38, .035), wood)

func part(at: Vector3, size: Vector3, tint: Color, solid := false, glow := false) -> void:
	var model := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = .86
	if glow:
		material.emission_enabled = true
		material.emission = tint
		material.emission_energy_multiplier = .65
	shape.material = material
	model.mesh = shape
	model.position = at
	add_child(model)
	if solid:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		collision.shape = box
		body.add_child(collision)
		model.add_child(body)

func lettering(copy: String, at: Vector3, scale_value: float, point_size: int, tint: Color) -> void:
	var text := Label3D.new()
	text.text = copy
	text.position = at
	text.pixel_size = scale_value
	text.font_size = point_size
	text.modulate = tint
	text.outline_size = 3
	text.double_sided = false
	add_child(text)

# One identified Archipelago slot. Leave all other queued cars intact.
static func relocate_freight_slot(car: CharacterBody3D, fleet: Node3D) -> void:
	const SOURCE := Vector3(-1932.689, 1.725, -817.9855)
	const BAY := Vector3(-1926.689, 1.48, -814.9855)
	if car.vehicle_id != &"short_4x4" or car.get_meta(&"parking_lot", "") != "Nuova sosta · Porto":
		return
	if car.global_position.distance_to(SOURCE) > .42:
		return
	var space := car.get_world_3d().direct_space_state
	var yaw := car.rotation.y
	var basis := Basis(Vector3.UP, yaw)
	for corner: Vector3 in [Vector3(-.84, 0, -1.60), Vector3(.84, 0, -1.60),
		Vector3(-.84, 0, 1.60), Vector3(.84, 0, 1.60), Vector3.ZERO]:
		var probe := BAY + basis * corner
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			probe + Vector3.UP * .45, probe - Vector3.UP * .35, 1, [car.get_rid()]))
		if ground.is_empty() or absf(ground.position.y - BAY.y) > .13:
			return
	var volume := BoxShape3D.new()
	volume.size = Vector3(2.42, 1.92, 4.52)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = volume
	query.transform = Transform3D(basis, BAY + Vector3.UP * 1.11)
	query.exclude = [car.get_rid()]
	query.collision_mask = 0xffffffff
	if not space.intersect_shape(query, 1).is_empty():
		return
	var occupied: Array = fleet.parking_fit.occupied
	var previous := Vector2(car.global_position.x, car.global_position.z)
	for i in occupied.size():
		if previous.distance_to(occupied[i]) < .02:
			occupied.remove_at(i)
			break
	occupied.append(Vector2(BAY.x, BAY.z))
	car.park_at(BAY + Vector3.UP * .035, yaw)
	car.set_meta(&"story_relocated_freight_slot", true)
