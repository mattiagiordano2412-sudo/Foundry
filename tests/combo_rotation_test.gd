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
	var passed := spin_count==1 and sequences[0]!=sequences[1] and sequences[1]!=sequences[2]
	print(("PASS " if passed else "FAIL "),"Three touch combos use authored alternatives: ",sequences,"; spins: ",spin_count)
	quit(int(not passed))
