extends SceneTree
# Archipelago retry regression; calls the shipped game's real reset entry point.
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
const Encounter := preload("res://scripts/missions/shop_robbery.gd")
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func run() -> void:
	if FileAccess.file_exists(Progress.SAVE_PATH):
		expect(false, "isolated, clean campaign save")
		quit(failures)
		return
	expect(Progress.unlock_island() == OK, "prologue unlocked")
	var world: Node = load(Progress.WORLD).instantiate()
	world.settings = world.settings.duplicate()
	world.settings.sound = false
	root.add_child(world)
	current_scene = world
	for k in 6:
		await physics_frame
	var chapter: Node3D = world.chapter
	if not is_instance_valid(chapter):
		expect(false, "chapter is installed")
		quit(failures)
		return
	var motel: Vector3 = chapter.motel
	expect(chapter.checkpoint(State.VAN,motel), "checkpoint opens the Task Force encounter")
	chapter.advance(.016,motel,true,false)
	var first: Node3D = chapter.task_van
	if not is_instance_valid(first):
		expect(false, "first van is on the map")
		quit(failures)
		return
	chapter.advance(.016,first.global_position,true,false)
	expect(first.moving,"van was already running before reset")
	var original_id := first.get_instance_id()
	world.reset_player()
	expect(Progress.read_chapter().stage == State.VAN and world.hero.global_position.distance_to(motel) < .3, "normal reset retains the saved motel checkpoint")
	# Reset can be triggered during physics; queued objects disappear at frame end.
	await process_frame
	chapter.advance(.016,motel,true,false)
	expect(is_instance_valid(chapter.task_van) and chapter.task_van.get_instance_id() != original_id, "reset creates a fresh van rather than leaving the spent one")
	var active_vans := 0
	for child: Node in chapter.get_children():
		if child.get_script() != null and child.get_script().resource_path.ends_with("chapter_one_van.gd") and not child.is_queued_for_deletion():
			active_vans += 1
	expect(active_vans == 1 and chapter.task_van.name == &"ChapterOneTaskForceVan", "only one active van remains after reset")
	var encounter: Node3D = world.shop_robbery
	var entrance: Vector3 = encounter.world_point(&"entry")
	expect(chapter.checkpoint(State.ROBBERY,motel), "checkpoint can open the robbery from a distant start")
	chapter.advance(.016,entrance,true,true)
	expect(chapter.robbery_started and encounter.is_engaged(), "normal interaction begins the robbery before retry")
	expect(Progress.read_chapter().position.distance_to(entrance) < .02, "entering Pine Fuel saves the shop threshold rather than the previous stop")
	world.reset_player()
	expect(Progress.read_chapter().stage == State.ROBBERY and not chapter.robbery_started and not encounter.is_engaged(), "reset clears the encounter but not the chapter checkpoint")
	expect(world.hero.global_position.distance_to(entrance) < .3, "retry respawns at Pine Fuel without repeating the road from the motel")
	var inward: Vector3 = entrance.direction_to(encounter.world_point(&"counter"))
	var forward: Vector3 = world.hero.global_basis.z
	expect(Vector2(inward.x,inward.z).normalized().dot(Vector2(forward.x,forward.z).normalized())>.95, "retry faces the actual shop doorway")
	expect(not world.control.blocked, "the native controls are not locked after retry")
	chapter.advance(.016,entrance,true,true)
	expect(chapter.robbery_started and encounter.is_engaged(), "the robbery can be started again from the same entry")
	world.queue_free()
	await process_frame
	print("CHAPTER_ONE_RETRY_TEST failures=",failures)
	quit(failures)
