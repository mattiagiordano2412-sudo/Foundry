extends RefCounted

const SAVE_PATH := "user://unhinged_story.cfg"
const WORLD := "res://scenes/island/unhinged.tscn"
const PROLOGUE := "res://scenes/prologue/prologue.tscn"

enum Chapter { TRAIN, MOTEL, VAN, CRASH, ROBBERY, RETURN, SWAN, DUKE, CHOOSE, BASE, COMPLETE, MOTEL_ACCESS, MOTEL_REST, MOTEL_EXIT, VAN_CHASE, VAN_ESCAPE }

static func read_chapter(path: String = SAVE_PATH) -> Dictionary:
	var progress := ConfigFile.new()
	progress.load(path)
	var raw_stage: Variant = progress.get_value("chapter_one", "stage", Chapter.TRAIN)
	var raw_position: Variant = progress.get_value("chapter_one", "position", Vector3.INF)
	var raw_faction: Variant = progress.get_value("chapter_one", "faction", "")
	var raw_yaw: Variant = progress.get_value("chapter_one", "yaw", INF)
	var yaw: float = float(raw_yaw) if raw_yaw is float or raw_yaw is int else INF
	var stage: int = raw_stage if raw_stage is int and raw_stage >= Chapter.TRAIN and raw_stage <= Chapter.VAN_ESCAPE else Chapter.TRAIN
	var position: Vector3 = raw_position if raw_position is Vector3 else Vector3.INF
	var faction := StringName(raw_faction) if raw_faction is String else &""
	if stage != Chapter.TRAIN and not position.is_finite():
		return {"stage": Chapter.TRAIN, "position": Vector3.INF, "faction": &"", "yaw": INF}
	if stage in [Chapter.BASE, Chapter.COMPLETE] and faction not in [&"swan", &"duke"]:
		stage = Chapter.CHOOSE
	if stage not in [Chapter.BASE, Chapter.COMPLETE]:
		faction = &""
	return {"stage": stage, "position": position, "faction": faction, "yaw": yaw if is_finite(yaw) else INF}

static func save_chapter(stage: int, position: Vector3, faction: StringName, path: String = SAVE_PATH, yaw := INF) -> Error:
	if stage < Chapter.TRAIN or stage > Chapter.VAN_ESCAPE or not position.is_finite():
		return ERR_INVALID_PARAMETER
	if stage in [Chapter.BASE, Chapter.COMPLETE] and faction not in [&"swan", &"duke"]:
		return ERR_INVALID_PARAMETER
	if stage not in [Chapter.BASE, Chapter.COMPLETE] and faction != &"":
		return ERR_INVALID_PARAMETER
	var progress := ConfigFile.new()
	progress.load(path)
	progress.set_value("story", "island_unlocked", true)
	progress.set_value("chapter_one", "stage", stage)
	progress.set_value("chapter_one", "position", position)
	progress.set_value("chapter_one", "faction", String(faction))
	if is_finite(yaw):
		progress.set_value("chapter_one", "yaw", wrapf(yaw, -PI, PI))
	elif progress.has_section_key("chapter_one", "yaw"):
		progress.erase_section_key("chapter_one", "yaw")
	return write_progress(progress, path)

static func launch_scene(path: String = SAVE_PATH) -> String:
	var progress:=ConfigFile.new()
	if progress.load(path)==OK and progress.get_value("story","island_unlocked",false)==true:
		return WORLD
	return PROLOGUE

static func unlock_island(path: String = SAVE_PATH) -> Error:
	var progress:=ConfigFile.new()
	progress.load(path)
	if progress.get_value("story","island_unlocked",false)==true:
		return OK
	progress.set_value("story","island_unlocked",true)
	return write_progress(progress, path)

static func write_progress(progress: ConfigFile, path: String) -> Error:
	var temp:=path+".tmp"
	var saved:=progress.save(temp)
	if saved!=OK:
		return saved
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path))
