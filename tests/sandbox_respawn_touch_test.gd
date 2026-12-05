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

func touch(hud: SandboxHUD,index: int,point: Vector2,pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	hud._input(event)

func drag(hud: SandboxHUD,index: int,point: Vector2,delta: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	event.relative = delta
	hud._input(event)

func run() -> void:
	root.size = Vector2i(1260,690)
	var arena: Node = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	arena.initial_training = 0
	root.add_child(arena)
	var hero: SandboxHero = arena.hero
	var control: SandboxInput = arena.control
	var hud: SandboxHUD = arena.hud
	arena.settings.sound = false
	arena.settings.effects = false
	arena.spawner.clear()
	await tick(12)
	var origin := hud.joy_home
	var up := Vector2(0,-62)
	touch(hud,11,origin,true)
	drag(hud,11,origin+up,up)
	await tick(18)
	check(hud.joy_id==11 and control.stick.length()>.5,"a real held touch moves the hero before defeat")
	hero.health = 0.0
	# Put the queued action in the precise frame where the normal death timer expires.
	arena.defeat_time = .75
	control.push(&"claws")
	control.push(&"jump")
	control.push(&"vehicle")
	control.looking = Vector2(29,12)
	await tick(12)
	check(hero.health>=99.0 and hud.joy_id==-1 and control.stick.is_zero_approx(),"death and respawn discard the held stick")
	check(not control.pending.has(&"vehicle") and not hero.airborne and hero.claws.state==ClawRig.State.RETRACTED and not hero.claws.wanted,
		"respawn does not replay old vehicle, jump or claw input")
	drag(hud,11,origin+up,up)
	await tick(8)
	var before := hero.position
	check(control.stick.is_zero_approx() and before.distance_to(arena.home)<.30,
		"a drag from the previous life cannot move the respawned hero")
	touch(hud,12,origin,true)
	drag(hud,12,origin+up,up)
	await tick(26)
	check(hud.joy_id==12 and hero.position.distance_to(before)>.45,
		"a fresh finger can run the new character immediately")
	touch(hud,11,origin,false)
	check(hud.joy_id==12,"a late release from the previous life does not clear the new stick")
	quit(1 if issues else 0)
