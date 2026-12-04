class_name HeroDodge
extends RefCounted

const LENGTH := .31

var remaining := 0.0
var cooldown := 0.0
var direction := Vector3.ZERO
var used := false


func tick(delta: float, pressed: bool, heading: Vector3, fallback: Vector3, can_dodge: bool) -> void:
	remaining = maxf(0.0, remaining - delta)
	cooldown = maxf(0.0, cooldown - delta)
	if pressed and can_dodge and cooldown == 0.0:
		direction = heading.normalized() if heading.length_squared() > .03 else fallback
		remaining = LENGTH
		cooldown = .78
		used = true


func dodging() -> bool:
	return remaining > 0.0


func avoids_damage() -> bool:
	return remaining > .045 and remaining <= .26
