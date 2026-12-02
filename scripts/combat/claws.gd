class_name ClawRig
extends Node3D

signal motion(clip: StringName)
signal metal
enum State { RETRACTED, EXTENDING, EXTENDED, RETRACTING }
const CLIP_CONTEXTS := ["idle","moving","combat"]
const BLADE_LENGTH := 0.244
const BLADE_CURVE := .031
const BLADE: PackedScene = preload("res://assets/characters/claw.glb")

var graph: MotionGraph
var tips: Array[float] = []
var duration := .46
var active_clip: StringName
var finishes: Array[ShaderMaterial] = []
var surface_check := PhysicsRayQueryParameters3D.new()
var state := State.RETRACTED
var wanted := false
var travel := 0.0
var fraction := 0.0
var skeleton: Skeleton3D
var bones: Array[int] = []
var blades: Array[Node3D] = []

func setup(motion_graph: MotionGraph) -> void:
	graph = motion_graph
	skeleton = graph.skeleton
	surface_check.collision_mask = 1
	surface_check.hit_from_inside = true
	for side in ["L", "R"]:
		for n in [1, 2]:
			var art := BLADE.instantiate() as Node3D
			add_child(art)
			var steel := ShaderMaterial.new()
			steel.shader = preload("res://assets/steel_reveal.gdshader")
			finishes.append(steel)
			if art is MeshInstance3D:
				art.material_override = steel
			for mesh in art.find_children("*","MeshInstance3D",true,false):
				mesh.material_override = steel
			art.hide()
			blades.append(art)
			bones.append(skeleton.find_bone("Claw%d_%s" % [n, side]))
			tips.append(0.0)

func stable() -> bool:
	return state == State.RETRACTED or state == State.EXTENDED

func request() -> void:
	wanted = not wanted

func reset() -> void:
	state = State.RETRACTED
	wanted = false
	travel = 0.0
	fraction = 0.0
	tips.fill(0.0)
	for blade in blades:
		blade.hide()

func tick(delta: float, may_begin: bool, moving: bool, combat_ready: bool) -> void:
	if stable():
		if not may_begin or wanted==(state==State.EXTENDED):
			return
		state = State.EXTENDING if wanted else State.RETRACTING
		travel = 0.0
		var context: String = CLIP_CONTEXTS[1 if moving else (2 if combat_ready else 0)]
		active_clip = StringName("claws_"+("extend_" if wanted else "retract_")+context)
		duration = graph.player.get_animation(active_clip).length
		motion.emit(active_clip)
	var prior := travel
	travel = minf(1.0,travel+delta/duration)
	var cue := .36 if state==State.EXTENDING else .27
	if prior<cue and travel>=cue:
		metal.emit()
	if state==State.EXTENDING:
		fraction = smoothstep(.31,.77,travel)
	else:
		fraction = 1.0-smoothstep(.22,.74,travel)
	if travel>=1.0:
		state = State.EXTENDED if state==State.EXTENDING else State.RETRACTED

func strike_point(blade_index: int, portion: float) -> Vector3:
	var last := tips[blade_index]/BLADE_LENGTH
	return blades[blade_index].to_global(centerline(clampf(portion,minf(1.0-fraction,last),last)))

func centerline(t: float) -> Vector3:
	return Vector3(0,BLADE_LENGTH*t,BLADE_CURVE*t*t)

func blade_blocked(index: int) -> bool:
	return tips[index]<BLADE_LENGTH-.015

func sync_pose() -> void:
	# Slide the rigid geometry through its socket and discard fragments inside the hand.
	var hidden := BLADE_LENGTH*(1.0-fraction)
	for i in blades.size():
		var blade := blades[i]
		blade.visible = fraction > 0.006
		if blade.visible:
			var pose := (skeleton.global_transform * skeleton.get_bone_global_pose(bones[i])).orthonormalized()
			var first := hidden/BLADE_LENGTH
			# Keep the exposed part of the curved centerline rooted in the socket.
			pose.origin -= pose.basis*centerline(first)
			blade.global_transform = pose
			var tip := BLADE_LENGTH+.002
			var middle := lerpf(first,1.0,.5)
			var space := get_world_3d().direct_space_state
			surface_check.from = pose*centerline(first)
			for sample in [middle,1.0]:
				surface_check.to = pose*centerline(sample)
				var obstruction := space.intersect_ray(surface_check)
				if not obstruction.is_empty():
					tip = clampf((pose.affine_inverse()*Vector3(obstruction.position)).y-.006,hidden-.002,BLADE_LENGTH)
					break
				surface_check.from = surface_check.to
			tips[i] = clampf(tip,0,BLADE_LENGTH)
			finishes[i].set_shader_parameter(&"hidden_length",hidden)
			finishes[i].set_shader_parameter(&"visible_tip",tip)
		else:
			tips[i] = 0.0
