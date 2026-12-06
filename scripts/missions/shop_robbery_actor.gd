extends Node3D
## Mission cast uses the same skinned models as the city, with distinct performances.
## Actor forward is +Z. Position / escape path is controlled by the encounter.

const Appearance := preload("res://scripts/civilians/appearance.gd")
const CLERK := [&"idle", &"startle", &"handoff", &"recover"]
const CUSTOMER := [&"idle", &"duck", &"flee", &"recover", &"film"]
const ROBBER := [&"idle", &"demand", &"startle", &"flee", &"surrender", &"struggle"]
const STARTLE_SECONDS := .44
const HANDOFF_CONTACT := 1.22
const HANDOFF_SECONDS := 1.65
const DUCK_SECONDS := .48
const RECOVER_SECONDS := .75
# Channels: shoulder pitch R/L, elbows R/L, torso pitch/roll, head pitch/yaw,
# knee compression, wrist pitch R, and shoulders' lateral openings R/L.
const REST := [0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.]
const BOARDS := {
	&"idle_clerk": [[0.,[.18,.24,.63,.54,.07,0.,.26,-.12,0.,.06,.08,.08]],
		[.52,[.24,.15,.65,.49,.09,.04,.33,.13,0.,.16,.06,.12]],
		[1.20,[.16,.22,.59,.56,.05,-.03,.18,.27,0.,.03,.10,.08]],
		[2.05,[.18,.24,.63,.54,.07,0.,.26,-.12,0.,.06,.08,.08]]],
	&"idle_customer": [[0.,[.05,.14,.12,.44,.03,.04,.13,-.30,0.,0.,0.,.02]],
		[1.04,[.11,.18,.17,.48,.015,.045,.05,.22,.08,0.,.06,.12]],
		[2.30,[.05,.14,.12,.44,.03,.04,.13,-.30,0.,0.,0.,.02]]],
	&"startle": [[0.,REST],
		[.105,[1.12,.85,1.08,1.24,-.24,-.17,-.16,.16,.28,.18,.35,.29]],
		[.25,[.85,1.08,1.10,1.07,-.12,.12,-.08,-.11,.2,.24,.31,.38]],
		[.44,[.78,.96,1.03,1.10,-.08,.04,.01,0.,.15,.22,.29,.35]]],
	&"handoff": [[0.,REST],
		[.19,[.47,.73,.96,1.02,.08,.16,.26,-.12,.21,.08,.12,.23]],
		[.56,[.53,.61,.53,.80,.23,.09,.31,-.18,.27,-.16,.12,.23]],
		[.83,[.79,.65,.48,.76,.17,.01,.14,-.07,.2,-.18,.10,.24]],
		[1.22,[1.53,.59,.08,.75,.32,-.17,.02,.04,.18,-.21,-.12,.20]],
		[1.42,[1.53,.59,.08,.75,.32,-.17,.02,.04,.18,-.21,-.12,.20]],
		[1.65,[.56,.54,.78,.62,.06,-.07,.15,.23,.14,.02,.15,.24]]],
	&"duck": [[0.,REST],
		[.095,[.50,.81,.76,.99,.22,-.06,.08,-.14,.42,0.,.14,.30]],
		[.26,[.94,1.13,.97,1.01,.57,-.16,-.16,-.29,.89,0.,.13,.31]],
		[.48,[.77,1.01,.84,.97,.45,-.08,-.04,.24,.76,0.,.15,.31]]],
	&"film": [[0.,REST],[.25,[.32,.48,.76,1.15,.04,.16,.12,-.14,.18,0.,.09,.22]],
		[.65,[.58,.81,1.0,1.25,.04,-.04,-.12,.10,.04,.26,.12,.08]]],
	&"demand": [[0.,REST],[.31,[1.27,.39,.45,.76,.14,-.17,.08,.28,.09,.0,.08,.25]]],
	&"struggle": [[0.,[.74,.51,1.16,.83,.17,-.22,.02,.22,.33,0.,.49,.18]],
		[.25,[.43,.93,.87,1.14,.28,.23,.12,-.20,.49,0.,.12,.51]],
		[.52,[.74,.51,1.16,.83,.17,-.22,.02,.22,.33,0.,.49,.18]]],
	&"surrender": [[0.,REST],[.28,[1.13,1.18,.92,1.0,-.06,.08,.16,.03,.21,0.,.28,.33]],
		[.73,[1.14,1.29,1.03,1.12,.17,.03,.26,0.,.95,.15,.38,.42]]],
	&"recover": [[0.,REST], [.22,[.29,.47,.44,.66,.16,.08,.11,-.38,.22,.02,.16,.13]],
		[.52,[.13,.30,.24,.48,.09,-.05,.05,.34,.06,0.,.03,.10]],
		[.75,REST]],
}

var role: StringName
var current_clip := &"idle"
var clip_time := 0.0
var appearance: Appearance
var rig: Skeleton3D
var joints := {}
var axes := {}
var rest_backup: Array = REST.duplicate()
var channels: Array = REST.duplicate()
var current_pace := 0.0
## Set this if the world uses a different flee speed; avoids lazy shuffle at high speed.
var flee_pace := 2.85
var phone: MeshInstance3D

func configure(new_role: StringName) -> void:
	if appearance != null or new_role not in [&"clerk", &"customer", &"robber"]:
		return
	role = new_role
	var clerk := role == &"clerk"
	var robber := role==&"robber"
	name = "ShopClerk" if clerk else ("RobberySuspectPose" if robber else "ShopWitness")
	appearance = Appearance.new()
	appearance.fit({"id":9903 if robber else (9901 if clerk else 9902), "height":1.68 if clerk else 1.76,
		"stride":.45 if clerk else .47,"frame":3 if clerk else 5,"cut":3 if robber else (2 if clerk else 1),
		"hair":7 if clerk else 10,"hair_color":Color("#392d34") if clerk else Color("#bc8457"),
		"face":2 if clerk else 5,"wardrobe":6 if clerk else 15,"prop":0 if robber else (2 if clerk else 18),
		"fabric":Color("#292e48") if robber else (Color("#258781") if clerk else Color("#c65b44")),"accent":Color("#e4c28e")})
	add_child(appearance)
	rig = appearance.skeleton
	for key: StringName in [&"Pelvis",&"Chest",&"Head",&"UpperArm_R",&"UpperArm_L",
			&"Forearm_R",&"Forearm_L",&"Hand_R",&"Thigh_R",&"Thigh_L",
			&"Shin_R",&"Shin_L",&"Foot_R",&"Foot_L"]:
		var index := rig.find_bone(key)
		joints[key] = index
		axes[key] = rig.get_bone_global_rest(index).basis.inverse()
	# Reset / load never leave the actor in an arbitrary anim or unposed wardrobe.
	play_role(&"idle", true)

func play_role(clip: StringName, restart := false) -> void:
	if clip not in (CLERK if role == &"clerk" else (ROBBER if role==&"robber" else CUSTOMER)):
		return
	if clip == current_clip and not restart:
		return
	rest_backup = channels.duplicate()
	current_clip = clip
	clip_time = 0.0

func _physics_process(delta: float) -> void:
	if rig == null:
		return
	clip_time += delta
	var timing := clip_time
	var target: Array
	if current_clip == &"flee":
		var sweep := smoothstep(.10,.82,timing)
		var pulse := sin(timing*36.0)
		var glance := .65*exp(-pow((timing-.81)*3.05,2))
		target = [.32+.085*pulse,.12-.065*pulse,.43,.33,.25-.07*sweep,.06*pulse,-.11,-glance,.02,0.,.04,.04]
	else:
		var key := current_clip
		if key == &"idle":
			key = &"idle_clerk" if role == &"clerk" else &"idle_customer"
			timing = fposmod(timing, 2.05 if role == &"clerk" else 2.30)
		if key==&"struggle": timing=fposmod(timing,.52)
		target = sample(BOARDS[key], timing)
	var blend := smoothstep(0.0, .145, clip_time)
	for i in channels.size():
		channels[i] = lerpf(rest_backup[i], target[i], blend)
	var speed := flee_pace if current_clip == &"flee" else 0.0
	current_pace = move_toward(current_pace, speed, delta*(13.0 if speed > 0 else 20.0))
	appearance.pose(delta,current_pace,0,0.,0.)
	var crouch: float = channels[8]
	var planted := 1.0-smoothstep(.15,1.35,current_pace)
	crouch *= planted
	# Fold both knee chains; the pelvis drops by the same leg-length loss, so
	# a stationary recoil / crouch reads as bending, not sliding through the floor.
	var pelvis: int = joints[&"Pelvis"]
	var p := rig.get_bone_pose_position(pelvis)
	p.y -= .523*(1.-cos(crouch))
	p.z -= sin(crouch)*.12
	rig.set_bone_pose_position(pelvis,p)
	for side: String in ["_R","_L"]:
		joint(StringName("Thigh"+side),Vector3(-crouch,0.,0.))
		joint(StringName("Shin"+side),Vector3(crouch*1.95,0.,0.))
		joint(StringName("Foot"+side),Vector3(-crouch*.95,0.,0.))
	joint(&"Chest",Vector3(channels[4],0.,channels[5]))
	joint(&"Head",Vector3(channels[6],channels[7],0.))
	var presentation := smoothstep(.83, HANDOFF_CONTACT, clip_time)*(1.-smoothstep(1.42,HANDOFF_SECONDS,clip_time)) if current_clip == &"handoff" else 0.
	joint(&"UpperArm_R",Vector3(-channels[0],presentation*.36,-channels[10]))
	joint(&"UpperArm_L",Vector3(-channels[1],0.,channels[11]))
	joint(&"Forearm_R",Vector3(-channels[2],0.,0.))
	joint(&"Forearm_L",Vector3(-channels[3],0.,0.))
	joint(&"Hand_R",Vector3(channels[9],0.,0.))
	appearance.follow(appearance.head_follow,0,Vector3(0,1.47,0))
	appearance.follow(appearance.chest_follow,1,Vector3(0,1.01,0))
	if current_clip==&"film" and clip_time>.34:
		show_phone()
	elif is_instance_valid(phone):
		phone.hide()
	if current_clip == &"recover" and clip_time >= RECOVER_SECONDS:
		play_role(&"idle")

func show_phone() -> void:
	if not is_instance_valid(phone):
		phone=MeshInstance3D.new()
		var shape:=BoxMesh.new()
		shape.size=Vector3(.076,.131,.021)
		phone.mesh=shape
		var mat:=StandardMaterial3D.new()
		mat.albedo_color=Color("#171c27")
		phone.material_override=mat
		add_child(phone)
	phone.show()
	phone.global_position=handoff_anchor()
	phone.global_rotation.y=global_rotation.y

## World anchor for a prop handed to the player. The palm is ahead of the wrist
## along the hand bone; the encounter owns when a prop is shown or released.
func handoff_anchor() -> Vector3:
	var hand: int = joints[&"Hand_R"]
	var palm := rig.get_bone_global_pose(hand)*Vector3(0,.10,0)
	return rig.to_global(palm)

func sample(board: Array, t: float) -> Array:
	for i in range(1, board.size()):
		var end: Array = board[i]
		if t <= end[0]:
			var start: Array = board[i-1]
			var u := smoothstep(start[0],end[0],t)
			var pose: Array = []
			for j in REST.size():
				pose.append(lerpf(start[1][j],end[1][j],u))
			return pose
	return board[-1][1]

func joint(key: StringName, angles: Vector3) -> void:
	var index: int = joints[key]
	var axis: Basis = axes[key]
	var offset := Quaternion(axis.x,angles.x)*Quaternion(axis.y,angles.y)*Quaternion(axis.z,angles.z)
	rig.set_bone_pose_rotation(index,rig.get_bone_pose_rotation(index)*offset)
