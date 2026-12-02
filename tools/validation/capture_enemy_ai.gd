extends SceneTree

var arena: Node3D
var actor: SandboxHero
var enemy: SandboxDummy
var review := Camera3D.new()
var output := "/tmp/alpha-enemy-review"
var label := ""
var take := "profiles"
var selected := PackedStringArray()
var frame := 0
var orbit := -.68
var focus_height := .84
var focus_distance := 3.15

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int, record := true) -> void:
	var record_current := record and (selected.is_empty() or label in selected)
	for i in count:
		await physics_frame
		if review.current:
			var center := actor.global_position
			var height := focus_height
			if is_instance_valid(enemy):
				center = enemy.global_position
				if enemy.ragdoll.running:
					center = enemy.ragdoll.bodies[0].global_position
					height = .40
			var focus := center+Vector3.UP*height
			review.global_position = focus+Vector3(sin(orbit)*focus_distance,.48,cos(orbit)*focus_distance)
			review.look_at(focus)
		if record_current and i%2==0:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.save_jpg("%s/%s/frame-%05d.jpg" % [output,label,frame],.93)
			frame += 1

func start(key: String) -> void:
	label = key
	frame = 0
	DirAccess.make_dir_recursive_absolute(output.path_join(label))
	arena.handle("reset")
	arena.intelligence.enabled = true
	arena.intelligence.weapons_enabled = true
	arena.intelligence.fear_enabled = true
	arena.intelligence.attacks_enabled = true
	arena.hud.visible = true
	actor.set_camera_visibility(true)
	arena.camera.set_physics_process(true)
	arena.camera.camera.make_current()
	enemy = null

func spawn(key: StringName, relative: Vector3, team := &"hostile") -> void:
	arena.spawner.spawn(1,key,team)
	enemy = arena.spawner.enemies[-1]
	enemy.position = actor.position+relative
	enemy.rotation.y = PI
	enemy.infinite = true

func section(key: String, angle: float, distance := 3.15, height := .84) -> void:
	label = key
	frame = 0
	DirAccess.make_dir_recursive_absolute(output.path_join(label))
	orbit = angle
	focus_distance = distance
	focus_height = height
	review.make_current()
	arena.hud.hide()

func hit(zone: StringName, force: float, direction: Vector3, kind := &"fist") -> void:
	var skeleton := enemy.graph.skeleton
	var point := skeleton.to_global(skeleton.get_bone_global_pose(skeleton.find_bone(zone)).origin)
	enemy.receive_hit(8,force*direction.normalized(),point,arena.intelligence.next_event(),zone,kind,actor)

func profiles() -> void:
	for row in [["brawler",.62,3.8,300],["brute",-.57,3.75,320],["runner",.86,3.4,260],["gunner",.82,5.1,360]]:
		if not selected.is_empty() and row[0] not in selected and not (row[0]=="gunner" and "gunner-side" in selected):
			continue
		start(row[0])
		await frames(9,false)
		spawn(StringName(row[0]),Vector3(row[1],0,row[2]))
		await frames(int(row[3]))
		if row[0]=="gunner":
			section("gunner-side",-1.27,3.25)
			await frames(210)
	if selected.is_empty() or "mixed" in selected:
		start("mixed")
		await frames(9,false)
		arena.spawner.mixed(10)
		await frames(380)

func groups() -> void:
	if selected.is_empty() or "factions" in selected or "tribune" in selected:
		start("factions")
		await frames(9,false)
		arena.spawner.rivals(20)
		arena.camera.yaw = .25
		await frames(440)
		section("tribune",-.93,4.35,1.08)
		enemy = arena.spawner.enemies[1]
		await frames(210)
	if selected.is_empty() or "quadruped" in selected or "quadruped-side" in selected:
		start("quadruped")
		await frames(12,false)
		arena.control.stick = Vector2.UP
		arena.control.touch_running = true
		arena.control.push(&"quad")
		enemy = null
		await frames(110)
		section("quadruped-side",-PI*.5,2.95,.77)
		await frames(105)

func reactions() -> void:
	start("setup")
	await frames(12,false)
	spawn(&"brawler",Vector3(.2,.0,1.22),&"neutral")
	arena.intelligence.enabled = false
	enemy.rotation.y = 0
	arena.camera.set_physics_process(false)
	actor.set_camera_visibility(false)
	await frames(15,false)
	section("shoulder",-.33,2.67,.88)
	await frames(15)
	hit(&"Clavicle_L",3.04,Vector3(.50,.11,-1),&"claw")
	await frames(174)
	if selected==PackedStringArray(["shoulder"]):
		return
	section("leg-stumble",-1.03)
	await frames(15)
	hit(&"Thigh_R",3.14,Vector3(.27,.20,-1))
	await frames(100)
	section("ragdoll-get-up",.92,3.4,.78)
	await frames(18)
	hit(&"Chest",5.45,Vector3(.64,.10,-1))
	await frames(285)
	section("collapse",.72,3.06,.77)
	enemy.state = SandboxDummy.State.HIT_REACTION
	enemy.scripted_collapse = true
	enemy.elapsed = 0.0
	enemy.graph.play(&"npc_collapse",.11,.15)
	await frames(165)
	start("fear-prep")
	await frames(9,false)
	spawn(&"coward",Vector3(0,0,3.8))
	arena.intelligence.attacks_enabled = false
	enemy.brain.morale.value = .31
	section("flee",-1.14,3.55)
	await frames(180)
	enemy.position = actor.position+Vector3(.06,0,1.16)
	enemy.rotation.y = PI
	enemy.brain.facing = Vector3.FORWARD
	enemy.brain.morale.value = .02
	enemy.brain.phase_left = 0.0
	section("surrender",-.38,3.0,.95)
	await frames(165)

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			output = argument.get_slice("=",1)
		elif argument.begins_with("--take="):
			take = argument.get_slice("=",1)
		elif argument.begins_with("--only="):
			selected = argument.get_slice("=",1).split(",")
	arena = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(arena)
	actor = arena.hero
	arena.settings.sound = false
	root.add_child(review)
	review.fov = 48
	if take=="profiles":
		await profiles()
	elif take=="groups":
		await groups()
	else:
		await reactions()
	quit()
