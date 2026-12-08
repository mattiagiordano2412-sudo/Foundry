extends RefCounted

const SAVE_PATH := "user://unhinged_story.cfg"
const WORLD := "res://scenes/island/unhinged.tscn"
const PROLOGUE := "res://scenes/prologue/prologue.tscn"

enum Chapter { TRAIN, MOTEL, VAN, CRASH, ROBBERY, RETURN, SWAN, DUKE, CHOOSE, BASE, COMPLETE }

static func read_chapter(path: String = SAVE_PATH) -> Dictionary:
	var progress := ConfigFile.new()
	progress.load(path)
	return {
		"stage": int(progress.get_value("chapter_one", "stage", Chapter.TRAIN)),
		"position": progress.get_value("chapter_one", "position", Vector3.INF),
		"faction": StringName(progress.get_value("chapter_one", "faction", "")),
	}

static func save_chapter(stage: int, position: Vector3, faction: StringName, path: String = SAVE_PATH) -> Error:
	var progress := ConfigFile.new()
	progress.load(path)
	progress.set_value("story", "island_unlocked", true)
	progress.set_value("chapter_one", "stage", stage)
	progress.set_value("chapter_one", "position", position)
	progress.set_value("chapter_one", "faction", String(faction))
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
