extends SceneTree

var game: Node
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	failures+=int(not ok)

func frames(n: int) -> void:
	for i in n: await physics_frame

func tap_vehicle() -> void:
	if not game.display.buttons.has(&"vehicle"):
		check(false,"vehicle button exists")
		return
	var touch:=InputEventScreenTouch.new()
	touch.index=16
	touch.position=game.display.buttons[&"vehicle"][0]
	touch.pressed=true
	Input.parse_input_event(touch)
	Input.flush_buffered_events()
	await frames(2)
	var release:=touch.duplicate() as InputEventScreenTouch
	release.pressed=false
	Input.parse_input_event(release)
	Input.flush_buffered_events()

func run() -> void:
	root.size=Vector2i(1280,720)
	root.content_scale_size=Vector2i(1280,720)
	game=(load("res://scenes/prologue/prologue.tscn") as PackedScene).instantiate()
	game.settings=game.settings.duplicate()
	game.settings.sound=false
	root.add_child(game)
	current_scene=game
	game.display.desktop=false
	game.control.desktop=false
	await frames(6)
	game.begin_escape(true)
	game.fleet.enter(game.getaway)
	game.begin_chase()
	await frames(4)
	check(game.display.buttons.has(&"vehicle"),"Scendi is visible before reaching the station")
	# Place at a walkable segment of the authored chase road away from parked props.
	var car: SandboxVehicle=game.getaway
	var found:=false
	for i in range(game.start_car_index+4,game.escape_road.size()-20,16):
		var spot: Vector2=game.escape_road[i]
		var ahead: Vector2=game.escape_road[i+1]
		var direction:=spot.direction_to(ahead)
		car.park_at(Vector3(spot.x,game.island.road_height(spot,10)+.14,spot.y),atan2(direction.x,direction.y))
		await frames(3)
		var landing: Vector3=game.fleet.safe_exit()
		if landing.is_finite() and [1.,-1.].any(func(side: float):
			return landing.distance_to(car.to_global(Vector3(side*(car.span.x*.5+.16),0,.22)))<1.6 and game.fleet.clear_entry(car,landing,side)):
			found=true
			break
	check(found,"safe dismount position exists on the chase road")
	await tap_vehicle()
	await frames(55)
	check(game.phase==game.Phase.CHASE and game.fleet.active==null and game.hero.visible
		and game.display.mode==PrologueHUD.Mode.ON_FOOT and game.camera.target==game.hero,
		"touch completes dismount early and keeps chase active on foot")
	check(game.display.buttons.has(&"vehicle") and game.minimap.objective==car,"parked getaway stays reboardable and marked")
	await tap_vehicle()
	await frames(55)
	check(game.phase==game.Phase.CHASE and game.fleet.active==car
		and game.camera.target==car and game.display.buttons.has(&"vehicle"),
		"touch can reboard and resume chase without restarting it")
	print("PROLOGUE_CAR_EXIT_TEST failures=",failures)
	unload_current_scene()
	await frames(4)
	quit(failures)
