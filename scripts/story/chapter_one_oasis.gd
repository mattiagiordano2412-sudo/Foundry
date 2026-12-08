extends Node3D
## A small, readable roadside motel for the Archipelago map, not a second map.
const BACK := Color("#746d61")
const TRIM := Color("#213733")
const ROOF := Color("#333b3d")
const WALL := Color("#b1a08a")
const WINDOW := Color("#52646c")
const PAVEMENT := Color("#4c5050")
const LIGHT := Color("#f0be80")

func dress(island: Node3D, entry: Vector3, front: Vector3) -> void:
	global_position = entry
	var flat := Vector3(front.x, 0, front.z).normalized()
	look_at(entry + flat, Vector3.UP, true)
	part(Vector3(0, -.085, -.1), Vector3(22.8, .165, 12.6), PAVEMENT)
	part(Vector3(0, .13, -2.05), Vector3(20.8, .26, 2.45), BACK, true)
	part(Vector3(0, 1.65, -4.64), Vector3(20.4, 3.13, 3.55), WALL, true)
	part(Vector3(0, 3.31, -3.58), Vector3(21.3, .24, 5.48), ROOF)
	part(Vector3(0, 3.13, -.86), Vector3(21.3, .27, .19), TRIM)
	part(Vector3(0, .39, -2.847), Vector3(20.42, .61, .10), BACK)
	for i in range(5):
		var x := (i - 2) * 4.0
		part(Vector3(x - .95, 1.29, -2.812), Vector3(.94, 1.98, .10), TRIM)
		part(Vector3(x - .62, 1.22, -2.749), Vector3(.073, .045, .045), LIGHT)
		part(Vector3(x + .65, 1.78, -2.82), Vector3(1.69, 1.17, .11), BACK)
		part(Vector3(x + .65, 1.78, -2.753), Vector3(1.51, 1.0, .055), WINDOW)
		part(Vector3(x + .65, 1.78, -2.708), Vector3(.045, 1.0, .037), WALL)
		part(Vector3(x + .65, 1.235, -2.71), Vector3(1.72, .12, .19), WALL)
		part(Vector3(x - 1.97, 1.61, -.9), Vector3(.15, 3.17, .15), TRIM)
		part(Vector3(x - .95, 2.57, -2.74), Vector3(.31, .12, .13), LIGHT, false, true)
		lettering("%02d" % (i + 1), Vector3(x - .95, 2.21, -2.737), .0029, 22, LIGHT)
	for x in [-9.3, -6.9, 5.0, 7.4, 9.8]:
		part(Vector3(x, .014, 3.7), Vector3(.083, .024, 3.5), Color("#aaa191"))
	part(Vector3(-7.3, 3.92, -1.32), Vector3(5.62, .9, .18), TRIM)
	lettering("OASIS MOTEL", Vector3(-7.3, 3.92, -1.217), .012, 36, LIGHT)
	part(Vector3(0, .165, -.94), Vector3(2.4, .18, .52), BACK, true)
	# Spot sits on the clear side of the terrace, not inside the room shell.
	island.set_meta(&"story_motel_entry", to_global(Vector3(1.0, .03, -.03)))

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
