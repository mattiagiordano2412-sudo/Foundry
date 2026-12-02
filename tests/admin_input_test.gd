extends SceneTree

var arena: Node
var hud: SandboxHUD
var failures := PackedStringArray()

func _initialize() -> void:
	call_deferred(&"run")

func check(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ")+label)
	if not condition:
		failures.append(label)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func touch(point: Vector2, index: int, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(point: Vector2, index := 1) -> void:
	touch(point,index,true)
	await frames(2)
	touch(point,index,false)
	await frames(4)

func find_button(from: Control, label: String) -> Button:
	for node in from.find_children("*","Button",true,false):
		if node.text==label:
			return node
	return null

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)

func run() -> void:
	root.size = Vector2i(1280,720)
	arena = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(arena)
	hud = arena.hud
	hud.desktop = false
	arena.control.desktop = false
	arena.intelligence.enabled = false
	arena.settings.sound = false
	await frames(12)
	var header: Vector2 = hud.at[&"admin"].get_center()
	var pause_header: Vector2 = hud.at[&"pause"].get_center()
	touch(hud.joy_home+Vector2.UP*55,7,true)
	await frames(3)
	await tap(header,8)
	check(arena.admin and hud.menu.visible and arena.control.blocked and arena.control.stick==Vector2.ZERO,
		"touch opens admin and releases the active gameplay joystick")
	var ai := find_button(hud.menu,"IA e fazioni")
	await tap(ai.get_global_rect().get_center(),9)
	check(hud.ai_menu.visible and not hud.menu.visible,"native touch opens the IA panel with another finger still held")
	touch(hud.joy_home,7,false)
	var archetype := hud.ai_menu.archetype
	await tap(archetype.get_global_rect().get_center())
	var popup := archetype.get_popup()
	check(popup.visible,"touch opens the native archetype popup")
	if popup.visible:
		await tap(Vector2(popup.position)+Vector2(20,popup.size.y-16))
	check(not popup.visible and archetype.selected>0,"touch selects a popup entry and returns to the panel")
	var spawn := find_button(hud.ai_menu,"Spawn All Types")
	var crowd: Array[SandboxDummy] = []
	arena.spawner.spawned.connect(func(enemy: SandboxDummy): crowd.append(enemy))
	arena.block("Placement obstacle",arena.hero.position+Vector3(0,.7,1.22),Vector3(.80,1.4,.80))
	await frames(3)
	await tap(spawn.get_global_rect().get_center())
	var kinds := {}
	var separated := true
	for enemy in crowd:
		kinds[enemy.profile.key] = true
		separated = separated and enemy.global_position.distance_squared_to(arena.hero.global_position)>.85
		separated = separated and enemy.global_position.distance_squared_to(arena.hero.global_position+Vector3(0,0,1.22))>.55
		for other in crowd:
			if enemy!=other:
				separated = separated and enemy.global_position.distance_squared_to(other.global_position)>.79
	check(crowd.size()==arena.intelligence.profiles.size() and kinds.size()==crowd.size() and separated,
		"one touch spawns one of each registered type in separate free positions")
	arena.settings.max_enemies = crowd.size()+1
	await tap(spawn.get_global_rect().get_center())
	check(crowd.size()==arena.intelligence.profiles.size(),"batch stays atomic when the cap has too few free slots")
	await tap(pause_header)
	check(paused and hud.pause_menu.visible and not hud.ai_menu.visible,"pause closes admin and keeps native touch active")
	var resume := find_button(hud.pause_menu,"Riprendi")
	await tap(resume.get_global_rect().get_center())
	check(not paused and not arena.control.blocked and not Input.emulate_mouse_from_touch,"touch resume restores gameplay input")
	for i in 12:
		await tap(header)
		await tap(header)
	check(not arena.admin and not arena.control.blocked,"repeated open and close taps leave no modal input lock")
	await tap(header)
	touch(ai.get_global_rect().get_center(),11,true)
	await frames(3)
	key(KEY_F1)
	await frames(5)
	touch(ai.get_global_rect().get_center(),11,false)
	await frames(4)
	await tap(header)
	await tap(ai.get_global_rect().get_center())
	check(hud.ai_menu.visible,"closing with a finger down leaves the next panel fully responsive")
	await tap(header)
	key(KEY_F1)
	await frames(5)
	check(arena.admin and hud.menu.visible,"desktop shortcut opens the same admin panel")
	key(KEY_ESCAPE)
	await frames(5)
	check(paused and not arena.admin,"desktop pause clears the active panel")
	key(KEY_ESCAPE)
	await frames(5)
	check(not paused and not arena.control.blocked,"desktop resume also releases the input lock")
	quit(0 if failures.is_empty() else 1)
