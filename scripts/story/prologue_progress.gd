extends RefCounted

const SAVE_PATH := "user://unhinged_story.cfg"
const WORLD := "res://scenes/island/unhinged.tscn"
const PROLOGUE := "res://scenes/prologue/prologue.tscn"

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
	var temp:=path+".tmp"
	var saved:=progress.save(temp)
	if saved!=OK:
		return saved
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path))
