class_name TaskForceEncounter
extends RefCounted

signal completed

const ROSTER: Array[StringName] = [&"task_standard", &"task_mobile", &"task_heavy"]

var pending := {}
var cleared := false


func start(squad: Array[SandboxDummy]) -> void:
	for enemy in squad:
		pending[enemy.get_instance_id()] = true
		enemy.neutralized.connect(on_neutralized, CONNECT_ONE_SHOT)


func remaining() -> int:
	return pending.size()


func on_neutralized(enemy: SandboxDummy) -> void:
	if pending.erase(enemy.get_instance_id()) and pending.is_empty():
		cleared = true
		completed.emit()
