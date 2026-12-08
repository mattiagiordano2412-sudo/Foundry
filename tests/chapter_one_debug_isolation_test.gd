extends SceneTree
# Confirm the existing optional rehearsal does not consume campaign progress.
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
const Run := preload("res://scripts/missions/shop_robbery.gd")
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func run() -> void:
	if FileAccess.file_exists(Progress.SAVE_PATH):
		expect(false,"isolated campaign save")
		quit(failures)
		return
	expect(Progress.unlock_island() == OK,"prologue unlocked")
	var world: Node = load(Progress.WORLD).instantiate()
	world.settings = world.settings.duplicate()
	world.settings.sound = false
	root.add_child(world)
	current_scene = world
	for k in 6:
		await physics_frame
	var chapter: Node3D=world.chapter
	var shop: Node3D=world.shop_robbery
	if not is_instance_valid(chapter) or not is_instance_valid(shop):
		expect(false,"chapter and venue installed")
		quit(failures)
		return
	var initial: Vector3=chapter.motel
	expect(chapter.checkpoint(State.VAN,initial),"save existing campaign stage")
	world.admin_enabled=true
	world.open_market_practice()
	expect(shop.preview and shop.phase==Run.Phase.WITNESS,"admin starts the normal rehearsal without changing story")
	shop.phase=Run.Phase.INTERVENE
	var elapsed: float=shop.elapsed
	world.update_heist(.25)
	expect(shop.elapsed>elapsed and not chapter.story_hud_visible,"chapter yields controls and HUD while rehearsal plays")
	shop.finish(false)
	world.update_heist(.25)
	var saved:=Progress.read_chapter()
	expect(saved.stage==State.VAN and saved.position==initial,"rehearsal victory leaves the campaign unchanged")
	expect(not is_instance_valid(chapter.police_arrival),"admin outcome never starts a police response")
	expect(chapter.story_hud_visible,"story guidance comes back after the rehearsal")
	var entrance: Vector3=shop.world_point(&"entry")
	expect(chapter.checkpoint(State.ROBBERY,entrance),"later story enters Pine Fuel independently")
	chapter.advance(.016,entrance,true,true)
	expect(chapter.robbery_started and not shop.preview and shop.phase==Run.Phase.WITNESS,"story can start a fresh run after the rehearsal")
	shop.phase=Run.Phase.INTERVENE
	shop.finish(false)
	chapter.advance(.016,entrance,true,false)
	expect(Progress.read_chapter().stage==State.RETURN,"only the actual story resolution advances the save")
	world.queue_free()
	await process_frame
	print("DEBUG_ISOLATION failures=",failures)
	quit(failures)
