extends SceneTree
const Progress = preload("res://scripts/story/prologue_progress.gd")
const Mission = preload("res://scripts/story/duke_first_job.gd")

func _initialize() -> void:
	start_world.call_deferred()

var failures := 0
const TITLE := "res://scenes/story/cemento_main_menu.tscn"

func start_world() -> void:
	var args := OS.get_cmdline_user_args()
	var swan := "--swan" in args
	Progress.save_chapter(Progress.Chapter.COMPLETE, Vector3(33, 3.184, 173), &"swan" if swan else &"duke")
	var cfg := ConfigFile.new()
	cfg.set_value("mission", "version", 1)
	cfg.set_value("mission", "step", Mission.Step.RETURN)
	cfg.set_value("mission", "checkpoint", Mission.BAG_POSITION)
	cfg.set_value("mission", "yaw", 1.15)
	cfg.save(Mission.SAVE_PATH)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	if not check(await wait_for(func(): return on_scene(Progress.WORLD) and not current_scene.scene_initializing, 1700), "native app boot continues in the original island"):
		quit(1)
		return
	if swan:
		for i in 45: await physics_frame
		var foreign = current_scene.get_node_or_null("Incarico di Duke")
		check(not is_instance_valid(foreign) or not foreign.active, "Duke stays inactive in Swan even with sidecar progress")
		check(not is_instance_valid(current_scene.minimap.objective) or current_scene.minimap.objective.name != &"DukeMissionObjective", "Swan keeps its native GPS")
		quit(failures)
		return
	if not check(await wait_for(func(): return duke_active(), 480), "Duke checkpoint mounts on native Continue"):
		quit(1)
		return
	for iteration in 3:
		var w := current_scene
		var mission := w.get_node("Incarico di Duke")
		check(mission.step == Mission.Step.RETURN, "bag remains collected after reload")
		check(w.hero.global_position.distance_to(Mission.BAG_POSITION) < 1.4 and w.hero.is_on_floor(), "safe real workshop floor after reload")
		check(absf(wrapf(w.hero.rotation.y - 1.15, -PI, PI)) < .12, "checkpoint also restores facing")
		check(w.minimap.objective == mission.mission_pin, "active return GPS points to Duke")
		var n := 0
		for child in w.get_children():
			if child.get_script() == Mission: n += 1
		check(n == 1, "same mission mounted exactly once")
		if iteration < 2:
			w.paused = true
			w.handle("main_menu")
			if not check(await wait_for(func(): return on_scene(TITLE), 300), "native pause returns to title"):
				quit(1)
				return
			if not await enter_world():
				quit(1)
				return
			if not check(await wait_for(func(): return duke_active(), 480), "native Continue reattaches mission in the same process"):
				quit(1)
				return
	quit(failures)

func enter_world() -> bool:
	var btn := current_scene.find_child("Continue", true, false) as Button
	if not check(is_instance_valid(btn), "native Continue button exists"): return false
	btn.pressed.emit()
	return check(await wait_for(func(): return on_scene(Progress.WORLD) and not current_scene.scene_initializing, 1600), "real island loads from menu")

func on_scene(path: String) -> bool:
	return is_instance_valid(current_scene) and current_scene.scene_file_path == path

func duke_active() -> bool:
	if not on_scene(Progress.WORLD):
		return false
	var mission := current_scene.get_node_or_null("Incarico di Duke")
	return is_instance_valid(mission) and mission.active and current_scene.hero.is_on_floor()

func check(ok: bool, label: String) -> bool:
	print(("PASS " if ok else "FAIL "), label)
	failures += int(not ok)
	return ok

func wait_for(pred: Callable, frames: int) -> bool:
	for i in frames:
		if pred.call():
			return true
		await physics_frame
	return pred.call()
