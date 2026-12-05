extends SceneTree

var arena: Node
var sounds: Array[String] = []
var issue := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func attack() -> void:
	var p: Vector2 = arena.hud.buttons[&"attack"][0]
	for down in [true,false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 4
		touch.position = p
		touch.pressed = down
		root.push_input(touch,true)

func playing(stream: AudioStream) -> bool:
	for voice: AudioStreamPlayer3D in arena.feedback.voices:
		if voice.playing and voice.stream==stream:
			return true
	return false

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label+" "+str(sounds))
	issue += int(not ok)

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://scenes/sandbox/sandbox.tscn")
	await scene_changed
	arena = current_scene
	arena.settings.sound = true
	arena.settings.hit_audio_gain = 1.0
	arena.settings.effects = false
	arena.intelligence.enabled = false
	arena.spawner.clear()
	var combat: SandboxCombat = arena.hero.combat
	combat.swing.connect(func(_sharp: bool,_heavy: bool): sounds.append("swing" if playing(ImpactFeedback.FIST_SWING) else "silent swing"))
	combat.hit_confirmed.connect(func(_p: Vector3,_d: Vector3,_i: float,_s: bool,_defeated: bool,_guarded: bool): sounds.append("hit" if playing(ImpactFeedback.HIT) else "silent hit"))
	combat.wall_contact.connect(func(_p: Vector3,_sharp: bool): sounds.append("wall" if playing(ImpactFeedback.DROP) else "silent wall"))
	var point := Vector3(0,.035,-20)
	for scenario in ["miss","hit","wall"]:
		arena.hero.reset_at(point)
		arena.hero.rotation.y = 0
		arena.spawner.clear()
		for voice: AudioStreamPlayer3D in arena.feedback.voices:
			voice.stop()
		sounds.clear()
		var enemy: SandboxDummy
		if scenario!="miss":
			arena.spawner.spawn(1)
			enemy = arena.spawner.enemies[0]
			enemy.position = point+Vector3(-.06,0,.79 if scenario=="hit" else 1.04)
		if scenario=="wall":
			var body := StaticBody3D.new()
			var collider := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(1.7,2.4,.15)
			collider.shape = shape
			body.add_child(collider)
			arena.add_child(body)
			body.position = point+Vector3(0,.85,.58)
		await frames(14)
		var health_before := enemy.health if enemy else 0.0
		attack()
		await frames(60)
		match scenario:
			"miss": check(sounds==["swing"],"a miss plays only the swing")
			"hit": check(sounds==["swing","hit"] and enemy.health<health_before,"contact audio accompanies actual damage")
			"wall": check(sounds==["swing","wall"] and enemy.health==health_before,"wall audio replaces the contact and the occluded target stays unharmed")
	unload_current_scene()
	await process_frame
	quit(int(issue>0))
