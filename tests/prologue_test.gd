extends SceneTree

var scene: Node3D
var failures := 0
var completed := 0


func _initialize() -> void:
	run.call_deferred()


func expect(condition: bool, message: String) -> void:
	print(("PASS " if condition else "FAIL ") + message)
	failures += int(not condition)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func defeat_wave(expected: StringName, amount: int) -> void:
	var active: Array[SandboxDummy] = []
	for enemy: SandboxDummy in scene.spawner.enemies:
		if enemy.health > 0.0:
			active.append(enemy)
	expect(active.size() == amount and active.all(func(agent: SandboxDummy): return agent.profile.key == expected),
		"Wave contains only %d %s" % [amount, expected])
	for enemy in active:
		enemy.receive_hit(999, Vector3(0,.15,5.4), enemy.global_position + Vector3.UP,
			scene.intelligence.next_event(), &"Chest", &"claw", scene.hero)


func board() -> void:
	scene.hero.position = scene.getaway.position + Vector3(-1.6,.035,0)
	scene.control.push(&"vehicle")
	await frames(2)
	expect(scene.phase == scene.Phase.CHASE and scene.pursuit.level == 3 and
		not scene.hero.is_physics_processing() and scene.camera.target == scene.getaway,
		"Boarding starts a level-three pursuit and hands control to the fleet vehicle")


func drive_until_clear() -> bool:
	var goals := [Vector3(9.35,0,38.5), Vector3(3.0,0,39.6),
		Vector3(2.0,0,57.4), Vector3(-7.0,0,58.4), Vector3(-31.0,0,57.8)]
	var next_goal := 0
	var patrol_start: Vector3 = scene.patrols[0].position
	var patrol_moved := false
	for i in 840:
		await physics_frame
		if scene.phase != scene.Phase.CHASE:
			break
		var car: PrologueCar = scene.getaway
		var offset := EnemyNavigation.planar(goals[next_goal] - car.position)
		if offset.length() < 2.4 and next_goal < goals.size() - 1:
			next_goal += 1
			offset = EnemyNavigation.planar(goals[next_goal] - car.position)
		var heading := angle_difference(car.rotation.y, atan2(offset.x, offset.z))
		var goal_speed := lerpf(3.5, 14.0, smoothstep(2.6, 14.0, offset.length()))
		goal_speed *= lerpf(1.0, .62, smoothstep(.5, 1.9, absf(heading)))
		var throttle := 1.0 if car.speed < goal_speed else -.55
		scene.control.stick = Vector2(-clampf(heading * 2.1, -1.0, 1.0), -throttle)
		patrol_moved = patrol_moved or patrol_start.distance_to(scene.patrols[0].position) > 3.0
	return patrol_moved


func run() -> void:
	scene = load("res://scenes/prologue/prologue.tscn").instantiate()
	scene.settings.sound = false
	root.add_child(scene)
	current_scene = scene
	scene.prologue_completed.connect(func(): completed += 1)
	await frames(30)
	expect(scene.phase == scene.Phase.WAKE and scene.control.blocked and
		scene.hero.graph.current == &"get_up_front" and scene.display.wake_time > .25,
		"Opening holds gameplay while the memory and wake-up animation run")
	await frames(150)
	expect(scene.phase == scene.Phase.FIGHT and not scene.control.blocked and
		scene.checkpoint == scene.Checkpoint.AMBUSH and scene.fight_wave.remaining() == 2,
		"Control returns at the ambush checkpoint with two standard agents")
	var first_id: int = scene.spawner.enemies[0].identity
	scene.hero.health = 0.0
	await frames(50)
	expect(scene.phase == scene.Phase.FIGHT and scene.hero.health == 100.0 and
		scene.spawner.enemies[0].identity != first_id and scene.fight_wave.remaining() == 2,
		"Defeat restarts at the beginning of the fight")

	scene.control.push(&"dodge")
	await frames(6)
	var before: float = scene.hero.health
	var hit: bool = scene.hero.receive_hit(13.0, Vector3.BACK, scene.hero.global_position + Vector3.UP,
		scene.intelligence.next_event(), &"Chest", &"pulse", scene.spawner.enemies[0])
	expect(scene.hero.dodge.used and not hit and scene.hero.health == before, "Dodge evades damage within its active window")
	await frames(26)
	scene.control.push(&"claws")
	scene.control.push(&"rage")
	await frames(55)
	expect(scene.hero.claws.state == ClawRig.State.EXTENDED and scene.abilities.rage_active and
		scene.hero.combat.damage_multiplier > 1.0 and scene.hero.movement_multiplier > 1.0,
		"Combat uses original claws and Pine Creek Rage modifiers")
	await defeat_wave(&"task_standard", 2)
	await frames(42)
	await defeat_wave(&"task_mobile", 2)
	await frames(45)
	scene.control.push(&"focus_ability")
	await frames(3)
	expect(scene.abilities.focus_active and scene.intelligence.actor_time_scale < 1.0,
		"Pine Creek Focus slows the Task Force during the final wave")
	await defeat_wave(&"task_heavy", 1)
	await frames(3)
	expect(scene.phase == scene.Phase.GET_CAR and scene.checkpoint == scene.Checkpoint.ESCAPE and
		scene.patrols.size() == 2 and scene.display.objective == scene.ESCAPE_OBJECTIVE and not scene.abilities.focus_active,
		"Last enemy starts the escape objective and saves the second checkpoint")
	var patrol: PrologueCar = scene.patrols[0]
	expect(patrol.visual.scene_file_path.ends_with("task_force_4x4.glb") and patrol.wheels.size() == 4 and
		patrol.visual.find_children("TaskForceCrest*", "Node3D", false, false).size() == 3,
		"Patrol uses the black fleet 4×4, its four wheel pivots and three faction marks")
	scene.control.push(&"vehicle")
	await frames(2)
	expect(scene.phase == scene.Phase.GET_CAR, "The car cannot be boarded from across the yard")
	await board()
	scene.getaway.integrity = 0.0
	await frames(3)
	expect(scene.phase == scene.Phase.GET_CAR and scene.spawner.enemies.is_empty() and
		scene.hero.is_physics_processing() and scene.getaway.integrity == 100.0 and scene.pursuit.level == 0,
		"A wreck retries the escape checkpoint without replaying combat")
	await board()

	scene.control.stick = Vector2.UP
	var start: Vector3 = scene.getaway.position
	await frames(94)
	expect(scene.getaway.global_position.z > start.z + 3.0 and scene.getaway.speed > 2.0,
		"The fleet pickup accelerates through the player input")
	scene.control.stick = Vector2.ZERO
	# Put the pursuers on opposite sides of the workshop to make the occlusion
	# and reacquisition checks independent of vehicle acceleration and timing.
	scene.getaway.park_at(Vector3(9.35,.04,28.2), 0.0)
	scene.getaway.velocity = Vector3.ZERO
	for car in scene.patrols:
		car.park_at(Vector3(-8.1,.04,28.2), PI / 2.0)
		car.velocity = Vector3.ZERO
	await frames(12)
	expect(scene.pursuit.state == TaskForcePursuit.State.SEARCHING and scene.display.searching and scene.pursuit.level > 0,
		"Workshop occlusion causes a flashing search instead of immediately clearing wanted")
	scene.patrols[0].park_at(Vector3(9.35,.04,21.5), 0.0)
	scene.patrols[0].velocity = Vector3.ZERO
	await frames(6)
	expect(scene.pursuit.state == TaskForcePursuit.State.SIGHTED and scene.pursuit.level == 3 and not scene.display.searching,
		"Reacquisition restores level three and stops the search flash")
	scene.restart_after_defeat()
	await board()
	var patrol_moved := await drive_until_clear()
	expect(patrol_moved, "Patrols actively pursue the getaway while the player drives the route")
	expect(scene.phase == scene.Phase.COMPLETE and scene.pursuit.level == 0 and
		scene.display.wanted == 0 and completed == 1, "The mission completes once when wanted is cleared")
	scene.queue_free()
	await process_frame
	print("Prologue checks: %d failures" % failures)
	quit(1 if failures else 0)
