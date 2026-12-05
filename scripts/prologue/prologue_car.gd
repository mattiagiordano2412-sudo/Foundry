class_name PrologueCar
extends SandboxVehicle

const FLEET := preload("res://scripts/vehicles/fleet_catalog.gd")
const SIZES := preload("res://assets/vehicles/geometry.gd")
const PATROL_MODEL := preload("res://assets/vehicles/task_force_4x4.glb")
const PATROL_SIZE := {"size": [1.789,1.97,3.3], "wheelbase": 1.957, "radius": .453}

var integrity := 100.0
var crash_delay := 0.0
var siren: AudioStreamPlayer3D
var red: OmniLight3D
var blue: OmniLight3D
var flashes: Array[MeshInstance3D] = []


func configure(patrol: bool, input: SandboxInput, point: Vector3, yaw: float) -> void:
	var spec: Array = FLEET.ENTRIES[1 if patrol else 0]
	build(spec, PATROL_SIZE if patrol else SIZES.SIZES[spec[0]], Surfaces.new(), input,
		PATROL_MODEL if patrol else null)
	park_at(point, yaw)
	set_physics_process(false)
	if patrol:
		mark_patrol()
	else:
		handling[Tune.TOP_SPEED] = 18.5


func drive(delta: float, axis: Vector2, brake: bool) -> void:
	crash_delay = maxf(0.0, crash_delay - delta)
	var incoming := velocity
	step_drive(delta, axis, brake)
	if crash_delay > 0.0:
		return
	for i in get_slide_collision_count():
		var normal := get_slide_collision(i).get_normal()
		var hit := -incoming.dot(normal)
		if absf(normal.y) < .5 and hit > 4.5:
			integrity = maxf(0.0, integrity - (hit - 3.0) * 3.6)
			crash_delay = .45
			break


func mark_patrol() -> void:
	display_name = "Fuoristrada Task Force"
	handling[Tune.TOP_SPEED] = 11.6
	for side in [-1,1]:
		var badge := add_badge(Vector3(side * .756, .935, -.10), .95)
		badge.rotation.y = side * PI * .5
	var hood := add_badge(Vector3(0, 1.313, .87), 1.38)
	hood.rotation.x = -PI * .5 - .16
	mark_lens(visual,Vector3(0,1.98,-.20),Vector3(1.05,.10,.29),Color("#232a32"))
	for side in [-1,1]:
		var tint := Color("#ce343e") if side<0 else Color("#447dc5")
		mark_lens(visual,Vector3(side*.31,1.935,-.20),Vector3(.151,.090,.21),Color("#353a42"))
		mark_lens(visual,Vector3(side*.251,2.045,-.20),Vector3(.42,.10,.242),tint)
		for i in [-1,0,1]:
			mark_lens(visual,Vector3(side*.251+i*.127,2.057,-.072),Vector3(.092,.050,.016),tint.lightened(.31))
	mark_lens(visual,Vector3(0,2.04,-.20),Vector3(.106,.092,.257),Color("#d0d5d9"))
	for side in [-1,1]:
		var color:=Color("#ff465d") if side<0 else Color("#459bff")
		var flash:=mark_lens(visual,Vector3(side*.255,2.052,-.20),Vector3(.32,.120,.248),color)
		var material: StandardMaterial3D=flash.mesh.material
		material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.emission_enabled=true
		material.emission=color
		material.emission_energy_multiplier=2.2
		flash.hide()
		flashes.append(flash)
	red = beacon(Vector3(-.25,2.12,-.20), Color("#f64656"))
	blue = beacon(Vector3(.25,2.12,-.20), Color("#5398ff"))
	red.hide()
	blue.hide()
	siren = AudioStreamPlayer3D.new()
	siren.unit_size = 8.0
	siren.max_distance = 72.0
	siren.volume_db = -9
	siren.position = Vector3.UP * 1.8
	add_child(siren)


func add_badge(at: Vector3, mark_scale: float) -> Node3D:
	var badge := Node3D.new()
	badge.name = "TaskForceCrest"
	badge.position = at
	badge.scale = Vector3.ONE * mark_scale
	visual.add_child(badge, true)
	mark_lens(badge, Vector3.ZERO, Vector3(.43,.245,.008), Color("#151921"))
	mark_lens(badge, Vector3(-.073,0,.009), Vector3(.090,.157,.007), Color("#e05438")).rotation.z = -.20
	mark_lens(badge, Vector3(.028,0,.009), Vector3(.044,.114,.007), Color("#f4d294")).rotation.z = -.20
	mark_lens(badge, Vector3(.095,0,.009), Vector3(.031,.084,.007), Color("#f4d294")).rotation.z = -.20
	return badge


func mark_lens(parent: Node3D, at: Vector3, size: Vector3, shade: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = shade
	material.roughness = .56
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var prop := MeshInstance3D.new()
	prop.mesh = mesh
	prop.position = at
	parent.add_child(prop)
	return prop


func alarm(active: bool, time: float, sound: AudioStreamWAV) -> void:
	if siren == null:
		return
	var alternate := int(time * 5.0) % 2 == 0
	red.visible = active and alternate
	blue.visible = active and not alternate
	if flashes.size()==2:
		flashes[0].visible=red.visible
		flashes[1].visible=blue.visible
	if active and sound != null and not siren.playing:
		siren.stream = sound
		siren.play()
	elif not active and siren.playing:
		siren.stop()


func beacon(at: Vector3, shade: Color) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = shade
	light.light_energy = 1.65
	light.omni_range = 5.5
	visual.add_child(light)
	return light
