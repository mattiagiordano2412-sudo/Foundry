extends SceneTree
const Progress = preload("res://scripts/story/prologue_progress.gd")
const Mission = preload("res://scripts/story/duke_first_job.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	Progress.save_chapter(Progress.Chapter.COMPLETE, Vector3(33, 3.184, 173), &"duke")
	var save := ConfigFile.new()
	save.set_value("mission", "version", 1)
	save.set_value("mission", "step", Mission.Step.RETURN)
	save.set_value("mission", "checkpoint", Mission.BAG_POSITION)
	save.save(Mission.SAVE_PATH)
	change_scene_to_file(Progress.WORLD)
	await scene_changed
	var island := current_scene
	var mission: Node
	for i in 850:
		await physics_frame
		mission = island.get_node_or_null("Incarico di Duke")
		if is_instance_valid(mission) and mission.active and island.hero.is_on_floor(): break
	if not check(is_instance_valid(mission) and mission.active, "the native save resumes at the workshop"):
		quit(1)
		return
	for i in 40: await physics_frame
	var hero: CharacterBody3D = island.hero
	hero.receive_hit(1000.0, Vector3.ZERO, hero.global_position + Vector3.UP, 0, &"body", &"bullet", null)
	if not check(hero.health <= 0.0, "native hero receives a lethal hit"):
		quit(1)
		return
	for i in 900:
		await physics_frame
		if hero.health > 0.0 and hero.is_on_floor() and not island.control.blocked: break
	check(hero.health > 0.0 and not island.control.blocked, "native defeat returns controls")
	for i in 45: await physics_frame
	check(mission.step == Mission.Step.RETURN and is_instance_valid(mission.bag) and not mission.bag.visible, "retry keeps the collected bag")
	var duke: Node3D = island.chapter.base_actor
	check(is_instance_valid(duke) and island.minimap.objective == mission.mission_pin, "retry restores Duke and the return waypoint")
	if is_instance_valid(duke):
		var same_actor := 0
		for child in duke.get_parent().get_children():
			if child.get_script() == duke.get_script() and child.person.id == Mission.DUKE_ACTOR_ID:
				same_actor += 1
		check(same_actor == 1, "retry restores exactly one Duke")
	quit(failures)

func check(ok: bool, label: String) -> bool:
	print(("PASS " if ok else "FAIL "), label)
	failures += int(not ok)
	return ok
