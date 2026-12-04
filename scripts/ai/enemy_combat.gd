class_name EnemyCombat
extends RefCounted

# Clip, hand windows, impulse in the game's units, damage, attack advance.
const STRIKES := {
	&"npc_punch_left":[[[0,.31,.52]],2.25,10.0,.62],
	&"npc_punch_right":[[[1,.31,.52]],2.43,11.0,.74],
	&"npc_hook":[[[1,.35,.60]],3.12,15.0,.55],
	&"npc_heavy_attack":[[[0,.44,.69]],4.15,21.0,.82],
	&"npc_combo":[[[0,.15,.25],[1,.65,.79]],2.34,8.0,.50],
	&"npc_brute_smash":[[[1,.43,.70]],4.83,24.0,.55],
	&"npc_runner_strike":[[[0,.26,.56]],2.42,10.0,1.62],
}

var actor: CharacterBody3D
var graph: MotionGraph
var world: EnemyWorld
var profile: EnemyProfile
var weapon := EnemyRanged.new()
var sweep := HitSweep.new()
var action: StringName
var clip: StringName
var elapsed := 0.0
var duration := 0.0
var cooldown := 0.0
var defense_cooldown := 0.0
var aimed := false
var target: CharacterBody3D
var may_retaliate := false
var prior: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var hands: Array[int] = []
var used := {}
var count := 0
var dodge_sign := 1.0
var ranged_cue := false

func setup(owner: CharacterBody3D, environment: EnemyWorld, motion: MotionGraph, data: EnemyProfile, areas: Array[Area3D]) -> void:
	actor = owner
	graph = motion
	world = environment
	profile = data
	for side in [&"Hand_L",&"Hand_R"]:
		hands.append(graph.skeleton.find_bone(side))
	weapon.setup(actor,world,graph,profile)
	weapon.exclude_self(areas)
	sweep.query.collision_mask = 4 | 16
	var exclude: Array[RID] = []
	for area in areas:
		exclude.append(area.get_rid())
	sweep.query.exclude = exclude

func busy() -> bool:
	return action!=&""

func threatening() -> bool:
	return action in [&"attack",&"aim",&"fire"] and elapsed/maxf(.01,duration)<.56

func defending() -> bool:
	var phase := elapsed/maxf(.01,duration)
	return (action==&"defend" or action==&"dodge") and phase>=.17 and phase<=.78

func start(key: StringName, enemy: CharacterBody3D, difficulty: int, provoked := false) -> bool:
	if busy() or not world.attacks_enabled or world.navigation_only:
		return false
	var ranged_reservation := key == &"fire" or (key == &"aim" and profile.is_task_force())
	if (key == &"attack" or ranged_reservation) and (
			not is_instance_valid(enemy) or not world.coordinator.acquire(actor, enemy, ranged_reservation)):
		return false
	target = enemy
	may_retaliate = provoked
	action = key
	count += int(key==&"attack")
	ranged_cue = false
	used.clear()
	match key:
		&"draw": clip = &"npc_weapon_draw"
		&"aim": clip = &"npc_aim"
		&"fire": clip = &"npc_fire"
		&"reload": clip = &"npc_reload"
		&"defend":
			clip = &"npc_block"
			defense_cooldown = 1.1 if difficulty>=2 else 1.75
		&"dodge":
			dodge_sign = 1.0 if (count+actor.get_instance_id())%2==0 else -1.0
			clip = &"npc_dodge_left" if dodge_sign>0 else &"npc_dodge_right"
			if profile.style==&"gunner" or profile.style==&"guard":
				clip = &"npc_dodge_back"
			defense_cooldown = 1.32
		&"attack": clip = selected_strike(difficulty)
	graph.play(clip,.075,.11,false,profile.aim_speed if key == &"aim" else 1.0)
	duration = graph.duration
	elapsed = 0.0
	prior[0] = hand_position(0)
	prior[1] = hand_position(1)
	return true

func selected_strike(difficulty: int) -> StringName:
	match profile.style:
		&"brute": return &"npc_heavy_attack" if count%3==0 else &"npc_brute_smash"
		&"runner": return &"npc_runner_strike" if count%3!=0 else &"npc_punch_right"
		&"guard": return &"npc_hook" if count%3==0 else &"npc_punch_right"
		&"coward": return &"npc_punch_left"
	if count%4==0 and difficulty>=2:
		return &"npc_combo"
	if count%3==0:
		return &"npc_hook"
	return &"npc_punch_left" if count%2==1 else &"npc_punch_right"

func hand_position(side: int) -> Vector3:
	var rig := graph.skeleton
	var pose := rig.global_transform*rig.get_bone_global_pose(hands[side])
	return pose*Vector3(0,.081,0)

func tick(delta: float) -> void:
	cooldown = maxf(0,cooldown-delta)
	defense_cooldown = maxf(0,defense_cooldown-delta)
	if not busy():
		return
	if not world.attacks_enabled or world.navigation_only or (not world.weapons_enabled and action in [&"aim",&"fire",&"reload",&"draw"]):
		cancel()
		return
	elapsed += delta
	if action==&"draw" and elapsed>=duration*.55:
		weapon.drawn = true
	if action==&"reload" and not ranged_cue and elapsed>=duration*.77:
		ranged_cue = true
		weapon.reload()

func after_pose(delta: float, valid: bool, conscious: bool) -> void:
	if valid and action in [&"aim",&"fire"] and actor.brain.memory.visible:
		var aim_at: Vector3 = actor.brain.memory.last_position+Vector3.UP*1.10
		var phase := elapsed/maxf(.01,duration)
		var amount := .56+.41*smoothstep(.12,.90,phase)
		if action==&"fire":
			amount = lerpf(.97,.49,smoothstep(.455,.68,phase))
		weapon.match_wrist(aim_at,amount)
	weapon.sync(conscious)
	if not busy():
		return
	if not valid:
		cancel()
		return
	var preparing_shot := action == &"aim" or (action == &"fire" and not ranged_cue)
	if profile.is_task_force() and preparing_shot:
		if not has_shot_line():
			cancel()
			graph.fade_action()
			return
		weapon.warn(true)
	var phase := elapsed/maxf(.01,duration)
	if action==&"attack":
		sample_sweep(phase,(elapsed-delta)/duration)
	elif action==&"fire" and phase>=.43 and not ranged_cue:
		ranged_cue = true
		weapon.warn(false)
		var fired := weapon.pulse(target,float(world.difficulty)*.13,may_retaliate)
		if fired and profile.relocate_after_shot:
			actor.brain.queue_relocation(target)
	var ending := .91 if action in [&"attack",&"fire"] else 1.0
	if phase>=ending:
		var previous := action
		if previous==&"aim":
			if profile.is_task_force():
				var opponent := target
				var provoked := may_retaliate
				cancel()
				if start(&"fire", opponent, world.difficulty, provoked):
					weapon.warn(true)
				return
			aimed = true
		if previous==&"fire":
			aimed = false
		if previous in [&"attack",&"fire"]:
			cancel()
			action = &"recovery"
			clip = &"npc_attack_recovery"
			graph.play(clip,.095,.11)
			duration = graph.duration
			elapsed = 0.0
			cooldown = .38+(.28 if profile.style==&"brute" else 0)+(.56 if world.difficulty==1 else .08 if world.difficulty==3 else .25)
			if previous == &"fire" and profile.is_task_force():
				cooldown = profile.shot_pause
			return
		cancel()

func has_shot_line() -> bool:
	return is_instance_valid(target) and not target.get_meta(&"unavailable", false) and (
		actor.brain.memory.visible and actor.brain.memory.target == target and
		world.clear_sight(actor.global_position + Vector3.UP * 1.39 * profile.size,
			target.global_position + Vector3.UP * 1.10))

func sample_sweep(progress: float, previous: float) -> void:
	if not STRIKES.has(clip):
		return
	var data: Array = STRIKES[clip]
	var current: Array[Vector3] = [hand_position(0),hand_position(1)]
	var windows: Array = data[0]
	for index in windows.size():
		var window: Array = windows[index]
		if progress<float(window[1]) or previous>float(window[2]) or used.has(index):
			continue
		var hand: int = window[0]
		var first := clampf(inverse_lerp(previous,progress,float(window[1])),0,1)
		var last := clampf(inverse_lerp(previous,progress,float(window[2])),0,1)
		var from := prior[hand].lerp(current[hand],first)
		var to := prior[hand].lerp(current[hand],last)
		var hit := sweep.strike(actor.get_world_3d().direct_space_state,from,to,.086*profile.width)
		var area_hits: Array = hit.areas
		area_hits.sort_custom(func(a: Dictionary,b: Dictionary): return a.time<b.time)
		for contact in area_hits:
			var area: Area3D = contact.collider
			var other := area.get_meta(&"damageable",null) as CharacterBody3D
			if not is_instance_valid(other) or not (world.opposed(actor,other) or (other==target and may_retaliate)):
				continue
			var force := (actor.global_basis.z*.78+(to-from).normalized()*.44+Vector3.UP*.17).normalized()
			if other.receive_hit(float(data[2]),force*float(data[1]),contact.point,world.next_event(),area.name,&"fist",actor):
				used[index] = true
				world.sound(&"impact",contact.point,4.5,actor)
				world.impacted.emit(contact.point,float(data[1]))
				break
		if hit.wall:
			used[index] = true
	prior = current

func desired_movement() -> Vector3:
	var p := elapsed/maxf(.01,duration)
	if action==&"attack" and STRIKES.has(clip):
		return actor.global_basis.z*float(STRIKES[clip][3])*sin(PI*smoothstep(.15,.80,p))
	if action==&"dodge":
		var direction := -actor.global_basis.z if clip==&"npc_dodge_back" else actor.global_basis.x*dodge_sign
		return direction*2.1*sin(PI*smoothstep(0,.86,p))
	return Vector3.ZERO

func cancel() -> void:
	world.coordinator.release(actor)
	weapon.warn(false)
	action = &""
	ranged_cue = false
	target = null
