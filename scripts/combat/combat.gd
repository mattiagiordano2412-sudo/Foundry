class_name SandboxCombat
extends Node

signal impact(point: Vector3, heavy: bool, sharp: bool)
signal wall_contact(point: Vector3, sharp: bool)
signal trace(from: Vector3, to: Vector3, radius: float)
signal started(attack: StringName)
signal hit_confirmed(point: Vector3, direction: Vector3, intensity: float, sharp: bool, defeated: bool, guarded: bool)
signal swing(sharp: bool, heavy: bool)
signal blade_arc(a: Vector3,b: Vector3,c: Vector3,d: Vector3)

const DATA := preload("res://assets/combat/catalog.json")
const PALM_RADIUS := .073
const KNUCKLE_RADIUS := .060
const FOOT_RADIUS := .076
const BLADE_RADIUS := .027

var attacks: Dictionary = DATA.data.attacks
var routes: Dictionary = DATA.data.routes
var graph: MotionGraph
var claws: ClawRig
var body: CharacterBody3D
var damage_multiplier := 1.0
var tuning: SandboxTuning
var sweep := HitSweep.new()
var active: Dictionary = {}
var active_name: StringName = &""
var previous := PackedVector3Array()
var hands: Array[int] = []
var struck := {}
var input_window := 0.0
var queued := false
var heavy_intent := false
var route_index := 0
var route_position := 0
var route_has_advanced := false
var chain := 0
var since_attack := 2.0
var strike_id := 0
var paused_for := 0.0
var sharp := false
var previous_phase := 0.0
var made_contact := false
var air_spent := false
var recovering := false
var mode_switch_pending := false
var route_mode := "unarmed"
var entry_speed := 0.0
var targets: DummySpawner
var assisted_target: SandboxDummy
var target_ray := PhysicsRayQueryParameters3D.new()
const TARGET_RANGE := 2.2
const MOVING_TARGET_RANGE := 3.2
var queued_heavy := false

func setup(actor: CharacterBody3D, motion: MotionGraph, weapons: ClawRig, settings: SandboxTuning) -> void:
	body = actor
	graph = motion
	claws = weapons
	tuning = settings
	for name in [&"Hand_L", &"Hand_R"]:
		hands.append(graph.skeleton.find_bone(name))
	for name in attacks:
		assert(graph.player.has_animation(name), "Missing combat animation: "+name)

func reset() -> void:
	assisted_target = null
	clear_intent()
	active = {}
	active_name = &""
	previous.clear()
	struck.clear()
	route_index = 0
	route_position = 0
	route_has_advanced = false
	route_mode = "unarmed"
	chain = 0
	since_attack = 2.0
	paused_for = 0.0
	air_spent = false
	recovering = false
	mode_switch_pending = false

func buffer(heavy := false) -> void:
	if mode_switch_pending:
		return
	input_window = tuning.attack_buffer
	heavy_intent = heavy

func clear_intent() -> void:
	input_window = 0.0
	queued = false
	heavy_intent = false
	queued_heavy = false

func committed() -> bool:
	return not active.is_empty() or (recovering and graph.current != &"")

func request_mode_switch() -> void:
	mode_switch_pending = not claws.stable() or claws.wanted != (claws.state == ClawRig.State.EXTENDED)
	clear_intent()

func phase() -> float:
	return graph.action_time/maxf(graph.duration,.01)

func tick_intent(delta: float, grounded: bool, in_air: bool, running: bool, lateral: float,
		feral := false, steering := Vector3.ZERO) -> void:

	if grounded:
		air_spent = false
	if not active.is_empty() and (graph.current != active_name or not graph.tree.active):
		# A replaced or stopped one-shot can no longer reach its recovery
		# marker. Drop the movement lock without touching the new animation.
		release_interrupted_attack()
	if recovering and not String(graph.current).ends_with("_recovery"):
		recovering = false
	if claws.stable() and claws.wanted == (claws.state == ClawRig.State.EXTENDED):
		mode_switch_pending = false
	var mode := "claw" if claws.state == ClawRig.State.EXTENDED else "unarmed"
	if mode!=route_mode:
		route_mode = mode
		route_index = 0
		route_has_advanced = false
	if not active.is_empty():
		var progress := phase()
		if input_window>0 and progress>=float(active.input_open) and progress<.89 and not mode_switch_pending:
			queued = true
			queued_heavy = heavy_intent
			input_window = 0.0
		elif input_window>0 and progress<float(active.input_open):
			input_window = maxf(input_window,delta*2)
		if in_air and active.context!="air":
			cancel_airborne()
		elif queued and (grounded or active.context=="air") and progress>=maxf(float(active.impacts.back()[2]), float(active.link_at)-(.035 if made_contact else 0.0)):
			var next := next_attack(mode,lateral)
			if next!=&"":
				begin(next,true,steering)
		if not active.is_empty() and phase()>=minf(float(active.recover_at)+.13,.97):
			finish(false)
	else:
		since_attack += delta
		if since_attack>1.0 and route_has_advanced:
			route_index = (route_index+1)%3
			route_has_advanced = false
		if not mode_switch_pending and input_window>0 and claws.stable() and (not committed() or (recovering and grounded and graph.action_time>=minf(.13,graph.duration*.50))):
			if in_air and not air_spent:
				begin(StringName(mode+"_air_heavy" if heavy_intent else mode+"_air_attack"),false,steering,true)
				air_spent = true
			elif grounded:
				var entry := opening_attack(mode,running,feral)
				begin(entry,false,steering,true)
	input_window = maxf(0,input_window-delta)

func opening_attack(mode: String, running: bool, feral := false) -> StringName:
	if feral:
		return StringName(mode+"_sprint_heavy" if heavy_intent else mode+"_sprint_attack")
	if heavy_intent:
		return StringName(mode+("_heavy_attack" if mode=="claw" else "_heavy"))
	if running:
		return StringName(mode+"_running_attack")
	return StringName(mode+"_"+String(routes[mode][route_index][0]))

func next_attack(mode: String, lateral: float) -> StringName:
	var options: Array = active.links
	if chain>=(2 if active.context=="air" else 5) or options.is_empty():
		return &""
	if queued_heavy:
		for option in options:
			if attacks[option].get("intent","light")=="heavy":
				return StringName(option)
		return &""
	var selection := &""
	for option in options:
		if attacks[option].get("intent","light")=="light" and attacks[option].get("style","")!="spin":
			selection = StringName(option)
			break
	var route: Array = routes[mode][route_index]
	if active.context!="air" and route_position+1<route.size():
		var planned := StringName(mode+"_"+String(route[route_position+1]))
		if planned in options:
			selection = planned
	elif mode=="claw" and route_index==0 and route_position==3 and chain==4 and active_name==&"claw_reverse_slash" and &"claw_spinning_attack" in options:
		# Keep the intentionally extended first route's fifth hit; an early reverse slash must not spin.
		selection = &"claw_spinning_attack"
	if absf(lateral)>.42 and options.size()>1:
		for option in options:
			if StringName(option)!=selection and attacks[option].get("intent","light")=="light" and attacks[option].get("style","")!="spin":
				return StringName(option)
	return selection

func begin(name: StringName, link: bool, steering := Vector3.ZERO, acquire_target := false) -> void:
	if link:
		assert(name in active.links and active_name in attacks[name].predecessors)
		route_position += 1
		chain += 1
	else:
		route_position = 0
		chain = 1
	active_name = name
	active = attacks[name]
	entry_speed = Vector2(body.velocity.x,body.velocity.z).length()
	if not link or not valid_target(assisted_target):
		assisted_target = choose_target(steering) if acquire_target or link else null
	sharp = active.mode=="claw"
	strike_id += 1
	route_has_advanced = true
	since_attack = 0
	struck.clear()
	made_contact = false
	clear_intent()
	graph.play(name,.077 if link else .055,.10,can_keep_stride() and steering.length_squared()>.06)
	previous = landmarks()
	previous_phase = 0.0
	started.emit(name)

func finish(obstacle: bool) -> void:
	var prefix := "claw_" if sharp else "unarmed_"
	var recovery_name := StringName(prefix+("combo_recovery" if made_contact and not obstacle else "missed_attack_recovery"))
	var air: bool = active.get("context","")=="air"
	if not obstacle and active.get("context","")=="ground" and chain>=3:
		# Cycle the authored routes after a completed combo, even if the player
		# starts the next sequence as soon as the recovery window opens.
		route_index = (route_index+1)%routes[route_mode].size()
		route_has_advanced = false
	assisted_target = null
	active = {}
	active_name = &""
	previous.clear()
	clear_intent()
	if not air:
		graph.play(recovery_name,.085,.11)
		recovering = true
	else:
		graph.fade_action()

func release_interrupted_attack() -> void:
	assisted_target = null
	active = {}
	active_name = &""
	previous.clear()
	struck.clear()
	clear_intent()
	paused_for = 0.0
	recovering = false

func cancel_airborne() -> void:
	release_interrupted_attack()
	graph.fade_action()

func land() -> void:
	if active.get("context","")=="air":
		cancel_airborne()

func motion_velocity(initial: Vector3, desired: Vector3, aim := Vector3.ZERO) -> Vector3:
	if active.is_empty():
		return desired
	var progress := phase()
	if active.context=="air":
		var drive := sin(PI*clampf(progress,0,1))*float(active.drive)
		return (desired if desired.length_squared()>.08 else initial*.94)+body.global_basis.z*drive
	if active.context in ["run","sprint"]:
		var carry := maxf(float(active.drive),entry_speed*.91)*(1.0-smoothstep(.15,.86,progress)*.76)
		return body.global_basis.z*carry
	var mobility := attack_mobility(progress)
	var requested := desired.limit_length(tuning.light_attack_speed if active.get("intent","light")=="light" else tuning.heavy_attack_speed)
	var steer := requested*mobility
	var target_distance := aim.length()
	# Only close space automatically when the stick is neutral.
	# Movement away from a locked target must stay responsive.
	if can_keep_stride() and target_distance>.86 and progress<float(active.impacts[0][1]) and requested.length_squared()<=.08:
		return aim.normalized()*minf((target_distance-.86)*6.0,tuning.aim_approach_speed)*tuning.aim_assist
	return steer

func can_keep_stride() -> bool:
	return active.get("context","")=="ground" and active.get("limb","")!="foot" and active.get("style","")!="spin"

func stride_weight(progress: float) -> float:
	if can_keep_stride():
		return 1.0
	if active.get("context", "") != "ground":
		return 0.0
	var opens: float = active.impacts[0][1]
	var closes: float = active.impacts.back()[2]
	var plant := smoothstep(maxf(0.0,opens-.25),opens-.14,progress)*(1.0-smoothstep(closes+.025,closes+.11,progress))
	return 1.0-plant

func attack_mobility(progress: float) -> float:
	if not can_keep_stride():
		return .75*stride_weight(progress)
	var opening: float = active.impacts[0][1]
	var closing: float = active.impacts.back()[2]
	var support := smoothstep(opening-.12,opening,progress)*(1.0-smoothstep(closing,closing+.11,progress))
	return 1.0-support*(.24 if active.get("intent","light")=="light" else .45)

func aim_vector() -> Vector3:
	if not valid_target(assisted_target):
		assisted_target = null
		return Vector3.ZERO
	return EnemyNavigation.planar(assisted_target.global_position-body.global_position)

func target_range() -> float:
	return MOVING_TARGET_RANGE if active.get("context","") in ["run","sprint"] else TARGET_RANGE

func valid_target(enemy: SandboxDummy) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.health<=0 or enemy.ragdoll.running:
		return false
	if enemy.state==SandboxDummy.State.GETTING_UP:
		return false
	var offset := enemy.global_position-body.global_position
	return (absf(offset.y)<1.9 and EnemyNavigation.planar(offset).length_squared()<=pow(target_range()+.45,2)
		and target_visible(enemy))

func target_visible(enemy: SandboxDummy) -> bool:
	target_ray.from = body.global_position+Vector3.UP*.95
	target_ray.to = enemy.global_position+Vector3.UP*.95
	target_ray.collision_mask = 1
	return body.get_world_3d().direct_space_state.intersect_ray(target_ray).is_empty()

func choose_target(steering: Vector3) -> SandboxDummy:
	if targets==null or tuning.aim_assist<=0:
		return null
	var heading := steering.normalized() if steering.length()>.35 else body.global_basis.z
	var chosen: SandboxDummy
	var best := -INF
	var range_squared := pow(target_range(),2)
	for enemy in targets.enemies:
		var step := EnemyNavigation.planar(enemy.global_position-body.global_position)
		var distance_squared := step.length_squared()
		if distance_squared>range_squared or distance_squared<.0025:
			continue
		var distance := sqrt(distance_squared)
		var alignment := (step/distance).dot(heading)
		# A close enemy can be picked up from the flank or behind. At longer
		# distances prefer the direction of the player's command.
		if distance>1.3 and alignment<.25:
			continue
		var score := 1.0-distance*.62+alignment*.48
		if score>best and valid_target(enemy):
			chosen = enemy
			best = score
	return chosen

func landmarks() -> PackedVector3Array:
	var result := PackedVector3Array()
	var rig := graph.skeleton
	for side in 2:
		if sharp:
			for i in range(side*2,side*2+2):
				for t in [.10,.32,.54,.76,1.0]:
					result.append(claws.strike_point(i,t))
		else:
			var bone := rig.find_bone(&"Foot_L" if side==0 else &"Foot_R") if active.get("limb","")=="foot" else hands[side]
			var limb := rig.global_transform*rig.get_bone_global_pose(bone)
			if active.get("limb","")=="foot":
				result.append(limb*Vector3(0,.083,0))
			else:
				# Sweep the fleshy centre and the knuckles instead of a
				# single point near the wrist pivot.
				result.append(limb*Vector3(0,.065,0))
				result.append(limb*Vector3(0,.126,0))
	return result

func sample_pose() -> void:
	if active.is_empty():
		return
	var current := landmarks()
	var progress := phase()
	if progress<=previous_phase:
		previous = current
		return
	var space := body.get_world_3d().direct_space_state
	for strike in active.impacts.size():
		var window: Array = active.impacts[strike]
		var open: float = window[1]
		var close: float = window[2]
		var cue := open-(.11 if float(active.force)>=3.55 else .08)
		if previous_phase<cue and progress>=cue:
			swing.emit(sharp,float(active.force)>=3.55)
		if progress<open or previous_phase>close:
			continue
		var first := clampf(inverse_lerp(previous_phase,progress,open),0,1)
		var last := clampf(inverse_lerp(previous_phase,progress,close),0,1)
		var side := int(window[0])
		var kick: bool = active.get("limb","")=="foot"
		var per_hand := 10 if sharp else (1 if kick else 2)
		var start := 0 if side==2 else side*per_hand
		var end := current.size() if side==2 else start+per_hand
		var events: Array[Dictionary] = []
		for i in range(start,end):
			var from := previous[i].lerp(current[i],first)
			var to := previous[i].lerp(current[i],last)
			var radius := BLADE_RADIUS if sharp else (FOOT_RADIUS if kick else (PALM_RADIUS if i%2==0 else KNUCKLE_RADIUS))
			var height := clampf(from.y-body.global_position.y,.28,1.52)
			var attachment := body.global_position+Vector3.UP*height
			var contact := sweep.strike(space,from,to,radius,attachment)
			trace.emit(from,contact.endpoint,radius)
			events.append(contact)
			if sharp and tuning.effects and tuning.claw_trail_time>0 and i%5==4 and (not tuning.low_power or i%10==4) and from.distance_squared_to(to)>.00025:
				var base := i-3
				blade_arc.emit(previous[base].lerp(current[base],first),from,to,previous[base].lerp(current[base],last))
			# Check the actual clipped blade for a wall even when the visible tip
			# never reaches its far side.
			if sharp and claws.blade_blocked(i/5):
				contact.wall = true
		if resolve_impact(events,strike):
			return
	previous = current
	previous_phase = progress

func resolve_impact(events: Array[Dictionary], strike: int) -> bool:
	var wall := false
	var wall_point := Vector3.ZERO
	var earliest_wall := 1.01
	for event in events:
		if event.wall and event.stop<=earliest_wall:
			wall = true
			wall_point = event.endpoint
			earliest_wall = event.stop
	var contacts: Array[Dictionary] = []
	for event in events:
		for hit in event.areas:
			if hit.time<=earliest_wall:
				hit.direction = (event.endpoint-event.origin).normalized()
				contacts.append(hit)
	contacts.sort_custom(func(a: Dictionary,b: Dictionary): return a.time<b.time)
	for hit in contacts:
		var area := hit.collider as Area3D
		var receiver := area.get_meta(&"damageable",null) as CharacterBody3D
		if not is_instance_valid(receiver) or not receiver.has_method(&"receive_hit") or receiver==body:
			continue
		var enemy := receiver as SandboxDummy
		var key := [receiver.get_instance_id(),strike]
		if struck.has(key):
			continue
		var direction: Vector3 = hit.direction
		var upward := .42 if active.style=="uppercut" else .13
		var impulse := (direction*.62+EnemyNavigation.planar(receiver.global_position-body.global_position).normalized()*.74+Vector3.UP*upward).normalized()
		if receiver.receive_hit(float(active.damage)*damage_multiplier,impulse*float(active.force),hit.point,strike_id*8+strike,area.name,&"claw" if sharp else &"fist",body,tuning):
			struck[key] = true
			made_contact = true
			impact.emit(hit.point,active.force>=3.55,sharp)
			var intensity := smoothstep(1.75,4.7,float(active.force))
			if float(active.force)>=3.55:
				intensity = maxf(.77,intensity)
			if chain>=3 or (active.impacts.size()>1 and strike==active.impacts.size()-1):
				intensity = minf(1.0,intensity+.13)
			var guarded: bool = enemy.condition.last.get("kind")==&"blocked" if enemy else bool(receiver.get_meta(&"guarded_last_hit",false))
			var defeated: bool = receiver.health<=0.0
			var duration := tuning.impact_pause*lerpf(tuning.light_pause_ratio,1.0,intensity)
			if defeated and tuning.impact_pause>0:
				duration += tuning.defeat_pause_bonus
			var tick := 1.0/Engine.physics_ticks_per_second
			var stop := ceilf(duration*(.5 if guarded else 1.0)/tick-.0001)*tick
			paused_for = maxf(paused_for,stop)
			if enemy:
				enemy.impact_hold = maxf(enemy.impact_hold,stop)
			hit_confirmed.emit(hit.point,impulse,intensity,sharp,defeated,guarded)
	if wall and active.wall_interrupt:
		finish(true)
		wall_contact.emit(wall_point,sharp)
		return true
	return false
