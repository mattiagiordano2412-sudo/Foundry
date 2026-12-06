extends SceneTree

const Encounter := preload("res://scripts/missions/shop_robbery.gd")
const BUTTON_TITLE := "Rapina · Mercato del Ponte"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool, description: String) -> void:
	print(("PASS " if value else "FAIL ")+description)
	failures+=int(not value)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func touch(point: Vector2, pressed: bool) -> void:
	var evt:=InputEventScreenTouch.new()
	evt.index=7
	evt.pressed=pressed
	evt.position=point
	Input.parse_input_event(evt)
	Input.flush_buffered_events()

func tap(point: Vector2) -> void:
	touch(point,true)
	await frames(2)
	touch(point,false)
	await frames(5)

func find_button(from: Control) -> Button:
	for node in from.find_children("*","Button",true,false):
		if node.text==BUTTON_TITLE:
			return node
	return null

func run() -> void:
	root.size=Vector2i(1280,720)
	root.content_scale_size=Vector2i(1280,720)
	var prologue: Node=(load("res://scenes/prologue/prologue.tscn") as PackedScene).instantiate()
	prologue.settings=prologue.settings.duplicate()
	prologue.settings.sound=false
	root.add_child(prologue)
	current_scene=prologue
	prologue.hud.desktop=false
	prologue.control.desktop=false
	await frames(8)
	prologue.handle("pause")
	await frames(6)
	var shortcut:=find_button(prologue.hud.pause_menu)
	expect(shortcut!=null and shortcut.is_visible_in_tree() and not prologue.admin_enabled,
		"prologue pause shows preview shortcut without opening full admin")
	if not is_instance_valid(shortcut):
		quit(failures)
		return
	await tap(shortcut.get_global_rect().get_center())
	var deadline:=Time.get_ticks_msec()+130000
	while Time.get_ticks_msec()<deadline:
		if current_scene!=null and current_scene!=prologue and not has_meta(&"unhinged_island_loader"):
			break
		await process_frame
	var world:=current_scene
	expect(is_instance_valid(world) and world!=prologue and world.unified_world,
		"real touch from prologue loads unified island")
	if not is_instance_valid(world) or world==prologue:
		quit(failures)
		return
	world.settings.sound=false
	world.hud.desktop=false
	world.control.desktop=false
	await frames(8)
	expect(world.shop_robbery.phase==Encounter.Phase.WITNESS and not paused
		and world.hero.global_position.distance_to(world.shop_robbery.world_point(&"entry"))<1.0,
		"arrives at entrance with mission already active")
	expect(not has_meta(&"unhinged_market_practice"),"cross-scene request is consumed once")
	expect(not world.control.blocked and not world.admin,"movement and camera inputs are released")
	world.handle("practice_market")
	expect(world.shop_robbery.phase==Encounter.Phase.WITNESS,"command outside admin does not restart the rehearsal")
	world.shop_robbery.phase=Encounter.Phase.RESOLVED
	world.hero.reset_at(world.shop_robbery.world_point(&"entry")+Vector3(0,0,9))
	var home_before: Vector3=world.home
	await frames(4)
	await tap(world.hud.at[&"admin"].get_center())
	shortcut=find_button(world.hud.menu)
	expect(world.admin and is_instance_valid(shortcut) and shortcut.is_visible_in_tree(),"touch opens admin and dedicated shortcut is visible")
	if is_instance_valid(shortcut):
		await tap(shortcut.get_global_rect().get_center())
	expect(not world.admin and not world.control.blocked and world.home==home_before
		and world.hero.global_position.distance_to(world.shop_robbery.world_point(&"entry"))<1.0
		and world.shop_robbery.phase==Encounter.Phase.WITNESS,
		"admin touch teleports back and restarts a resolved encounter without changing normal respawn")
	print("MARKET_SHORTCUT_TEST failures=",failures)
	set_deferred("paused",false)
	unload_current_scene()
	await frames(5)
	quit(failures)
