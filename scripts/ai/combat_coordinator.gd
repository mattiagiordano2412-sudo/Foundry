class_name CombatCoordinator
extends RefCounted

var melee_limit := 2
var ranged_limit := 2
var reservations := {}
var slots := {}

func available(attacker: Node3D, target: Node3D, ranged: bool) -> bool:
	var count := 0
	for other in reservations:
		var reservation: Array = reservations[other]
		if other!=attacker and reservation[0]==target and reservation[1]==ranged:
			count += 1
	if ranged and attacker.get_meta(&"faction", &"neutral") == &"task_force":
		return count < mini(ranged_limit, 1)
	return count < (ranged_limit if ranged else melee_limit)

func acquire(attacker: Node3D, target: Node3D, ranged: bool) -> bool:
	if not available(attacker,target,ranged):
		return false
	reservations[attacker] = [target,ranged]
	return true

func release(attacker: Node3D, forget_slot := false) -> void:
	reservations.erase(attacker)
	if forget_slot:
		slots.erase(attacker)

func slot_position(attacker: Node3D, target: Node3D, known: Vector3, radius: float) -> Vector3:
	const COUNT := 8
	var initial := attacker.global_position-known
	var preferred := posmod(roundi(atan2(initial.x,initial.z)/TAU*COUNT),COUNT)
	var taken: Array[int] = []
	for other in slots:
		var slot: Array = slots[other]
		if other!=attacker and slot[0]==target:
			taken.append(slot[1])
	var prior: Array = slots.get(attacker,[])
	var index := preferred
	if not prior.is_empty() and prior[0]==target and prior[1] not in taken:
		index = prior[1]
	else:
		for step in COUNT:
			var candidate := (preferred+step)%COUNT
			if candidate not in taken:
				index = candidate
				break
		slots[attacker] = [target,index]
	var yaw := float(index)*TAU/COUNT
	return known+Vector3(sin(yaw),0,cos(yaw))*radius
