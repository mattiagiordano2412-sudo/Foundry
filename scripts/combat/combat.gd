class_name SandboxCombat
extends Node

signal impact(point: Vector3, heavy: bool, sharp: bool)
signal wall_contact(point: Vector3, sharp: bool)
signal trace(from: Vector3, to: Vector3, radius: float)
signal started(attack: StringName)

const DATA := preload("res://assets/combat/catalog.json")
const FIST_RADIUS := .076
const BLADE_RADIUS := .027

var attacks: Dictionary = DATA.data.attacks
var routes: Dictionary = DATA.data.routes
var graph: MotionGraph
var claws: ClawRig
var body: CharacterBody3D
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

func committed() -> bool:
	return not active.is_empty() or (recovering and graph.current != &"")

func request_mode_switch() -> void:
	mode_switch_pending = not claws.stable() or claws.wanted != (claws.state == ClawRig.State.EXTENDED)
	clear_intent()

func phase() -> float:
	return graph.action_time/maxf(graph.duration,.01)

func tick_intent(delta: float, grounded: bool, in_air: bool, running: bool, lateral: float) -> void:
	paused_for = maxf(0,paused_for-delta)
	if grounded:
		air_spent = false
	if recovering and graph.current == &"":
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
			input_window = 0.0
		if in_air and active.context!="air":
			cancel_airborne()
		elif queued and grounded and progress>=float(active.link_at):
			var next := next_attack(mode,lateral)
			if next!=&"":
				begin(next,true)
		if not active.is_empty() and phase()>=minf(float(active.recover_at)+.13,.97):
			finish(false)
	else:
		since_attack += delta
		if since_attack>1.0 and route_has_advanced:
			route_index = (route_index+1)%3
			route_has_advanced = false
		if not mode_switch_pending and input_window>0 and claws.stable() and not committed():
			if in_air and not air_spent:
				begin(StringName(mode+"_air_attack"),false)
				air_spent = true
			elif grounded:
				var entry := opening_attack(mode,running)
				begin(entry,false)
	input_window = maxf(0,input_window-delta)

func opening_attack(mode: String, running: bool) -> StringName:
	if heavy_intent:
		return StringName(mode+("_heavy_attack" if mode=="claw" else "_heavy"))
	if running:
		return StringName(mode+"_running_attack")
	return StringName(mode+"_"+String(routes[mode][route_index][0]))

func next_attack(mode: String, lateral: float) -> StringName:
	var options: Array = active.links
	if chain>=5 or options.is_empty():
		return &""
	var selection := StringName(options[0])
	var route: Array = routes[mode][route_index]
	if route_position+1<route.size():
		var planned := StringName(mode+"_"+String(route[route_position+1]))
		if planned in options:
			selection = planned
	if heavy_intent and options.size()>1:
		for option in options:
			if String(option).ends_with("_heavy"):
				return StringName(option)
	if absf(lateral)>.42 and options.size()>1:
		for option in options:
			if StringName(option)!=selection:
				return StringName(option)
	return selection

func begin(name: StringName, link: bool) -> void:
	if link:
		assert(name in active.links and active_name in attacks[name].predecessors)
		route_position += 1
		chain += 1
	else:
		route_position = 0
		chain = 1
	active_name = name
	active = attacks[name]
	sharp = active.mode=="claw"
	strike_id += 1
	route_has_advanced = true
	since_attack = 0
	struck.clear()
	made_contact = false
	clear_intent()
	graph.play(name,.085 if link else .060,.10)
	previous = landmarks()
	previous_phase = 0.0
	started.emit(name)

func finish(obstacle: bool) -> void:
	var prefix := "claw_" if sharp else "unarmed_"
	var recovery_name := StringName(prefix+("combo_recovery" if made_contact and not obstacle else "missed_attack_recovery"))
	var air: bool = active.get("context","")=="air"
	active = {}
	active_name = &""
	previous.clear()
	clear_intent()
	if not air:
		graph.play(recovery_name,.085,.11)
		recovering = true
	else:
		graph.fade_action()

func cancel_airborne() -> void:
	active = {}
	active_name = &""
	previous.clear()
	clear_intent()
	recovering = false
	graph.fade_action()

func land() -> void:
	if active.get("context","")=="air":
		cancel_airborne()

func motion_velocity(initial: Vector3, desired: Vector3) -> Vector3:
	if active.is_empty():
		return desired
	var progress := phase()
	if active.context=="air":
		var drive := sin(PI*clampf(progress,0,1))*float(active.drive)
		return initial*.75+body.global_basis.z*drive
	if active.context=="run":
		var carry := float(active.drive)*(1.0-smoothstep(.15,.80,progress))
		return body.global_basis.z*carry
	return Vector3.ZERO

func landmarks() -> PackedVector3Array:
	var result := PackedVector3Array()
	var rig := graph.skeleton
	for side in 2:
		if sharp:
			for i in range(side*2,side*2+2):
				for t in [.10,.32,.54,.76,1.0]:
					result.append(claws.strike_point(i,t))
		else:
			var fist := rig.global_transform*rig.get_bone_global_pose(hands[side])
			result.append(fist*Vector3(0,.079,0))
	return result

func sample_pose() -> void:
	if active.is_empty():
		return
	var current := landmarks()
	var progress := phase()
	if paused_for>0.0 or progress<=previous_phase:
		previous = current
		return
	var space := body.get_world_3d().direct_space_state
	for strike in active.impacts.size():
		var window: Array = active.impacts[strike]
		var open: float = window[1]
		var close: float = window[2]
		if progress<open or previous_phase>close:
			continue
		var first := clampf(inverse_lerp(previous_phase,progress,open),0,1)
		var last := clampf(inverse_lerp(previous_phase,progress,close),0,1)
		var side := int(window[0])
		var per_hand := 10 if sharp else 1
		var start := 0 if side==2 else side*per_hand
		var end := current.size() if side==2 else start+per_hand
		var events: Array[Dictionary] = []
		for i in range(start,end):
			var from := previous[i].lerp(current[i],first)
			var to := previous[i].lerp(current[i],last)
			var radius := BLADE_RADIUS if sharp else FIST_RADIUS
			var contact := sweep.strike(space,from,to,radius)
			trace.emit(from,contact.endpoint,radius)
			events.append(contact)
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
		var enemy := area.get_meta(&"damageable",null) as SandboxDummy
		if not is_instance_valid(enemy):
			continue
		var key := Vector2i(enemy.identity,strike)
		if struck.has(key):
			continue
		var direction: Vector3 = hit.direction
		var upward := .42 if active.style=="uppercut" else .13
		var impulse := (direction*.59+body.global_basis.z*.69+Vector3.UP*upward).normalized()
		if enemy.receive_hit(active.damage,impulse*float(active.force),hit.point,strike_id*8+strike,area.name,&"claw" if sharp else &"fist",body):
			struck[key] = true
			made_contact = true
			impact.emit(hit.point,active.force>=3.55,sharp)
			paused_for = maxf(paused_for,tuning.impact_pause*(1.0 if active.force>=3.55 else .59))
	if wall and active.wall_interrupt:
		finish(true)
		wall_contact.emit(wall_point,sharp)
		return true
	return false
