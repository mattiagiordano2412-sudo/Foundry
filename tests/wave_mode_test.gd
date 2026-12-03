extends SceneTree

var arena: Node3D
var failures := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func expect(value: bool, subject: String) -> void:
	print(("PASS " if value else "FAIL ")+subject)
	if not value:
		failures += 1

func run() -> void:
	arena = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(arena)
	arena.settings.sound = false
	await frames(12)
	arena.handle("admin")
	arena.handle("waves_start")
	expect(arena.wave_number==1 and arena.wave_state==1 and not arena.admin,"Admin starts wave countdown")
	arena.wave_time = 0.0
	await frames(90)
	expect(arena.wave_state==2 and arena.wave_pending==0 and arena.wave_alive()==3,"Wave 1 spawns three enemies")
	for enemy in arena.spawner.enemies:
		expect(enemy.profile.key==&"brawler" and enemy.get_meta(&"faction")==&"hostile","Wave 1 is hostile brawlers")
	await frames(4)
	expect(arena.wave_number==1,"Live enemies prevent wave advancement")
	for enemy in arena.spawner.enemies:
		enemy.health = 0.0
	await frames(8)
	expect(arena.wave_number==2 and arena.wave_state==1 and arena.wave_pending==5,"Wave 2 starts with higher enemy count")
	arena.wave_time = 0.0
	await frames(115)
	expect(arena.wave_state==2 and arena.wave_pending==0 and arena.wave_alive()==5,"Wave 2 spawns five enemies")
	var has_runner := false
	for enemy in arena.spawner.enemies:
		has_runner = has_runner or enemy.profile.key==&"runner"
		expect(enemy.max_health>enemy.profile.health,"Enemy health scales")
	expect(has_runner,"Wave 2 introduces runners")
	arena.hero.health = 0.0
	await frames(5)
	expect(arena.wave_state==3 and arena.control.blocked,"Defeat stops waves and input")
	arena.handle("admin")
	arena.handle("waves_stop")
	expect(arena.wave_state==0 and arena.spawner.enemies.is_empty() and arena.hero.health==100.0,"Stop returns to sandbox")
	arena.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
