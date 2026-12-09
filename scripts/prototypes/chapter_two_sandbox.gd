extends Node3D
## Explicit-launch motion graybox. All mission state lives in this scene.
enum Phase { ENTRY, PICKUP, CARRY, RETRY, COMPLETE }

const Cemento := preload("res://scripts/ui/cemento_theme.gd")
const WALL := Color("#485663")
const FLOOR := Color("#626b71")
const GROUND := Color("#e8ae62")
const UPPER := Color("#65b4db")
const EXIT := Color("#83d6a5")
const CLOSED := Color("#d16b56")
const FRONT := Vector3(0, 0, -8.55)
const DECK := Vector3(6.7, 1.15, -7.0)
const PICKUP := Vector3(0, 0, -3.1)
const GOAL := Vector3(0, 0, 8.5)
const RANGE := 1.50
const WINDOW := 36.0

var hero := SandboxHero.new()
var control := SandboxInput.new()
var camera := OrbitCamera.new()
var hud := SandboxHUD.new()
var duke := false
var phase := Phase.ENTRY
var remaining := 0.0
var paused := false
var entrance_gate: StaticBody3D
var deck_gate: StaticBody3D
var return_gate: StaticBody3D
var shutter: Node3D
var shutter_motion: Tween
var gate_label: Label3D
var parcel: Node3D
var pickup_label: Label3D
var goal_light: Node3D

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	duke = "--duke" in args
	build_graybox()
	var tuning := SandboxTuning.new()
	add_child(control)
	if "--touch" in args:
		control.desktop = false
	add_child(hero)
	hero.setup(control, tuning)
	hero.reset_at(Vector3(6.7, .07, -13.1) if duke else Vector3(0, .07, -12.0))
	add_child(camera)
	camera.setup(hero, control, tuning)
	camera.reset_shot(hero.global_position + Vector3.UP * camera.target_height, 0.0, -.26)
	hud.offer_prologue = false
	hud.alternate_map_title = ""
	hud.map_heading = "GRAYBOX / VELE"
	add_child(hud)
	hud.setup(control, false, tuning.touch_run_toggle, null, tuning.max_enemies)
	hud.command.connect(func(action: String):
		if action == "pause":
			toggle_pause()
		elif action == "mission" and not paused:
			control.push(&"mission"))
	refresh_brief()

func build_graybox() -> void:
	var fill := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#aabdc8")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d7e5ef")
	environment.ambient_light_energy = .66
	fill.environment = environment
	add_child(fill)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -27, 0)
	sun.light_energy = .95
	sun.shadow_enabled = true
	add_child(sun)
	solid(Vector3(0, -.22, -1.5), Vector3(23, .44, 28), FLOOR)
	for x in [-11.4, 11.4]:
		solid(Vector3(x, .84, -1.5), Vector3(.20, 1.68, 28), WALL)
	for z in [-15.4, 12.4]:
		solid(Vector3(0, .84, z), Vector3(23, 1.68, .20), WALL)

	# Swan uses a front release. Duke reaches a panel above the yard floor.
	entrance_gate = solid(Vector3(0, 1.0, -7.4), Vector3(3.2, 2.0, .24), Color("#8397a4"))
	for x in [-3.15, 3.15]:
		solid(Vector3(x, 1.08, -7.4), Vector3(3.1, 2.16, .32), WALL)
	solid(Vector3(0, .47, -8.57), Vector3(.40, .94, .36), WALL)
	paint(Vector3(0, .85, -8.78), Vector3(.24, .12, .10), GROUND)
	signpost("SWAN · SBLOCCO FRONTALE", Vector3(0, 2.66, -7.63), GROUND)
	ramp(6.7, -13.0, 0.0, -8.1, 1.15, 3.0, UPPER)
	deck(6.7, -8.1, -6.17, 1.15, 3.0, WALL)
	deck_gate = solid(Vector3(6.7, 1.63, -6.12), Vector3(3.0, .96, .18), WALL)
	ramp(6.7, -6.17, 1.15, -3.8, 0.0, 3.0, UPPER)
	paint(Vector3(6.7, 1.18, -7.0), Vector3(.55, .06, .48), UPPER)
	signpost("DUKE · RAMPA / PANNELLO", Vector3(6.7, 2.84, -7.8), UPPER)

	# Three crossings: the centre shutter, the west walkway and the east deck.
	solid(Vector3(-9.85, 1.28, 1.6), Vector3(3.1, 2.56, .34), WALL)
	solid(Vector3(-3.59, 1.28, 1.6), Vector3(3.78, 2.56, .34), WALL)
	solid(Vector3(6.55, .79, 1.6), Vector3(9.50, 1.58, .34), WALL)
	return_gate = solid(Vector3(0, 1.30, 1.6), Vector3(3.6, 2.60, .30), CLOSED)
	shutter = Node3D.new()
	return_gate.add_child(shutter)
	var gate_face := return_gate.get_node("Face")
	gate_face.reparent(shutter, false)
	for y in [-.95, -.15, .65]:
		var slat := block(Vector3(3.61, .095, .036), Color("#863f38"))
		slat.position = Vector3(0, y, -.163)
		shutter.add_child(slat)
	shutter.position.y = 2.85
	set_gate(false)
	gate_label = signpost("PASSAGGIO DIRETTO", Vector3(0, 2.63, 1.38), EXIT)
	signpost("A TERRA  ›", Vector3(-3.1, 2.53, .15), Color.WHITE)
	signpost("‹  IN ALTO", Vector3(3.1, 2.53, .15), Color.WHITE)
	route_panel(-3.1, false)
	route_panel(3.1, true)
	# A staggered low barrier sends the ground route around the outside.
	solid(Vector3(-4.83, .91, -.48), Vector3(3.18, 1.82, .40), WALL)
	for z in [-3.1, -1.7, -.3, 1.1, 2.5, 3.9, 5.3]:
		paint(Vector3(-7.02, .014, z), Vector3(.30, .024, .67), GROUND)
	for x in [-2.7, -4.1, -5.5, -6.9]:
		paint(Vector3(x, .014, -2.96), Vector3(.69, .024, .20), GROUND)

	# Wide ramps and platforms. The divider catches a short jump, giving
	# a lower foothold and room to recover rather than a pit or fall reset.
	ramp(6.7, -3.25, 0.0, .02, 1.98, 3.2, UPPER)
	deck(6.7, .02, 1.44, 1.98, 3.2, WALL)
	# If the player steps off too early, this shelf leads back up to the
	# far deck. A clean jump clears the dip with no change of direction.
	deck(6.7, 1.36, 1.83, 1.59, 3.2, WALL)
	ramp(6.7, 1.83, 1.59, 2.14, 1.76, 3.2, UPPER)
	deck(6.7, 2.14, 4.0, 1.76, 3.2, WALL)
	ramp(6.7, 4.0, 1.76, 7.32, 0.0, 3.2, UPPER)
	paint(Vector3(6.7, 1.995, .45), Vector3(3.10, .020, .16), GROUND)
	paint(Vector3(6.7, 1.775, 2.32), Vector3(3.10, .020, .16), GROUND)
	signpost("SALTA", Vector3(8.63, 2.53, 1.21), UPPER)
	parcel = paint(PICKUP + Vector3.UP * .30, Vector3(.68, .60, .54), GROUND)
	pickup_label = signpost("RITIRO / RIPROVA", PICKUP + Vector3(0, .87, .17), GROUND)
	goal_light = paint(GOAL + Vector3.UP * .045, Vector3(2.85, .09, 2.7), EXIT)
	signpost("CONSEGNA", GOAL + Vector3(0, 1.72, .62), EXIT)

func _physics_process(delta: float) -> void:
	hero.camera_yaw = camera.yaw
	if control.take(&"pause"):
		toggle_pause()
	if paused:
		return
	if phase == Phase.CARRY:
		remaining = maxf(0.0, remaining - delta)
		if remaining <= 0.0:
			phase = Phase.RETRY
			set_gate(false)
			parcel.show()
			pickup_label.show()
	if control.take(&"mission"):
		interact()
	refresh_brief()

func reachable(point: Vector3) -> bool:
	return hero.is_on_floor() and hero.global_position.distance_to(point) < RANGE

func interact() -> void:
	match phase:
		Phase.ENTRY:
			if reachable(DECK if duke else FRONT):
				phase = Phase.PICKUP
				var entry_gate := deck_gate if duke else entrance_gate
				entry_gate.collision_layer = 0
				entry_gate.hide()
		Phase.PICKUP, Phase.RETRY:
			if reachable(PICKUP):
				phase = Phase.CARRY
				remaining = WINDOW
				set_gate(true)
				parcel.hide()
				pickup_label.hide()
		Phase.CARRY:
			if reachable(GOAL):
				phase = Phase.COMPLETE
				goal_light.hide()

func refresh_brief() -> void:
	var detail := ""
	var action := ""
	match phase:
		Phase.ENTRY:
			detail = "Sali al pannello sulla rampa blu." if duke else "Sblocca il varco dalla postazione frontale."
			if reachable(DECK if duke else FRONT):
				action = "Apri dal pannello" if duke else "Sblocca"
		Phase.PICKUP:
			detail = "Raggiungi la cassa al centro del piazzale."
			action = "Prendi la cassa" if reachable(PICKUP) else ""
		Phase.CARRY:
			detail = "Varco chiuso. In alto o a terra. %02d s" % ceili(remaining)
			action = "Consegna" if reachable(GOAL) else ""
		Phase.RETRY:
			detail = "Tempo scaduto. Torna al punto di ritiro."
			action = "Riprova il ritiro" if reachable(PICKUP) else ""
		Phase.COMPLETE:
			detail = "Cassa consegnata. Movimento libero."
	hud.set_mission_brief(PackedStringArray(["Prova · " + ("Duke" if duke else "Swan"), detail, action]))

func toggle_pause() -> void:
	paused = not paused
	control.discard_transient()
	control.blocked = paused
	hero.set_physics_process(not paused)
	if shutter_motion and shutter_motion.is_valid():
		if paused:
			shutter_motion.pause()
		else:
			shutter_motion.play()
	if paused:
		hud.set_mission_brief(PackedStringArray(["Pausa", "Premi Pausa o Esc per riprendere.", ""]))
	else:
		refresh_brief()

func set_gate(closed: bool) -> void:
	return_gate.collision_layer = 1 if closed else 0
	if shutter_motion and shutter_motion.is_running():
		shutter_motion.kill()
	shutter_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	shutter_motion.tween_property(shutter, "position:y", 0.0 if closed else 2.85, .27)
	if is_instance_valid(gate_label):
		gate_label.text = "VARCO CHIUSO" if closed else "PASSAGGIO DIRETTO"
		gate_label.modulate = CLOSED if closed else EXIT

func route_panel(x: float, upper: bool) -> void:
	# Two silhouettes at the shutter, readable even with the route colors
	# removed. Decorative only, attached to the face of the divider.
	var center := Vector3(x, 1.17, 1.385)
	var ink := Color("#edf1ed")
	paint(center, Vector3(1.48, .74, .080), Color("#263039"))
	if upper:
		for i in 3:
			var height := .16 + float(i) * .15
			paint(center + Vector3(.35 - .35 * i, -.24 + height * .5, -.055),
				Vector3(.36, height, .033), ink)
	else:
		for y in [-.13, .13]:
			paint(center + Vector3(0, y, -.055), Vector3(1.03, .088, .033), ink)

func deck(x: float, z0: float, z1: float, top: float, width: float, tint: Color) -> void:
	solid(Vector3(x, top - .095, (z0 + z1) * .5), Vector3(width, .19, z1 - z0), tint)

func ramp(x: float, z0: float, y0: float, z1: float, y1: float, width: float, tint: Color) -> void:
	var along := Vector3(0, y1 - y0, z1 - z0)
	var slope := Basis(Vector3.RIGHT, -atan2(along.y, along.z))
	var midpoint := Vector3(x, (y0 + y1) * .5, (z0 + z1) * .5)
	var slab := solid(midpoint - slope.y * .095, Vector3(width, .19, along.length()), tint)
	slab.basis = slope

func solid(at: Vector3, size: Vector3, tint: Color) -> StaticBody3D:
	var rigid := StaticBody3D.new()
	rigid.position = at
	add_child(rigid)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	rigid.add_child(collider)
	rigid.add_child(block(size, tint))
	return rigid

func paint(at: Vector3, size: Vector3, tint: Color) -> MeshInstance3D:
	var node := block(size, tint)
	node.position = at
	add_child(node)
	return node

func block(size: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "Face"
	var shape := BoxMesh.new()
	shape.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = .86
	shape.material = material
	node.mesh = shape
	return node

func signpost(copy: String, at: Vector3, tint: Color) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.rotation.y = PI
	label.text = copy
	label.font = Cemento.DISPLAY
	label.font_size = 56
	label.pixel_size = .006
	label.modulate = tint
	label.outline_size = 6
	add_child(label)
	return label
