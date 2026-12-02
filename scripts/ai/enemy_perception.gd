class_name EnemyPerception
extends RefCounted

var alarm := 0.0
const CONE_DOT := .32

func sense(actor: CharacterBody3D, world: EnemyWorld, profile: EnemyProfile,
		memory: EnemyMemory, recognize_time: float, delta: float) -> void:
	var now := world.simulation_time
	var head := actor.global_position+Vector3.UP*(1.39*profile.size)
	var nearby: Array[Dictionary] = []
	memory.friends = 0
	alarm = 0.0
	var candidates := world.enemies.duplicate()
	candidates.append(world.hero)
	for other: CharacterBody3D in candidates:
		if not is_instance_valid(other) or other==actor or other.get_meta(&"unavailable",false):
			continue
		var distance := head.distance_squared_to(other.global_position+Vector3.UP*1.12)
		if distance<25 and world.relation(world.character_faction(actor),world.character_faction(other))==1:
			memory.friends += 1
		if distance>profile.sight*profile.sight:
			continue
		if not world.opposed(actor,other) and other!=memory.last_attacker:
			continue
		var offset := other.global_position-actor.global_position
		var flat := Vector3(offset.x,0,offset.z)
		if flat.length_squared()>1.35 and actor.global_basis.z.dot(flat.normalized())<CONE_DOT:
			continue
		var preference := .62 if other==memory.target else 1.0
		nearby.append({"node":other,"rank":distance*preference})
	nearby.sort_custom(func(a: Dictionary,b: Dictionary): return a.rank<b.rank)
	var found: CharacterBody3D
	for i in mini(nearby.size(),2):
		var other: CharacterBody3D = nearby[i].node
		if world.clear_sight(head,other.global_position+Vector3.UP*1.18):
			found = other
			break
	memory.visible = false
	if found!=null:
		if found!=memory.candidate:
			memory.candidate = found
			memory.recognized = 0.0
		memory.recognized += delta
		if found==memory.target or memory.recognized>=recognize_time:
			memory.remember_sight(found,now)
		else:
			memory.awareness = minf(1.0,memory.awareness+.19)
			memory.heard_position = found.global_position
			memory.heard_until = now+1.0
			memory.heard_kind = &"glimpse"
	else:
		memory.recognized = maxf(0,memory.recognized-delta*1.55)
	hear(actor,world,memory,head)
	memory.age(now,delta)

func hear(actor: CharacterBody3D, world: EnemyWorld, memory: EnemyMemory, ear: Vector3) -> void:
	var best := {}
	var urgency := 0.0
	for event in world.noises:
		if int(event.id)<=memory.last_sound or event.source==actor:
			continue
		var distance := actor.global_position.distance_to(event.point)
		var radius := float(event.radius)
		if distance>radius:
			continue
		var source := event.source as CharacterBody3D if is_instance_valid(event.source) else null
		var ally := source!=null and world.relation(world.character_faction(actor),world.character_faction(source))==1
		var kind: StringName = event.kind
		var alarm_kind := kind in [&"fall",&"shot",&"claws",&"call"]
		if ally and not alarm_kind:
			continue
		var signal_strength := 1.0-distance/radius
		if signal_strength>urgency:
			best = event
			urgency = signal_strength
	memory.last_sound = world.sound_id
	if best.is_empty():
		return
	if not world.clear_sight(ear,best.point+Vector3.UP*.50):
		urgency *= .40
	if urgency>.16:
		memory.remember_sound(best,world.simulation_time)
		if best.kind in [&"fall",&"shot",&"claws"]:
			alarm = urgency*(.17 if best.kind!=&"fall" else .28)
