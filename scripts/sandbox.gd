extends Node3D

const WorldSubtitles := preload("res://scripts/ui/cemento_subtitles.gd")
var ambient_subtitles: Control

@export var settings := SandboxTuning.new()
const PlayerAbilities := preload("res://scripts/abilities/player_abilities.gd")
const HOME := Vector3(0,0.035,-1.7)
var home := HOME
var home_yaw := 0.0
var spawn_limit := Rect2(-24, -24, 48, 48)
var initial_training := 3
var alternative_scene := "res://scenes/island/unhinged.tscn"
var control := SandboxInput.new()
var hero := SandboxHero.new()
var abilities := PlayerAbilities.new()
var camera := OrbitCamera.new()
var spawner := DummySpawner.new()
var hud := SandboxHUD.new()
var feedback := ImpactFeedback.new()
var debug := SandboxDebug.new()
var intelligence := EnemyWorld.new()
var defeat_time := .0
var wave_number := 0
var wave_state := 0 # 0 sandbox, 1 countdown, 2 fighting, 3 game over
var wave_time := 0.0
var wave_pending := 0
var wave_spawned := 0
var wave_saved := {}
var wave_previous_options := Vector3.ZERO
var main_light: DirectionalLight3D
var stage := Node3D.new()
var commands: Array[String] = []
var admin := false
var paused := false
var show_fps := false
var show_animation := false
var admin_enabled := true
var scene_initializing := false
var stage_color := Color("#60717c")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	admin_enabled = settings.enable_admin and (OS.is_debug_build() or OS.has_feature("editor"))
	stage.name = "Arena"
	stage.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(stage)
	scene_initializing=true
	await build_arena()
	scene_initializing=false
	if settings.low_power:
		apply_power_mode()
	control.name = "Input"
	add_child(control)
	hero.name = "Player"
	hero.position = home
	hero.rotation.y = home_yaw
	stage.add_child(hero)
	hero.setup(control,settings)
	stage.add_child(camera)
	camera.setup(hero,control,settings)
	camera.yaw = home_yaw
	stage.add_child(intelligence)
	intelligence.setup(hero,stage)
	stage.add_child(abilities)
	abilities.setup(hero,intelligence,camera.camera,settings)
	stage.add_child(spawner)
	spawner.setup(hero,settings,intelligence)
	spawner.bounds = spawn_limit
	hero.combat.targets = spawner
	intelligence.playable_bounds = spawn_limit
	stage.add_child(feedback)
	feedback.setup(camera,settings)
	stage.add_child(debug)
	debug.setup(hero,spawner)
	hud.name = "HUD"
	add_child(hud)
	hud.setup(control,admin_enabled,settings.touch_run_toggle,intelligence,settings.max_enemies,settings.aim_assist)
	if not hud.has_method("set_subtitle"):
		ambient_subtitles=WorldSubtitles.new()
		hud.add_child(ambient_subtitles)
		hud.resized.connect(layout_ambient_subtitles)
		layout_ambient_subtitles()
	hud.command.connect(func(item: String): commands.append(item))
	hero.stepped.connect(feedback.step)
	hero.touched_down.connect(feedback.landing)
	hero.combat.hit_confirmed.connect(feedback.confirmed_hit)
	hero.combat.swing.connect(feedback.attack_swing)
	hero.combat.blade_arc.connect(feedback.blade_arc)
	hero.combat.wall_contact.connect(feedback.wall)
	hero.combat.trace.connect(debug.trace)
	hero.claws.metal.connect(func(): feedback.weapon(hero.global_position))
	spawner.spawned.connect(abilities.add_enemy)
	spawner.spawned.connect(func(enemy: SandboxDummy): enemy.landed.connect(feedback.fall))
	intelligence.fired.connect(feedback.pulse)
	intelligence.impacted.connect(feedback.npc_contact)
	hero.stepped.connect(func(point: Vector3,load: float): intelligence.sound(&"step",point,lerpf(2.6,6.7,load),hero))
	hero.touched_down.connect(func(point: Vector3,speed: float): intelligence.sound(&"landing",point,3.8+speed*.28,hero))
	hero.claws.metal.connect(func(): intelligence.sound(&"claws",hero.global_position,6.2,hero))
	hero.combat.impact.connect(func(point: Vector3,_heavy: bool,_sharp: bool): intelligence.sound(&"impact",point,6.3,hero))
	hero.combat.wall_contact.connect(func(point: Vector3,_sharp: bool): intelligence.sound(&"impact",point,4.4,hero))
	if initial_training > 0 and "--empty" not in OS.get_cmdline_user_args():
		commands.append("spawn:%d" % initial_training)

func _process(delta: float) -> void:
	if scene_initializing: return
	if control.take(&"admin") and admin_enabled:
		commands.append("admin")
	if control.take(&"lab") and admin_enabled and get_tree().current_scene==self:
		commands.append("lab")
	if control.take(&"pause"):
		commands.append("pause")
	if not paused:
		abilities.update_view(delta)
	hud.set_abilities(Vector2(abilities.rage_charge / abilities.rage_capacity,
		abilities.focus_charge / abilities.focus_capacity), abilities.hint if abilities.hint_time > 0.0 else "")
	hud.refresh(spawner.enemies.size(), hero.claws.state, show_fps, show_animation,
		hero.graph.current, hero.graph.speed_blend, hero.health,hero.quad_active)
	hud.set_wave_status(wave_status())
	if is_instance_valid(ambient_subtitles):
		ambient_subtitles.set_suppressed(admin or paused)

func layout_ambient_subtitles() -> void:
	if is_instance_valid(ambient_subtitles):
		ambient_subtitles.set_layout(hud.safe_margin,74.0 if hud.desktop else 96.0)

func show_subtitle(line: String,speaker := "") -> void:
	if hud.has_method("set_subtitle"):
		hud.set_subtitle(line,speaker)
	elif is_instance_valid(ambient_subtitles):
		layout_ambient_subtitles()
		ambient_subtitles.set_line(line,speaker)


func _physics_process(delta: float) -> void:
	if scene_initializing: return
	if not commands.is_empty():
		var batch := commands
		commands = []
		for cmd in batch:
			handle(cmd)
	if not paused and not admin and wave_state!=3 and hero.health>0.0:
		abilities.tick(delta,control)
	else:
		control.take(&"rage")
		control.take(&"focus_ability")
	if wave_state!=0:
		if not paused and not admin:
			tick_waves(delta)
	elif hero.health<=0.0 and not paused:
		defeat_time += delta
		if defeat_time>.75:
			reset_player()
			defeat_time = 0.0
	if hero.position.y < -3.0:
		if wave_state in [1,2]:
			hero.health = 0.0
			finish_waves()
		elif wave_state==0:
			reset_player()
	hero.camera_yaw = camera.yaw

func handle(cmd: String) -> void:
	if cmd=="main_menu":
		if paused and get_tree().current_scene==self:
			get_tree().paused=false
			Engine.time_scale=1.0
			get_tree().call_deferred(&"change_scene_to_file","res://scenes/story/cemento_main_menu.tscn")
		return
	if cmd == "play_prologue" and paused and get_tree().current_scene == self:
		get_tree().paused = false
		Engine.time_scale = 1.0
		get_tree().call_deferred(&"change_scene_to_file", "res://scenes/prologue/prologue.tscn")
		return
	if cmd=="change_map":
		if paused and get_tree().current_scene==self:
			get_tree().paused = false
			Engine.time_scale = 1.0
			get_tree().call_deferred(&"change_scene_to_file",alternative_scene)
		return
	if wave_state!=0 and (cmd.begins_with("spawn:") or cmd.get_slice(":",0) in ["rivals","mixed","difficulty","ai"] or cmd in ["spawn_all_types","restore","infinite","recovery","physical","recenter"]):
		return
	if cmd.begins_with("spawn:"):
		var parts := cmd.split(":")
		var archetype := StringName(parts[2]) if parts.size()>2 else &"training"
		var faction := StringName(parts[3]) if parts.size()>3 else &""
		spawner.spawn(clampi(int(parts[1]),1,settings.max_enemies),archetype,faction)
		return
	var command_type := cmd.get_slice(":",0)
	if command_type=="aim_assist":
		if admin_enabled and admin:
			settings.aim_assist = clampf(float(cmd.get_slice(":",1)),0.0,1.0)
		return
	if command_type in ["rivals","mixed","difficulty","ai"]:
		if not admin_enabled:
			return
		var setting := cmd.get_slice(":",1)
		match command_type:
			"rivals": spawner.rivals(clampi(int(setting),2,settings.max_enemies))
			"mixed": spawner.mixed(clampi(int(setting),1,settings.max_enemies))
			"difficulty": intelligence.difficulty = clampi(int(setting),0,3)
			"ai":
				var active := cmd.get_slice(":",2)=="1"
				if setting=="debug_ai":
					debug.draw_ai = active
				elif setting=="debug_nav":
					debug.draw_nav = active
				elif setting in ["enabled","navigation_only","attacks_enabled","weapons_enabled","fear_enabled","variation_enabled"]:
					intelligence.set(setting,active)
		return
	match cmd:
		"spawn_all_types":
			if admin_enabled and admin:
				spawner.spawn_all_types()
			return
		"ai_menu":
			if admin and admin_enabled:
				hud.ai_menu_open = not hud.ai_menu_open
				hud.show_panels(admin,paused)
			return
		"damage_lab":
			enter_lab("res://scenes/damage_lab/damage_lab.tscn")
			return
		"lab":
			enter_lab("res://scenes/combat_lab/combat_lab.tscn")
			return
		"admin":
			if admin_enabled and not paused:
				admin = not admin
		"pause":
			paused = not paused
			admin = false
			get_tree().paused = paused
		"waves_start":
			if admin_enabled and admin:
				start_waves()
				admin = false
		"waves_stop":
			if admin_enabled and admin:
				stop_waves()
		"remove":
			if wave_state!=0:
				stop_waves()
			else:
				spawner.clear()
		"reset":
			if wave_state!=0:
				stop_waves()
			spawner.clear()
			intelligence.reset_events()
			reset_player()
			Engine.time_scale = 1.0
			spawner.infinite = false
			spawner.physical = true
			spawner.can_recover = true
			hud.restore_options()
		"recenter": reset_player()
		"restore":
			for enemy in spawner.enemies:
				enemy.restore()
		"infinite": spawner.infinite = not spawner.infinite
		"recovery": spawner.can_recover = not spawner.can_recover
		"physical": spawner.physical = not spawner.physical
		"quarter": Engine.time_scale = 0.25
		"half": Engine.time_scale = 0.50
		"normal": Engine.time_scale = 1.0
		"fps": show_fps = not show_fps
		"animation": show_animation = not show_animation
		"hitboxes": debug.draw_hurt = not debug.draw_hurt
		"colliders": debug.draw_colliders = not debug.draw_colliders
		"trajectories": debug.draw_paths = not debug.draw_paths
		"power":
			settings.low_power = not settings.low_power
			apply_power_mode()
			for enemy in spawner.enemies:
				enemy.low_power = settings.low_power
	spawner.apply_options()
	var blocked := paused or admin or wave_state==3
	if control.blocked != blocked:
		control.blocked = blocked
		if control.blocked:
			hero.combat.clear_intent()
		control.stick = Vector2.ZERO
		control.looking = Vector2.ZERO
		control.cancel_attack()
		for action in [&"jump", &"claws"]:
			control.pending.erase(action)
		control.focus()
	hud.show_panels(admin,paused)

func start_waves() -> void:
	if wave_state!=0:
		stop_waves()
	wave_saved = {"enabled":intelligence.enabled,"navigation_only":intelligence.navigation_only,
		"attacks_enabled":intelligence.attacks_enabled,"weapons_enabled":intelligence.weapons_enabled,
		"fear_enabled":intelligence.fear_enabled,"difficulty":intelligence.difficulty}
	wave_previous_options = Vector3(float(spawner.infinite),float(spawner.physical),float(spawner.can_recover))
	spawner.clear()
	intelligence.reset_events()
	reset_player()
	intelligence.enabled = true
	intelligence.navigation_only = false
	intelligence.attacks_enabled = true
	intelligence.weapons_enabled = true
	intelligence.fear_enabled = false
	spawner.infinite = false
	spawner.physical = true
	spawner.can_recover = true
	Engine.time_scale = 1.0
	wave_number = 1
	prepare_wave()

func prepare_wave() -> void:
	wave_state = 1
	wave_time = 3.0
	wave_pending = mini(settings.max_enemies, mini(18,3+2*(wave_number-1)))
	wave_spawned = 0
	intelligence.difficulty = mini(3,1+int((wave_number-1)/2.0))

func wave_archetype(index: int) -> StringName:
	var roster: Array[StringName] = [&"brawler"]
	if wave_number>=2:
		roster.append(&"runner")
	if wave_number>=3:
		roster.append(&"gunner")
	if wave_number>=4:
		roster.append(&"brute")
	if wave_number>=5:
		roster.append(&"guard")
	if wave_number>=6:
		roster.append(&"guard_armed")
	return roster[(index+wave_number-1)%roster.size()]

func tick_waves(delta: float) -> void:
	if wave_state==3:
		return
	if hero.health<=0.0:
		finish_waves()
		return
	wave_time = maxf(0.0,wave_time-delta)
	if wave_state==1:
		if wave_time>0.0:
			return
		wave_state = 2
	if wave_pending>0 and wave_time<=0.0:
		var key := wave_archetype(wave_spawned)
		var angle := float(wave_spawned)*2.39996323
		var heading := Vector3(sin(angle),0.0,cos(angle))
		var origin := hero.global_position
		origin.y = hero.global_position.y
		var count := spawner.spawn(1,key,&"hostile",origin+heading*3.0,heading)
		if count==0:
			count = spawner.spawn(1,key,&"hostile",origin,heading)
		if count==0:
			count = spawner.spawn(1,key,&"hostile",home,heading)
		if count>0:
			var enemy: SandboxDummy = spawner.enemies[-1]
			enemy.max_health *= 1.0+.08*float(wave_number-1)
			enemy.health = enemy.max_health
			wave_pending -= 1
			wave_spawned += 1
		wave_time = .16 if count>0 else .45
	if wave_pending==0 and wave_alive()==0:
		spawner.clear()
		intelligence.reset_events()
		wave_number += 1
		prepare_wave()

func wave_alive() -> int:
	var remaining := 0
	for enemy in spawner.enemies:
		if is_instance_valid(enemy) and enemy.health>0.0:
			remaining += 1
	return remaining

func wave_status() -> String:
	match wave_state:
		1: return "ONDATA %d  ·  INIZIO TRA %d" % [wave_number,ceili(wave_time)]
		2: return "ONDATA %d  ·  %d NEMICI RIMASTI" % [wave_number,wave_alive()+wave_pending]
		3: return "GAME OVER  ·  ONDATA %d  ·  ADMIN: RIAVVIA" % wave_number
	return ""

func finish_waves() -> void:
	wave_state = 3
	intelligence.enabled = false
	control.blocked = true
	control.stick = Vector2.ZERO
	control.cancel_attack()
	hero.combat.clear_intent()
	control.focus()

func stop_waves() -> void:
	if wave_state==0:
		return
	spawner.clear()
	intelligence.reset_events()
	for key in wave_saved:
		intelligence.set(key,wave_saved[key])
	spawner.infinite = wave_previous_options.x>0.0
	spawner.physical = wave_previous_options.y>0.0
	spawner.can_recover = wave_previous_options.z>0.0
	wave_saved.clear()
	wave_number = 0
	wave_state = 0
	wave_pending = 0
	wave_time = 0.0
	reset_player()

func apply_power_mode() -> void:
	Engine.max_fps = 30 if settings.low_power else 60
	get_viewport().scaling_3d_scale = .76 if settings.low_power else 1.0
	main_light.directional_shadow_max_distance = 23.0 if settings.low_power else 36.0

func enter_lab(path: String) -> void:
	if admin_enabled and get_tree().current_scene==self:
		get_tree().paused = false
		control.blocked = true
		control.cancel_attack()
		control.focus()
		get_tree().call_deferred(&"change_scene_to_file",path)

func reset_player() -> void:
	for enemy in spawner.enemies:
		if enemy.global_position.distance_squared_to(home) < 0.60:
			spawner.despawn(enemy)
			break
	abilities.reset()
	hero.reset_at(home)
	hero.rotation.y = home_yaw
	# A respawn is a fresh start: ignore movement and actions from fingers still down.
	hud.release_all()
	control.discard_transient()
	control.touch_running = false
	camera.reset_shot(home+Vector3.UP*camera.target_height,home_yaw,-.21)

func build_arena() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var atmosphere := ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("#70899f")
	atmosphere.sky_horizon_color = Color("#b4c6ce")
	atmosphere.ground_horizon_color = Color("#a0b0bb")
	atmosphere.ground_bottom_color = Color("#65747e")
	atmosphere.sun_angle_max = 0.0
	sky.sky_material = atmosphere
	environment.sky = sky
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 1.55
	environment.tonemap_exposure = 0.91
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#dce8f6")
	environment.ambient_light_energy = 0.46
	environment.fog_enabled = true
	environment.fog_light_color = Color("#a4b8c5")
	environment.fog_density = 0.010
	world.environment = environment
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	main_light = sun
	sun.rotation_degrees = Vector3(-49,-121,0)
	sun.light_energy = 0.56
	sun.light_color = Color("#fff4e7")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 36
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.2
	sun.shadow_normal_bias = 2.6
	sun.shadow_bias = 0.18
	stage.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-26,95,0)
	fill.light_energy = 0.23
	fill.light_color = Color("#c4dfff")
	stage.add_child(fill)
	var grid := ShaderMaterial.new()
	grid.shader = preload("res://assets/arena_grid.gdshader")
	block("Ground",Vector3(0,-.24,0),Vector3(50,.48,50),0,grid)
	var outer := surface(Color("#788a96"))
	for side in [-1,1]:
		block("Boundary",Vector3(0,.15,side*24.92),Vector3(50,.30,.16),0,outer)
		block("Boundary",Vector3(side*24.92,.15,0),Vector3(.16,.30,50),0,outer)
	block("Test wall",Vector3(-8.1,1.37,7.65),Vector3(7.5,2.74,.47))
	block("Landing platform",Vector3(-10.5,.57,2.3),Vector3(4.5,1.14,3.8))
	block("Incline",Vector3(-10.5,.474,-1.155),Vector3(3.35,.20,3.40),-.342)
	for i in 3:
		block("Step %d" % (i+1),Vector3(-15.3,.16*(i+1),.85+i*.88),Vector3(3.0,.32*(i+1),.88))
	block("Low slab",Vector3(-5.4,.225,1.5),Vector3(1.63,.45,1.90))
	block("Collision block",Vector3(-6.1,.64,4.87),Vector3(1.45,1.28,1.40))
	block("Tall block",Vector3(-13.65,1.12,5.50),Vector3(2.06,2.24,1.85))

func surface(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.84
	return result

func block(label: String, p: Vector3, size: Vector3, angle := 0.0, custom: Material = null) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = p
	body.rotation.x = angle
	body.collision_layer = 1
	body.collision_mask = 0
	stage.add_child(body)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = custom if custom else surface(stage_color)
	mesh.mesh = box
	body.add_child(mesh)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
