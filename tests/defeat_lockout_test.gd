extends SceneTree

var issues := 0

func _initialize() -> void:
	call_deferred(&"run")

func tick(count: int) -> void:
	for i in count:
		await physics_frame

func check(passed: bool,label: String) -> void:
	print(("PASS " if passed else "FAIL ")+label)
	issues += int(not passed)

func run() -> void:
	var legacy := OS.get_cmdline_user_args().has("--expect-legacy")
	var arena: Node = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	arena.initial_training = 0
	root.add_child(arena)
	var hero: SandboxHero = arena.hero
	var control: SandboxInput = arena.control
	arena.settings.sound = false
	arena.settings.effects = false
	await tick(12)
	control.push(&"heavy")
	await tick(6)
	check(hero.combat.committed(),"the heavy attack starts before defeat")
	hero.health = 0.0
	await tick(3)
	check(hero.combat.committed()==legacy,"active attack is canceled at defeat (legacy keeps it): %s" % legacy)
	arena.defeat_time = 0.0
	arena.reset_player()
	control.stick = Vector2.ZERO
	await tick(12)
	var position_before := hero.position
	hero.health = 0.0
	control.stick = Vector2.UP
	control.push(&"jump")
	control.push(&"claws")
	await tick(17)
	var travelled := Vector2(hero.position.x-position_before.x,hero.position.z-position_before.z).length()
	print("defeat observation | airborne=%s | claw request=%s | movement=%.3fm" % [hero.airborne,hero.claws.wanted,travelled])
	check(hero.health==0.0,"observation takes place before automatic respawn")
	if legacy:
		check(hero.airborne or hero.claws.wanted or travelled>.20,
			"previous version still accepts gameplay commands after defeat")
	else:
		check(not hero.airborne and not hero.claws.wanted and travelled<.08,
			"defeat period ignores jump, claws and steering")
	quit(1 if issues else 0)
