extends SceneTree

func _initialize() -> void:
	call_deferred(&"run")

func tap(hud: SandboxHUD, action: StringName) -> void:
	var point: Vector2 = hud.buttons[action][0]
	for pressed in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = point
		event.index = 3
		event.pressed = pressed
		root.push_input(event,true)

func rejects_unplanned_spin() -> bool:
	var router := SandboxCombat.new()
	router.route_index = 0
	router.route_position = 1
	router.chain = 2
	router.active = router.attacks["claw_reverse_slash"]
	var neutral := router.next_attack("claw",0.0)
	var lateral := router.next_attack("claw",.80)
	router.queued_heavy = true
	var heavy := router.next_attack("claw",.80)
	router.queued_heavy = false
	router.route_position = 3
	router.chain = 4
	router.active_name = &"claw_reverse_slash"
	var long_finisher := router.next_attack("claw",0.0)
	router.free()
	var ok := neutral==&"claw_double_slash" and lateral==&"claw_double_slash" and heavy==&"claw_heavy_03" and long_finisher==&"claw_spinning_attack"
	print(("PASS " if ok else "FAIL "),"Off-route reverse slash: ",neutral,", ",lateral,", ",heavy,"; deliberate fifth: ",long_finisher)
	return ok

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://scenes/sandbox/sandbox.tscn")
	await scene_changed
	var arena := current_scene
	arena.settings.sound = false
	arena.hud.desktop = false
	arena.spawner.clear()
	arena.hero.reset_at(Vector3(0,.035,-20))
	for i in 12:
		await physics_frame
	tap(arena.hud,&"claws")
	for i in 100:
		await physics_frame
	var combat: SandboxCombat = arena.hero.combat
	combat.route_index = 2
	var sequences: Array[PackedStringArray] = []
	var spin_count := 0
	for round in 3:
		var sequence := PackedStringArray()
		for hit in 3:
			if hit>0:
				while not combat.active.is_empty() and combat.phase()<combat.active.input_open+.045:
					await physics_frame
			var previous := combat.strike_id
			tap(arena.hud,&"attack")
			for i in 100:
				await physics_frame
				if combat.strike_id!=previous:
					break
			if combat.strike_id==previous:
				printerr("Attack did not start in round ",round+1)
				quit(1)
				return
			sequence.append(combat.active_name)
			spin_count += int(combat.active.get("style","")=="spin")
		sequences.append(sequence)
		while not combat.active.is_empty():
			await physics_frame
		for i in 18:
			await physics_frame
	var off_route_ok := rejects_unplanned_spin()
	var passed := off_route_ok and spin_count==1 and sequences[0]!=sequences[1] and sequences[1]!=sequences[2]
	print(("PASS " if passed else "FAIL "),"Three touch combos use authored alternatives: ",sequences,"; spins: ",spin_count)
	quit(int(not passed))
