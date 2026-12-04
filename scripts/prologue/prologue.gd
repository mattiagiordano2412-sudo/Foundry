extends "res://scripts/sandbox.gd"

signal prologue_completed

enum Phase { WAKE, FIGHT, GET_CAR, CHASE, COMPLETE }
enum Checkpoint { NONE, AMBUSH, ESCAPE }

const EXIT_CAR := Vector3(9.35, .04, 12.35)
const ESCAPE_RESUME := Vector3(2.1, .035, 6.7)
const PATROL_STARTS := [Vector3(-3.9,.04,5.1), Vector3(-2.2,.04,9.0)]
const AGENTS := [&"task_standard", &"task_mobile", &"task_heavy"]
const TARGETS := [
	[Vector3(.34,.035,1.43), Vector3(-2.55,.035,3.8)],
	[Vector3(4.5,.035,5.4), Vector3(-4.42,.035,6.1)],
	[Vector3(.75,.035,7.8)]
]
const SIREN: AudioStreamWAV = preload("res://assets/prologue/task_force_siren.wav")
const FIGHT_OBJECTIVE := "Neutralizza gli agenti della Task Force"
const ESCAPE_OBJECTIVE := "Prendi un’auto e semina la Task Force"

var phase := Phase.WAKE
var checkpoint := Checkpoint.NONE
var phase_time := 0.0
var wave_index := 0
var wave_delay := 0.0
var fight_wave: TaskForceEncounter
var getaway: PrologueCar
var patrols: Array[PrologueCar] = []
var pursuit := TaskForcePursuit.new()
var car_marker: Label3D
var display: PrologueHUD
var wake_end := 2.19


func _ready() -> void:
	settings.enable_admin = false
	initial_training = 0
	spawn_limit = Rect2(-42,-24,84,90)
	display = PrologueHUD.new()
	hud.free()
	hud = display
	display.alternate_map_title = "Torna a Pine Creek"
	display.offer_prologue = false
	super._ready()
	hero.dodge = HeroDodge.new()
	intelligence.enabled = false
	control.blocked = true
	hero.set_physics_process(false)
	hero.graph.play(&"get_up_front", 0.0, .13)
	wake_end = maxf(2.19, .92 + hero.graph.duration)
	camera.pitch = -.46
	camera.distance = 3.15
	camera.shake = .16
	display.objective = "Riprendi conoscenza"


func _process(delta: float) -> void:
	if control.take(&"pause"):
		commands.append("pause")
	if not paused:
		abilities.update_view(delta)
	display.set_abilities(Vector2(abilities.rage_charge / abilities.rage_capacity,
		abilities.focus_charge / abilities.focus_capacity), abilities.hint if abilities.hint_time > 0 else "")
	display.rage_active = abilities.rage_active
	display.focus_active = abilities.focus_active
	display.refresh(spawner.enemies.size(), hero.claws.state, false, false, hero.graph.current, 0.0,
		hero.health, hero.quad_active)
	display.wake_time = phase_time
	display.wanted = pursuit.level
	display.searching = pursuit.state == TaskForcePursuit.State.SEARCHING
	display.blink = int(phase_time * 5.0) % 2 == 0
	display.can_retry = checkpoint != Checkpoint.NONE
	display.queue_redraw()


func handle(command: String) -> void:
	if command == "prologue_retry":
		if checkpoint != Checkpoint.NONE:
			if paused:
				super.handle("pause")
			restart_after_defeat()
		return
	if command == "pause" or command == "change_map":
		super.handle(command)
		if not paused and phase == Phase.WAKE:
			control.blocked = true
			control.focus()


func _physics_process(delta: float) -> void:
	var batch := commands
	commands = []
	for command in batch:
		handle(command)
	if paused:
		return
	hero.camera_yaw = camera.yaw
	if phase in [Phase.FIGHT, Phase.GET_CAR]:
		if hero.health <= 0.0:
			defeat_time += delta
			if defeat_time > .75:
				restart_after_defeat()
			return
		if hero.position.y < -3.0:
			restart_after_defeat()
			return
	phase_time += delta
	match phase:
		Phase.WAKE:
			hero.graph.tick(delta if phase_time >= .92 else 0.0)
			camera.pitch = lerpf(-.46, -.21, smoothstep(1.0, wake_end, phase_time))
			if phase_time >= wake_end:
				begin_ambush()
		Phase.FIGHT:
			abilities.tick(delta, control)
			tick_fight(delta)
		Phase.GET_CAR:
			tick_get_car()
		Phase.CHASE, Phase.COMPLETE:
			drive_car(delta)
			if getaway.integrity <= 0.0:
				if phase == Phase.COMPLETE:
					getaway.integrity = 100.0
				else:
					restart_after_defeat()
				return
			if phase == Phase.CHASE:
				pursuit.tick(delta, getaway, intelligence)
				if pursuit.state == TaskForcePursuit.State.CLEAR:
					finish_prologue()


func begin_ambush() -> void:
	clear_vehicles()
	spawner.clear()
	intelligence.reset_events()
	set_driver(false)
	reset_player()
	hero.dodge = HeroDodge.new()
	defeat_time = 0.0
	camera.distance = settings.camera_distance
	control.blocked = false
	control.focus()
	phase = Phase.FIGHT
	checkpoint = Checkpoint.AMBUSH
	phase_time = 0.0
	wave_index = 0
	wave_delay = .45
	intelligence.enabled = false
	display.objective = FIGHT_OBJECTIVE
	display.update_input(PrologueHUD.Mode.COMBAT)
	spawn_wave()


func spawn_wave() -> void:
	var squad: Array[SandboxDummy] = []
	for point: Vector3 in TARGETS[wave_index]:
		var heading := EnemyNavigation.planar(point - hero.global_position).normalized()
		squad.append(spawner.spawn_at(point, heading, intelligence.profiles[AGENTS[wave_index]], &"task_force"))
	fight_wave = TaskForceEncounter.new()
	fight_wave.start(squad)


func tick_fight(delta: float) -> void:
	intelligence.enabled = phase_time >= 1.12
	update_combat_hint()
	if not fight_wave.cleared:
		return
	if wave_index == TARGETS.size() - 1:
		begin_escape(false)
	else:
		wave_delay -= delta
		if wave_delay <= 0.0:
			wave_index += 1
			wave_delay = .60
			spawn_wave()


func update_combat_hint() -> void:
	if wave_index == 0:
		if phase_time < 3.8 and not hero.dodge.used:
			display.tutorial = "C  ·  Schiva quando vedi «!»" if control.desktop else "Schiva quando vedi «!»"
		elif hero.claws.state == ClawRig.State.RETRACTED:
			display.tutorial = "Q  ·  Estrai gli artigli" if control.desktop else "Tocca Artigli per estrarli"
		else:
			display.tutorial = ""
	elif wave_index == 1 and not abilities.shown_rage:
		display.tutorial = "R  ·  Rage potenzia attacchi e velocità" if control.desktop else "Tocca Rage per potenziare attacchi e velocità"
	elif wave_index == 2 and not abilities.shown_focus:
		display.tutorial = "F  ·  Focus rallenta e mette in evidenza gli agenti" if control.desktop else "Tocca Focus per rallentare e mettere in evidenza gli agenti"
	else:
		display.tutorial = ""


func begin_escape(retry: bool) -> void:
	clear_vehicles()
	if retry:
		spawner.clear()
		intelligence.reset_events()
		set_driver(false)
		reset_player()
		hero.position = ESCAPE_RESUME
		camera.global_position = hero.global_position + Vector3.UP * 1.13
	intelligence.enabled = false
	abilities.reset()
	fight_wave = null
	defeat_time = 0.0
	control.blocked = false
	control.focus()
	phase = Phase.GET_CAR
	checkpoint = Checkpoint.ESCAPE
	phase_time = 0.0
	getaway = make_car(EXIT_CAR, false)
	for point: Vector3 in PATROL_STARTS:
		var car := make_car(point, true)
		patrols.append(car)
		car.alarm(true, 0.0, SIREN if settings.sound else null)
	car_marker = Label3D.new()
	car_marker.name = "GetawayMarker"
	car_marker.text = "▼  AUTO"
	car_marker.font_size = 44
	car_marker.outline_size = 12
	car_marker.modulate = Color("#ffcd8b")
	car_marker.outline_modulate = Color("#231b20")
	car_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	car_marker.pixel_size = .007
	car_marker.position.y = 2.08
	getaway.add_child(car_marker)
	display.objective = ESCAPE_OBJECTIVE
	display.tutorial = "I rinforzi stanno arrivando" if not retry else ""
	display.update_input(PrologueHUD.Mode.ON_FOOT)


func make_car(point: Vector3, patrol: bool) -> PrologueCar:
	var car := PrologueCar.new()
	car.configure(patrol, control, point, .67 if patrol else 0.0)
	car.name = "TaskForcePatrol" if patrol else "GetawayCar"
	stage.add_child(car, true)
	return car


func tick_get_car() -> void:
	var nearby := can_board_getaway()
	display.update_input(PrologueHUD.Mode.ON_FOOT, nearby)
	var interact := control.take(&"vehicle")
	if nearby:
		display.tutorial = "E  ·  Sali in auto" if control.desktop else "Tocca Sali per guidare"
		if interact:
			begin_chase()
	elif phase_time > 2.6:
		display.tutorial = ""
	for car in patrols:
		car.alarm(true, phase_time, SIREN if settings.sound else null)


func can_board_getaway() -> bool:
	if hero.global_position.distance_squared_to(getaway.global_position) > 16.0:
		return false
	for side in [-1,1]:
		var door := getaway.to_global(Vector3(side * (getaway.span.x*.5+.16),0,.22))
		if hero.global_position.distance_squared_to(door) < 1.65 * 1.65:
			var ray := PhysicsRayQueryParameters3D.create(hero.global_position + Vector3.UP * .85,
				door + Vector3.UP * .85, 1, [getaway.get_rid(), hero.get_rid()])
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				return true
	return false


func begin_chase() -> void:
	car_marker.hide()
	getaway.sit()
	set_driver(true)
	phase = Phase.CHASE
	phase_time = 0.0
	camera.target = getaway
	camera.follow_heading = true
	camera.target_height = maxf(1.0, getaway.span.y * .71)
	camera.collision.exclude = [getaway.get_rid()]
	camera.yaw = getaway.rotation.y
	camera.distance = 5.2 + getaway.span.z * .24
	camera.pitch = -.22
	control.cancel_attack()
	pursuit.start(patrols, getaway.global_position, SIREN if settings.sound else null)
	display.objective = "Semina la Task Force"
	display.tutorial = "Svolta per interrompere il contatto visivo"
	display.update_input(PrologueHUD.Mode.DRIVING)


func set_driver(driving: bool) -> void:
	hero.set_physics_process(not driving)
	hero.set_camera_visibility(not driving)
	hero.harm.set_enabled(not driving)
	hero.collision_layer = 0 if driving else 2
	hero.collision_mask = 0 if driving else 3
	hero.set_meta(&"unavailable", driving)
	if not driving:
		camera.target = hero
		camera.follow_heading = false
		camera.target_height = 1.13
		camera.collision.exclude = []
		camera.distance = settings.camera_distance


func drive_car(delta: float) -> void:
	for action in [&"jump",&"claws",&"attack",&"heavy",&"rage",&"focus_ability",&"vehicle",&"dodge"]:
		control.take(action)
	getaway.drive(delta, control.move_vector(), control.vehicle_brake or Input.is_physical_key_pressed(KEY_SPACE))
	display.car_integrity = getaway.integrity
	display.speed_kmh = roundi(absf(getaway.speed) * 3.6)
	if phase == Phase.CHASE and phase_time > 3.8:
		display.tutorial = ""


func finish_prologue() -> void:
	phase = Phase.COMPLETE
	phase_time = 0.0
	display.objective = "Prologo completato"
	display.tutorial = ""
	prologue_completed.emit()


func clear_vehicles() -> void:
	for car in patrols:
		car.alarm(false, 0.0, null)
		car.queue_free()
	patrols.clear()
	if is_instance_valid(getaway):
		getaway.queue_free()
	getaway = null
	pursuit = TaskForcePursuit.new()


func restart_after_defeat() -> void:
	match checkpoint:
		Checkpoint.AMBUSH: begin_ambush()
		Checkpoint.ESCAPE: begin_escape(true)


func build_arena() -> void:
	super.build_arena()
	for child in stage.get_children():
		if child is StaticBody3D:
			stage.remove_child(child)
			child.free()
	var world := stage.find_children("*", "WorldEnvironment", false, false)[0] as WorldEnvironment
	var sky := world.environment.sky.sky_material as ProceduralSkyMaterial
	sky.sky_top_color = Color("#3d4968")
	sky.sky_horizon_color = Color("#bd9189")
	sky.ground_horizon_color = Color("#747488")
	world.environment.ambient_light_color = Color("#bfc8ed")
	world.environment.ambient_light_energy = .66
	world.environment.fog_light_color = Color("#8f899e")
	world.environment.fog_density = .006
	main_light.light_color = Color("#efb489")
	main_light.light_energy = .77
	stage_color = Color("#697080")
	var asphalt := surface(Color("#333744"))
	var trim := surface(Color("#525b66"))
	var steel := surface(Color("#4b596a"))
	var cargo := surface(Color("#584c50"))
	var yellow := surface(Color("#b8a074"))
	block("Pavimentazione", Vector3(0,-.22,21), Vector3(86,.44,92), 0.0, asphalt)
	for sign in [-1,1]:
		block("Muro perimetrale",Vector3(sign*42.7,1.3,21),Vector3(.60,2.6,92),0.0,trim)
		block("Muro perimetrale",Vector3(0,1.3,21+sign*45.7),Vector3(86,2.6,.60),0.0,trim)
		block("Parete del deposito",Vector3(sign*8.15,2.2,-2.8),Vector3(.50,4.4,14.4),0.0,steel)
		block("Riparo",Vector3(sign*4.52,.62,-3.3),Vector3(1.70,1.24,2.0),0.0,cargo)
		block("Pilastro",Vector3(sign*6.6,1.9,5.75),Vector3(.63,3.8,.78),0.0,trim)
		stripe(Vector3(sign*6.2,.013,-.6),Vector3(.09,.016,12.5),yellow)
	block("Parete di fondo",Vector3(0,2.2,-10.0),Vector3(16.7,4.4,.53),0.0,steel)
	block("Trave uscita",Vector3(0,4.0,5.75),Vector3(13.72,.38,.76),0.0,steel)
	block("Magazzino ovest",Vector3(-17,2.25,17.0),Vector3(15,4.5,12),0.0,cargo)
	block("Officina",Vector3(0,2.55,28.2),Vector3(13.2,5.1,13),0.0,steel)
	block("Terminal merci",Vector3(21,3.0,28.8),Vector3(12.0,6.0,15.2),0.0,cargo)
	block("Container nord",Vector3(-18,1.8,46.6),Vector3(15.6,3.6,11.0),0.0,steel)
	block("Deposito nord",Vector3(13,2.8,48.5),Vector3(11.6,5.6,13.2),0.0,steel)
	for z in range(10,65,4):
		stripe(Vector3(10.73,.014,z),Vector3(.12,.018,1.75),yellow)
		stripe(Vector3(-7.3,.014,z),Vector3(.10,.018,1.55),yellow)
	for x in range(-38,40,4):
		stripe(Vector3(x,.015,56.9),Vector3(1.55,.018,.10),yellow)
	for i in 3:
		stripe(Vector3(EXIT_CAR.x + (i-1)*.86,.016,EXIT_CAR.z-2.0),Vector3(.38,.02,.14),yellow)
	add_yard_light(Vector3(0,3.52,-2.5), Color("#e3bc9c"), 11.4)
	add_yard_light(Vector3(5.93,3.32,6.45), Color("#ffb772"), 12.0)
	add_yard_light(Vector3(9.39,3.90,15.2), Color("#a5c4ff"), 13.0)


func stripe(point: Vector3, dimensions: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh.material = material
	var paint := MeshInstance3D.new()
	paint.mesh = mesh
	paint.position = point
	paint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(paint)


func add_yard_light(point: Vector3, color: Color, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = point
	light.light_color = color
	light.light_energy = 1.6
	light.omni_range = reach
	stage.add_child(light)
