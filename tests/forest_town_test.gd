extends SceneTree

var town: Node
var hero: SandboxHero
var control: SandboxInput
var failures := PackedStringArray()
var walking_distance := 0.0
var tour_touch := false

const TOUR := [
	Vector2(1,-25),Vector2(8.7,-25),Vector2(7.5,-22.3),
	Vector2(7.5,-15.0),Vector2(8.0,-12.35),Vector2(0,-12.35),
	Vector2(-9.0,-12.4),Vector2(-12.9,-12.35),Vector2(-17.7,-12.2),
	Vector2(-19.9,-14.5),Vector2(-20.6,-17.7),Vector2(-23.6,-21.0),
	Vector2(-27.9,-15),Vector2(-30.8,-7),Vector2(-29.7,2),Vector2(-27.1,10.2),
	Vector2(-25.0,18.1),Vector2(-20.0,25),Vector2(-14.0,28),Vector2(-8.8,29.8),
	Vector2(0,30),Vector2(0,-20),Vector2(1,-36),
]

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func check(result: bool, label: String) -> void:
	print(("PASS " if result else "FAIL ")+label)
	if not result:
		failures.append(label)

func go_to(goal: Vector2, tick_budget := 900) -> bool:
	for i in tick_budget:
		var place := Vector2(hero.position.x,hero.position.z)
		var heading := goal-place
		if heading.length()<.40:
			return true
		var local := Vector3(heading.x,0,heading.y).rotated(Vector3.UP,-town.camera.yaw)
		var analog := -Vector2(local.x,local.z).normalized()*minf(1.0,heading.length()+.46)
		if tour_touch:
			if i%3==0:
				drag_joystick(analog)
		else:
			control.stick = analog
		await physics_frame
		walking_distance += Vector2(hero.position.x,hero.position.z).distance_to(place)
	return false

func touch(point: Vector2, index: int, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func drag_joystick(analog: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 4
	event.position = town.hud.joy_home+analog.normalized()*61.0*(.13+.87*analog.length())
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func part_route(npc: bool) -> void:
	town.reset_player()
	if npc:
		town.handle("town_occupants")
		town.settings.low_power = true
		town.apply_power_mode()
		town.apply_town_render_profile()
		for enemy: SandboxDummy in town.spawner.enemies:
			enemy.low_power = true
		control.desktop = false
		town.hud.desktop = false
		tour_touch = true
		touch(town.hud.joy_home,4,true)
	await frames(9)
	var success := true
	for marker in TOUR:
		var reached := await go_to(marker,2400 if marker.y==-20 else 850)
		if not reached:
			check(false,"tour reached %s (actual %s)"%[marker,hero.position])
			success = false
			break
	control.stick = Vector2.ZERO
	if tour_touch:
		touch(town.hud.joy_home,4,false)
		tour_touch = false
	check(success and hero.position.distance_to(town.home)<.6,
		"road, forecourt, cabin lane, woodland loop and return (%s)"%("NPC, low power and touch drag" if npc else "empty"))
	print("WALKED_METRES %.2f" % walking_distance)

func route_ai() -> void:
	town.spawner.clear()
	hero.reset_at(Vector3(-13.8,.035,-1.7))
	await frames(7)
	var left := Vector3(-23.3,.03,-1.7)
	var point := Vector3(-13.9,.03,-1.7)
	var route: PackedVector3Array = town.intelligence.route(left,point)
	check(route.size()>=4 and route[-1].distance_to(point)<.82
		and not town.intelligence.clear_sight(left+Vector3.UP,point+Vector3.UP),
		"connected navmesh routes around solid cabin, with no visibility through it")
	town.spawner.spawn_at(left,Vector3.LEFT,town.intelligence.profiles[&"brawler"],&"hostile")
	var enemy: SandboxDummy = town.spawner.enemies[0]
	var memory := enemy.brain.memory
	enemy.brain.sense_left = 100.0
	memory.remember_sight(hero,town.intelligence.simulation_time)
	memory.visible = false
	enemy.brain.lost_position = point
	enemy.brain.search_heading = Vector3.RIGHT
	var starting_position := enemy.global_position
	await frames(320)
	check(enemy.global_position.distance_to(starting_position)>2.0 and enemy.is_on_floor(),
		"brawler advances to last known position around obstacle")
	check(enemy.brain.lost_position.distance_to(point)<.20 or not is_instance_valid(memory.target),
		"occluded target search uses last confirmed position")
	town.spawner.clear()

func collision_course() -> void:
	town.spawner.clear()
	hero.reset_at(Vector3(0,.035,27.0))
	town.camera.yaw = 0.0
	control.touch_running = true
	control.stick = Vector2.UP
	var sprint_peak := 0.0
	await frames(9)
	for i in 280:
		await physics_frame
		sprint_peak = maxf(sprint_peak,EnemyNavigation.planar(hero.get_real_velocity()).length())
	control.stick = Vector2.ZERO
	control.touch_running = false
	check(hero.global_position.z<44.3 and is_finite(hero.position.y)
		and hero.is_on_floor() and sprint_peak>6.0,"road closure stops a high speed sprint without passing through (%s, peak %.2f)" % [hero.position,sprint_peak])
	town.reset_player()
	hero.reset_at(Vector3(15.55,.035,-20.3))
	town.camera.yaw = -PI*.5
	town.camera.global_position = hero.position+Vector3.UP*1.13
	await frames(35)
	check(town.camera.actual_distance>.5 and town.camera.actual_distance<2.0,
		"third person camera remains valid beside market wall")

func feral_contacts() -> void:
	town.spawner.clear()
	town.intelligence.enabled = false
	for sharp in [false,true]:
		for target_present in [false,true]:
			town.spawner.clear()
			hero.reset_at(Vector3(-.6,.035,-30))
			town.camera.yaw = 0.0
			control.stick = Vector2.ZERO
			control.touch_running = false
			if sharp:
				control.push(&"claws")
				await frames(34)
			control.stick = Vector2.UP
			control.touch_running = true
			await frames(154)
			var enemy: SandboxDummy
			if target_present:
				var profile: EnemyProfile = town.intelligence.profiles[&"training"]
				town.spawner.spawn_at(hero.global_position+Vector3(0,0,2.35),Vector3.BACK,profile,&"neutral")
				enemy = town.spawner.enemies.back()
			var impacts := [0]
			var count := func(_p: Vector3,_heavy: bool,_sharp: bool): impacts[0] += 1
			hero.combat.impact.connect(count)
			control.push(&"heavy")
			await frames(3)
			var clip := &"claw_sprint_heavy" if sharp else &"unarmed_sprint_heavy"
			var selected := hero.combat.active_name==clip
			await frames(51)
			hero.combat.impact.disconnect(count)
			var valid: bool = impacts[0]==int(target_present)
			if target_present:
				valid = valid and not enemy.last_contact_zone.is_empty()
			check(selected and valid,"%s %s" % [clip,"has one localized impact" if target_present else "misses without a phantom impact"])
	town.intelligence.enabled = true
	town.spawner.clear()
	town.reset_player()

func waves_test() -> void:
	town.reset_player()
	town.admin = true
	town.handle("town_waves")
	town.admin = false
	await frames(100)
	check(town.waves.number==1 and town.waves.members.size()==2,"first wave is two opponents")
	for member: SandboxDummy in town.waves.members:
		member.receive_hit(999,Vector3(0,0,2.2),member.global_position+Vector3.UP,town.intelligence.next_event())
	await frames(128)
	check(town.waves.number==2 and town.waves.members.size()==4 and town.spawner.enemies.size()==4,
		"after the last defeat, next wave spawns four and retires the previous bodies")
	town.handle("reset")
	check(not town.waves.active and town.waves.number==0 and town.spawner.enemies.is_empty(),"reset cancels the wave and clears enemies")

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://scenes/forest_town/forest_town.tscn")
	await scene_changed
	town = current_scene
	hero = town.hero
	control = town.control
	town.settings.sound = false
	town.settings.effects = false
	town.intelligence.attacks_enabled = false
	await frames(12)
	check(town.intelligence.navigation_ready and town.intelligence.region.navigation_mesh.get_polygon_count()>30,
		"town navigation baked from collision shapes")
	await part_route(false)
	await part_route(true)
	control.desktop = false
	town.hud.desktop = false
	town.reset_player()
	var joystick: Vector2 = town.hud.joy_home+Vector2.UP*55
	touch(joystick,1,true)
	await frames(40)
	check(hero.position.distance_to(town.home)>.65,"simulated touch moves in the town")
	var admin: Rect2 = town.hud.at[&"admin"]
	touch(admin.get_center(),2,true)
	await frames(4)
	check(town.admin and control.blocked and control.stick==Vector2.ZERO,"admin while holding touch joystick")
	touch(joystick,1,false)
	touch(admin.get_center(),2,false)
	town.handle("admin")
	await route_ai()
	await collision_course()
	await feral_contacts()
	town.reset_player()
	await frames(7)
	town.admin = true
	town.handle("spawn_all_types")
	var keys := {}
	var separate := true
	for enemy: SandboxDummy in town.spawner.enemies:
		keys[enemy.profile.key] = true
		for other: SandboxDummy in town.spawner.enemies:
			if enemy!=other and enemy.position.distance_squared_to(other.position)<.79:
				separate = false
	check(keys.size()==8 and separate,"town spawns eight different types without overlaps outside the old arena bounds")
	town.spawner.clear()
	await waves_test()
	town.handle("pause")
	town.handle("change_map")
	await scene_changed
	check(current_scene.scene_file_path=="res://scenes/sandbox/sandbox.tscn" and not paused,
		"pause switches to the still-playable original arena")
	quit(0 if failures.is_empty() else 1)
