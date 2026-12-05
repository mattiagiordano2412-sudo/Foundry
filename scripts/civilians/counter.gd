extends RefCounted

const ATTACKS: Dictionary = preload("res://assets/combat/catalog.json").data.attacks
const CLIPS := [&"unarmed_jab_right",&"unarmed_hook_right",&"unarmed_jab_left"]
const DURATION := .65
var clip: StringName = &""
var hand := 0

var elapsed := -1.0
var landed := false
var previous_hand := Vector3.ZERO
var sweep: HitSweep

func active() -> bool:
	return elapsed>=0.0

func phase() -> float:
	return clampf(elapsed/DURATION,0.0,1.0) if active() else -1.0

func start(rig: Skeleton3D, turn: int) -> void:
	if not sweep:
		sweep = HitSweep.new()
		sweep.query.collision_mask = 16
	clip = CLIPS[turn%CLIPS.size()]
	var window: Array = ATTACKS[clip].impacts[0]
	hand = rig.find_bone(&"Hand_L" if int(window[0])==0 else &"Hand_R")
	previous_hand = palm(rig)
	landed = false
	elapsed = 0.0

func cancel() -> void:
	elapsed = -1.0

func sample(actor: CharacterBody3D, opponent: SandboxHero, world: EnemyWorld, rig: Skeleton3D, delta: float, visible: bool) -> void:
	var current := palm(rig)
	var progress := phase()
	var previous := maxf(0.0,(elapsed-delta)/DURATION)
	var attack: Dictionary = ATTACKS[clip]
	var window: Array = attack.impacts[0]
	if visible and not landed and progress>=float(window[1]) and previous<=float(window[2]):
		var a := clampf(inverse_lerp(previous,progress,float(window[1])),0.0,1.0)
		var b := clampf(inverse_lerp(previous,progress,float(window[2])),0.0,1.0)
		var from := previous_hand.lerp(current,a)
		var to := previous_hand.lerp(current,b)
		var attachment := Vector3(actor.global_position.x,from.y,actor.global_position.z)
		var contact := sweep.strike(actor.get_world_3d().direct_space_state,from,to,.085,attachment)
		for hit in contact.areas:
			var area: Area3D = hit.collider
			if area.get_meta(&"damageable",null)!=opponent:
				continue
			var force := (actor.global_basis.z+Vector3.UP*.13).normalized()*float(attack.force)
			if opponent.receive_hit(float(attack.damage)*.43,force,hit.point,world.next_event(),area.name,&"fist",actor):
				landed = true
				world.sound(&"impact",hit.point,3.8,actor)
				world.impacted.emit(hit.point,float(attack.force))
				break
	previous_hand = current

func palm(rig: Skeleton3D) -> Vector3:
	var pose := rig.global_transform*rig.get_bone_global_pose(hand)
	return pose*Vector3(0,.098,0)
