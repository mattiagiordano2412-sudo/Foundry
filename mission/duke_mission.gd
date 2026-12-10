class_name DukeMission
extends RefCounted

signal changed
signal save_failed

const FIELD := "duke_first_job"
const VERSION := 1
const FRESH := {"version": VERSION, "phase": "available", "checkpoint": "base", "roof": false, "side": false}
const CHECKPOINTS := {
	"available": ["base"],
	"outbound": ["base", "workshop", "roof", "side"],
	"returning": ["yard"],
	"complete": ["base"],
}

var _data: Dictionary = FRESH.duplicate()
var _write: Callable
var _available := false
var _compatible := true


# The host supplies the exact Duke welcome state and a writer for this field.
# Activation may be called repeatedly by the host; it never starts the job.
func bind(saved: Variant, writer: Callable) -> void:
	_write = writer
	if saved == null:
		return
	if saved is Dictionary and valid(saved):
		_data = saved.duplicate(true)
	else:
		_compatible = false


func handoff(faction: StringName, welcome_saved: bool, farewell_finished: bool,
		input_released: bool, world_has_control: bool) -> void:
	_available = _compatible and faction == &"duke" and welcome_saved and farewell_finished and input_released and world_has_control


func state() -> Dictionary:
	return _data.duplicate()


func phase() -> String:
	return _data.phase


func is_enabled() -> bool:
	return _available


func accept(actor_at_base: bool) -> bool:
	return _available and actor_at_base and phase() == "available" and commit({"phase": "outbound"})


func reach_workshop() -> bool:
	return _available and phase() == "outbound" and _data.checkpoint == "base" and commit({"checkpoint": "workshop"})


func cut_roof_latch(confirmed_claw_contact: bool) -> bool:
	return _available and phase() == "outbound" and confirmed_claw_contact and not _data.roof and commit({
		"roof": true, "checkpoint": "roof"
	})


func open_side_gate(actor_at_gate: bool) -> bool:
	return _available and phase() == "outbound" and actor_at_gate and not _data.side and commit({
		"side": true, "checkpoint": "side"
	})


func recover_bag(actor_in_yard: bool) -> bool:
	return _available and phase() == "outbound" and actor_in_yard and (_data.roof or _data.side) and commit({
		"phase": "returning", "checkpoint": "yard", "side": true
	})


func deliver(actor_at_base: bool) -> bool:
	return _available and phase() == "returning" and actor_at_base and commit({
		"phase": "complete", "checkpoint": "base"
	})


func commit(fields: Dictionary) -> bool:
	var next := _data.duplicate()
	next.merge(fields, true)
	if not valid(next) or not _write.is_valid() or not _write.call(next.duplicate()):
		save_failed.emit()
		return false
	_data = next
	changed.emit()
	return true


static func valid(value: Dictionary) -> bool:
	if value.get("version") != VERSION or not (value.get("roof") is bool and value.get("side") is bool):
		return false
	var stage: Variant = value.get("phase")
	var point: Variant = value.get("checkpoint")
	if not stage is String or not point is String or not CHECKPOINTS.has(stage) or point not in CHECKPOINTS[stage]:
		return false
	if stage == "available":
		return not value.roof and not value.side
	if point == "roof":
		return value.roof
	if point in ["yard", "side"] or stage == "complete":
		return value.side
	return true
