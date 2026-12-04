class_name MotionGraph
extends Node

const WALK := &"walk_cycle"
const RUN := &"run_cycle"
const SHORT_BOUND_END := .44

const CYCLES := ["idle_neutral", "unarmed_combat_idle", "claw_combat_idle",
	"walk_cycle", "run_cycle", "bipedal_sprint_loop", "hero_quadruped_sprint",
	"walk_backward", "strafe_left", "strafe_right"]
var player: AnimationPlayer
var pose := SecondaryPose.new()
var skeleton: Skeleton3D
var tree: AnimationTree
var guard_blend := 0.0
var guard_style := 0.0
var action_source: AnimationNodeAnimation
var shot: AnimationNodeOneShot
var upper_only := false
const UPPER := ["SpineLower","SpineUpper","Chest","Neck","Head","Clavicle_L","Clavicle_R","UpperArm_L","UpperArm_R",
	"Forearm_L","Forearm_R","Hand_L","Hand_R"]
var speed_blend := 0.0
var action_time := 0.0
var duration := 0.0
var current: StringName = &""
var idle_age := 0.0
var variation_seed := 0
var gait_phase := 0.0
var feral_phase := 0.0
var feral_long_bound := false
var run_mix := 0.0
var locomotion_direction := Vector2.UP
var direction_mix := 0.0
var quad_mix := 0.0
var quad_target := false
var quad_time := 0.0
var quad_exit_time := .20
var is_hero := false
var is_npc := false
var gait_walk: AnimationNodeAnimation
var gait_run: AnimationNodeAnimation
const NPC_CYCLES := ["npc_idle","npc_combat_idle","npc_weapon_idle","npc_idle_alert",
	"npc_idle_brute","npc_idle_runner","npc_idle_guard","npc_idle_gunner","npc_idle_coward",
	"npc_walk","npc_run","npc_sprint","npc_backpedal","npc_strafe_left","npc_strafe_right",
	"npc_patrol","npc_investigate","npc_armed_walk","npc_armed_run","npc_hurt_walk",
	"npc_brute_walk","npc_runner_run","npc_flee","npc_hands_up"]

func setup(model: Node3D, hero: bool, npc := false, archetype: StringName = &"") -> void:
	is_hero = hero
	is_npc = npc
	player = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	pose.setup(skeleton)
	for name in CYCLES+NPC_CYCLES:
		if player.has_animation(name):
			player.get_animation(name).loop_mode = Animation.LOOP_LINEAR
	tree = AnimationTree.new()
	tree.name = "MotionTree"
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.root_node = player.root_node
	add_child(tree)
	tree.anim_player = tree.get_path_to(player)
	tree.root_node = tree.get_path_to(player.get_node(player.root_node))
	var graph := AnimationNodeBlendTree.new()
	if hero or npc:
		var neutral := &"idle_neutral"
		if npc:
			var authored := StringName("npc_idle_"+String(archetype))
			neutral = authored if player.has_animation(authored) else &"npc_idle"
		graph.add_node(&"Neutral",animation(neutral),Vector2(-550,-40))
		var styles := AnimationNodeBlendSpace1D.new()
		styles.min_space = 0.0
		styles.max_space = 1.0
		styles.sync = true
		styles.add_blend_point(animation(&"npc_combat_idle" if npc else &"unarmed_combat_idle"),0,-1,&"fists")
		styles.add_blend_point(animation(&"npc_weapon_idle" if npc else &"claw_combat_idle"),1,-1,&"claws")
		graph.add_node(&"GuardStyle",styles,Vector2(-530,45))
		var idles := AnimationNodeBlend2.new()
		idles.sync = true
		graph.add_node(&"Idle",idles,Vector2(-340,0))
		graph.connect_node(&"Idle",0,&"Neutral")
		graph.connect_node(&"Idle",1,&"GuardStyle")
		var gait := AnimationNodeBlendSpace1D.new()
		gait.min_space = 0.0
		gait.max_space = 1.0
		gait.sync = true
		gait_walk = animation(&"npc_walk" if npc else WALK)
		gait_run = animation(&"npc_run" if npc else RUN)
		gait.add_blend_point(gait_walk, 0.0, -1, &"walk")
		gait.add_blend_point(gait_run, 1.0, -1, &"run")
		graph.add_node(&"Gait", gait, Vector2(-540, 180))
		graph.add_node(&"Cadence", AnimationNodeTimeScale.new(), Vector2(-340, 180))
		if hero:
			graph.add_node(&"BipedSprint",animation(&"bipedal_sprint_loop"),Vector2(-550,240))
			var biped := AnimationNodeBlend2.new()
			biped.sync = true
			graph.add_node(&"BipedPace",biped,Vector2(-490,220))
			graph.connect_node(&"BipedPace",0,&"Gait")
			graph.connect_node(&"BipedPace",1,&"BipedSprint")
			graph.add_node(&"FourContact",animation(&"hero_quadruped_sprint"),Vector2(-620,340))
			graph.add_node(&"FeralSeek",AnimationNodeTimeSeek.new(),Vector2(-540,320))
			graph.connect_node(&"FeralSeek",0,&"FourContact")
			var sprint_blend := AnimationNodeBlend2.new()
			sprint_blend.sync = true
			graph.add_node(&"Sprint",sprint_blend,Vector2(-440,245))
			graph.connect_node(&"Sprint",0,&"BipedPace")
			graph.connect_node(&"Sprint",1,&"FeralSeek")
			var side_steps := AnimationNodeBlendSpace2D.new()
			side_steps.sync = true
			side_steps.add_blend_point(animation(&"walk_cycle"), Vector2.UP, -1, &"forward")
			side_steps.add_blend_point(animation(&"walk_backward"), Vector2.DOWN, -1, &"backward")
			side_steps.add_blend_point(animation(&"strafe_left"), Vector2.LEFT, -1, &"left")
			side_steps.add_blend_point(animation(&"strafe_right"), Vector2.RIGHT, -1, &"right")
			graph.add_node(&"SideSteps", side_steps, Vector2(-554,395))
			var direction_blend := AnimationNodeBlend2.new()
			direction_blend.sync = true
			graph.add_node(&"Direction", direction_blend, Vector2(-390,300))
			graph.connect_node(&"Direction",0,&"Sprint")
			graph.connect_node(&"Direction",1,&"SideSteps")
			graph.connect_node(&"Cadence",0,&"Direction")
		else:
			graph.connect_node(&"Cadence",0,&"Gait")
		var locomotion := AnimationNodeBlend2.new()
		locomotion.sync = true
		graph.add_node(&"Locomotion", locomotion, Vector2(-130, 15))
		graph.connect_node(&"Locomotion", 0, &"Idle")
		graph.connect_node(&"Locomotion", 1, &"Cadence")
	else:
		graph.add_node(&"Idle",animation(&"idle_neutral"),Vector2(-380,0))
	action_source = animation(&"idle_neutral")
	graph.add_node(&"ActionClip", action_source, Vector2(-320, 230))
	graph.add_node(&"ActionSpeed", AnimationNodeTimeScale.new(), Vector2(-120, 230))
	graph.connect_node(&"ActionSpeed", 0, &"ActionClip")
	shot = AnimationNodeOneShot.new()
	shot.fadein_time = 0.065
	shot.fadeout_time = 0.12
	shot.mix_mode = AnimationNodeOneShot.MIX_MODE_BLEND
	shot.sync = true
	if hero or npc:
		var imported := player.get_animation(&"npc_armed_walk" if npc else &"claws_extend_moving")
		for track in imported.get_track_count():
			var path := imported.track_get_path(track)
			if String(path.get_concatenated_subnames()) in UPPER:
				shot.set_filter_path(path,true)
	graph.add_node(&"Action", shot, Vector2(90, 40))
	graph.connect_node(&"Action", 0, &"Locomotion" if hero or npc else &"Idle")
	graph.connect_node(&"Action", 1, &"ActionSpeed")
	graph.connect_node(&"output", 0, &"Action")
	tree.tree_root = graph
	tree.active = true

func animation(clip: StringName) -> AnimationNodeAnimation:
	assert(player.has_animation(clip), "AnimationTree source missing: " + str(clip))
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	return node

func play(clip: StringName, fade_in := 0.065, fade_out := 0.12, upper := false, playback_speed := 1.0) -> void:
	assert(player.has_animation(clip), "Animation missing: " + str(clip))
	var replacing := current != &"" and current != clip and (
		action_time < duration or player.get_animation(current).loop_mode != Animation.LOOP_NONE)
	if replacing:
		pose.capture_transition(clampf(fade_in*1.25,0.07,0.18),[],UPPER if upper else [])
	pose.restore_base()
	upper_only = upper
	shot.filter_enabled = upper
	shot.fadein_time = 0.0 if replacing else fade_in
	shot.fadeout_time = fade_out
	action_source.animation = clip
	tree.set("parameters/ActionSpeed/scale", playback_speed)
	duration = player.get_animation(clip).length / playback_speed
	action_time = 0.0
	current = clip
	tree.set("parameters/Action/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	tree.advance(0.0)

func preserve_stride(clip: StringName) -> void:
	set_action_stride(clip,true)

func set_action_stride(clip: StringName,enabled: bool) -> void:
	if current==clip and upper_only!=enabled:
		pose.capture_transition(.10 if enabled else minf(.075,duration*.12),UPPER)
		upper_only = enabled
		shot.filter_enabled = enabled


func four_contact(active: bool, interrupted := false) -> void:
	quad_target = active
	if active:
		# Start from the gather entering sprint, whatever phase the last
		# sprint stopped on. The biped gait keeps its own uninterrupted phase.
		tree.set("parameters/FeralSeek/seek_request",.06)
	else:
		quad_exit_time = .11 if interrupted else .22

func fade_action() -> void:
	tree.set("parameters/Action/request",AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	current = &""
	upper_only = false

func clear() -> void:
	current = &""
	action_time = 0.0
	duration = 0.0
	upper_only = false
	idle_age = 0.0
	guard_blend = 0.0
	guard_style = 0.0
	quad_time = 0.0
	feral_phase = 0.0
	feral_long_bound = false
	quad_mix = 0.0
	quad_target = false
	if is_hero:
		locomotion_direction = Vector2.UP
		direction_mix = 0.0
		tree.set("parameters/Direction/blend_amount",0.0)
		tree.set("parameters/Sprint/blend_amount",0.0)
	tree.set("parameters/Action/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)

func tick(delta: float, speed := 0.0, walk := 2.25, run := 4.85, guard := 0, attention := 1.0,
		step_direction := Vector2.UP) -> void:
	if not tree.active:
		return
	action_time += delta
	if speed > 0.14 or (current != &"" and not String(current).begins_with("idle_")):
		idle_age = 0.0
	else:
		idle_age += delta
	if not is_npc and idle_age > 10.0+variation_seed%8*.76 and current == &"" and guard == 0:
		play(&"idle_variation_01" if variation_seed%2 == 0 else &"idle_variation_02",0.30,0.44)
		idle_age = 0.0
		variation_seed += 1
	if is_hero or is_npc:
		if speed > 0.20 and String(current).begins_with("idle_"):
			tree.set("parameters/Action/request",AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			current = &""
		var guard_ease := 1.0-exp(-9.0*delta)
		if guard>0:
			guard_style = lerpf(guard_style,float(guard==2),guard_ease)
		guard_blend = lerpf(guard_blend,attention if guard>0 else 0.0,guard_ease)
		tree.set("parameters/GuardStyle/blend_position",guard_style)
		tree.set("parameters/Idle/blend_amount",guard_blend)
		speed_blend = lerpf(speed_blend, speed, 1.0 - exp(-15.0 * delta))
		run_mix = clampf(inverse_lerp(walk, run, speed_blend), 0.0, 1.0)
		var gait_speed := lerpf(1.50,2.43,run_mix)
		if is_hero:
			var biped_sprint := smoothstep(run*.97,run+1.12,speed_blend)
			tree.set("parameters/BipedPace/blend_amount",biped_sprint)
			quad_time = move_toward(quad_time,float(quad_target),delta/(.43 if quad_target else quad_exit_time))
			quad_mix = smoothstep(0.0,1.0,quad_time)
			tree.set("parameters/Sprint/blend_amount",quad_mix)
			# Authored contact travel divided by stance time at clip speed 1.
			# A longer stride covers the same ground with fewer steps.
			var cycle := player.get_animation(WALK).length
			var stride_speed := lerpf(.87/(.56*cycle),1.03/(.43*cycle),run_mix)*lerpf(1.0,1.06,biped_sprint)
			gait_speed = lerpf(stride_speed,7.15,quad_mix)
			var direction_ease := 1.0-exp(-15.0*delta)
			locomotion_direction = locomotion_direction.lerp(step_direction,direction_ease)
			direction_mix = lerpf(direction_mix,clampf((1.0-step_direction.dot(Vector2.UP))*1.6,0.0,1.0),direction_ease)
			tree.set("parameters/SideSteps/blend_position",locomotion_direction)
			tree.set("parameters/Direction/blend_amount",direction_mix)
			gait_speed = lerpf(gait_speed,.60/(.56*cycle),direction_mix)
		var gait_weight := smoothstep(.14,1.13,speed_blend)
		if is_hero:
			gait_weight = smoothstep(.10,.78,speed_blend)
			gait_speed *= lerpf(.76,1.0,gait_weight)
		var cadence := clampf(speed_blend/gait_speed,0.0,2.05)
		tree.set("parameters/Gait/blend_position", run_mix)
		tree.set("parameters/Cadence/scale", cadence)
		tree.set("parameters/Locomotion/blend_amount", gait_weight)
	pose.restore_base()
	tree.advance(delta)
	if is_hero or is_npc:
		var cycle_length: float = tree.get("parameters/Gait/walk/current_length")
		if cycle_length>0.0:
			var cycle_position: float = tree.get("parameters/Gait/walk/current_position")
			gait_phase = fposmod(cycle_position/cycle_length,1.0)
	if is_hero:
		var bound_length: float = tree.get("parameters/FourContact/current_length")
		if bound_length>0.0:
			var bound_position: float = tree.get("parameters/FourContact/current_position")
			var cycle := fposmod(bound_position/bound_length,1.0)
			feral_long_bound = cycle>=SHORT_BOUND_END
			feral_phase = inverse_lerp(SHORT_BOUND_END,1.0,cycle) if feral_long_bound else cycle/SHORT_BOUND_END
	if current != &"" and action_time >= duration and not player.get_animation(current).loop_mode:
		current = &""
		upper_only = false
