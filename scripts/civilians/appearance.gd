extends Node3D
## NPCs share the hero's continuous skinned body and rig. The fit, hair,
## uniforms and animation timing are independent of the hero.

const BASE := preload("res://assets/characters/player.glb")
const CLOTH := preload("res://scripts/civilians/clothing.gdshader")
const FABRIC := preload("res://assets/environment/detail/materials.png")
const Finish := preload("res://scripts/graphics/production_finish.gd")
const Gesture := preload("res://scripts/civilians/reaction_motion.gd").Gesture
const JOINTS := [&"Head",&"Chest",&"UpperArm_R",&"UpperArm_L",&"Forearm_R",&"Forearm_L"]
static var sphere := SphereMesh.new()
static var cube := BoxMesh.new()
static var cylinder := CylinderMesh.new()
static var plain: StandardMaterial3D
static var wardrobe_cache := {}

var person: Dictionary
var model: Node3D
var body: MeshInstance3D
var skeleton: Skeleton3D
var motion: AnimationTree
var action_track := AnimationNodeAnimation.new()
var fall_track := AnimationNodeAnimation.new()
var bend := Vector3.ZERO
var joints := PackedInt32Array()
var axes: Array[Basis] = []
var head_follow: MeshInstance3D
var chest_follow: MeshInstance3D
var gait := 0.0
var gesture_weight := Vector2.ZERO
var gaze := Vector2.ZERO

class Part:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func add_shape(mesh: PrimitiveMesh, at: Vector3, size: Vector3, tint: Color, roll := 0.0) -> void:
		var arrays := mesh.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var base := points.size()
		var spin := Basis(Vector3.BACK,roll)
		for i in vertices.size():
			points.append(at+spin*(vertices[i]*size))
			normals.append((spin*(directions[i]/size)).normalized())
			colors.append(tint)
		for index in faces:
			indices.append(base+index)

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var art := ArrayMesh.new()
		art.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return art

static func initialize_palette() -> void:
	if plain:
		return
	sphere.radial_segments = 16
	sphere.rings = 7
	cylinder.radial_segments = 12
	cylinder.rings = 0
	plain = StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	plain.vertex_color_is_srgb = true
	plain.roughness = .78

func fit(identity: Dictionary) -> void:
	initialize_palette()
	person = identity
	model = BASE.instantiate()
	add_child(model)
	skeleton = model.get_node("Rig/Skeleton3D")
	body = skeleton.get_node("Body")
	var eyes: MeshInstance3D = skeleton.get_node("Eye whites")
	var contours: MeshInstance3D = skeleton.get_node("Face contours")
	var id: int = person.id
	if not wardrobe_cache.has(id):
		if wardrobe_cache.size()>=32:
			wardrobe_cache.erase(wardrobe_cache.keys()[0])
		wardrobe_cache[id] = [
			refit(body.mesh,person,0),refit(eyes.mesh,person,1),refit(contours.mesh,person,2),
			make_hair(person),make_gear(person),make_clothing(person),
		]
	var wardrobe: Array = wardrobe_cache[id]
	body.mesh = wardrobe[0]
	body.set_surface_override_material(0,wardrobe[5])
	eyes.mesh = wardrobe[1]
	contours.mesh = wardrobe[2]
	eyes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contours.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head_follow = mount(wardrobe[3])
	chest_follow = mount(wardrobe[4])
	for joint in JOINTS:
		var bone := skeleton.find_bone(joint)
		joints.append(bone)
		axes.append(skeleton.get_bone_global_rest(bone).basis.inverse())
	scale = Vector3.ONE*(float(person.height)/1.715)

func _ready() -> void:
	var player: AnimationPlayer = model.get_node("AnimationPlayer")
	var mixer := AnimationNodeBlendTree.new()
	for clip: StringName in [&"idle_neutral",&"walk_cycle",&"run_cycle"]:
		var track := AnimationNodeAnimation.new()
		track.animation = clip
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		mixer.add_node(clip,track)
	mixer.add_node(&"Cadence",AnimationNodeTimeScale.new())
	mixer.add_node(&"Stride",AnimationNodeBlend2.new())
	mixer.add_node(&"Gait",AnimationNodeBlend2.new())
	action_track.animation = &"unarmed_jab_left"
	fall_track.animation = &"fall_front"
	mixer.add_node(&"ActionClip",action_track)
	mixer.add_node(&"FallClip",fall_track)
	mixer.add_node(&"Reaction",AnimationNodeBlend2.new())
	mixer.add_node(&"ReactionTime",AnimationNodeTimeSeek.new())
	mixer.add_node(&"Collapse",AnimationNodeBlend2.new())
	mixer.connect_node(&"Stride",0,&"walk_cycle")
	mixer.connect_node(&"Stride",1,&"run_cycle")
	mixer.connect_node(&"Cadence",0,&"Stride")
	mixer.connect_node(&"Gait",0,&"idle_neutral")
	mixer.connect_node(&"Gait",1,&"Cadence")
	mixer.connect_node(&"ReactionTime",0,&"ActionClip")
	mixer.connect_node(&"Reaction",0,&"Gait")
	mixer.connect_node(&"Reaction",1,&"ReactionTime")
	mixer.connect_node(&"Collapse",0,&"Reaction")
	mixer.connect_node(&"Collapse",1,&"FallClip")
	mixer.connect_node(&"output",0,&"Collapse")
	motion = AnimationTree.new()
	motion.tree_root = mixer
	motion.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(motion)
	motion.anim_player = motion.get_path_to(player)
	motion.root_node = motion.get_path_to(model)
	motion.active = true
	motion.advance(.08+fposmod(gait*.21,1.0))
	pose(.05,0.0,0,0.0,0.0)

func mount(mesh: ArrayMesh) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = plain
	add_child(piece)
	return piece

static func refit(source: ArrayMesh, profile: Dictionary, part: int) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var uv := PackedVector2Array()
	var depth := PackedVector2Array()
	uv.resize(positions.size())
	depth.resize(positions.size())
	for i in positions.size():
		var vertex := positions[i]
		var normal := normals[i]
		var stretch := proportions(profile,vertex)
		if part==0:
			uv[i] = Vector2(vertex.x,vertex.y)
			depth[i] = Vector2(vertex.z,0.0)
			var coat := smoothstep(.60,.74,vertex.y)*(1.0-smoothstep(1.11,1.22,vertex.y))
			var style: int = profile.wardrobe
			var work_boot := style in [6,7]
			var toe := 1.0-smoothstep(.082,.195 if work_boot else .14,vertex.y)
			var drape := 0.0
			if style in [0,4,9]:
				drape = smoothstep(.585,.675,vertex.y)*(1.0-smoothstep(.74,.87,vertex.y))
			vertex += normal*(coat*(.008+.003*float(profile.cut))+drape*.021+toe*(.022 if work_boot else .009))
		else:
			var face: int = profile.face
			var socket := Vector3(signf(vertex.x)*.112,1.448,.226)
			var corner := vertex-socket
			vertex.x = socket.x+corner.x*(.89+.065*float(face%4))
			vertex.y = socket.y+corner.y*(.85+.073*float(face%5))+.018*float(face/5)
			vertex.y += corner.x*signf(socket.x)*(-.16+.075*float(face%5))
			vertex.z += .004
		positions[i] = Vector3(vertex.x*stretch.x,vertex.y,vertex.z*stretch.y)
		normals[i] = (normal/Vector3(stretch.x,1.0,stretch.y)).normalized()
	if part==2:
		var eye_only := PackedInt32Array()
		var original: PackedVector3Array = source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for i in range(0,indices.size(),3):
			if minf(original[indices[i]].y,minf(original[indices[i+1]].y,original[indices[i+2]].y))>=1.396:
				eye_only.append_array(indices.slice(i,i+3))
		arrays[Mesh.ARRAY_INDEX] = eye_only
	if part==0:
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = depth
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	var material := source.surface_get_material(0)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,material)
	return mesh

static func proportions(profile: Dictionary, p: Vector3) -> Vector2:
	var face_options := [.91,.98,1.04,.94,1.03,1.03,.97,1.08,.96,1.01]
	var frame := float(profile.frame)-4.0
	var skull := smoothstep(1.15,1.36,p.y)
	var hips := (1.0-smoothstep(.69,.94,p.y))*smoothstep(.24,.50,p.y)
	var shoulders := smoothstep(.74,1.06,p.y)
	var cut := float(profile.cut)-1.5
	var build := 1.0+frame*.022+hips*cut*.035+shoulders*cut*.035
	var depth := 1.0+frame*.023+hips*cut*.025
	var face: int = profile.face
	return Vector2(lerpf(build,face_options[face],skull),lerpf(depth,1.0+float(face%3-1)*.040,skull))

static func make_clothing(profile: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = CLOTH
	material.set_shader_parameter("finish_detail",FABRIC)
	var tone: Color = profile.fabric
	var style: int = profile.wardrobe
	material.set_shader_parameter("jacket",tone)
	material.set_shader_parameter("trousers",tone.lerp(Color("#343a42"),.69 if style in [0,6,7,9] else .46))
	material.set_shader_parameter("trim",Color("#cfac61") if style==6 else tone.lightened(.31))
	material.set_shader_parameter("skin",Finish.PORCELAIN)
	material.set_shader_parameter("outfit",style)
	material.set_shader_parameter("cut",int(profile.cut))
	return material

static func make_hair(profile: Dictionary) -> ArrayMesh:
	var art := Part.new()
	var width := .525*proportions(profile,Vector3.UP*1.46).x
	style_hair(art,int(profile.hair),profile.hair_color,width)
	if int(profile.face) in [2,8]:
		var glasses := Color("#4b4c52").lerp(profile.fabric,.24)
		for side in [-1,1]:
			var center := Vector3(width*.231*side,1.453,-.0)+Vector3(0,-1.47,.238)
			art.add_shape(cube,center+Vector3(side*.008,.038,.015),Vector3(.153,.025,.040),glasses,side*.08)
			art.add_shape(cube,center+Vector3(side*.008,-.034,.015),Vector3(.135,.021,.036),glasses,side*.10)
			art.add_shape(cube,center+Vector3(side*.076,.003,-.001),Vector3(.022,.075,.045),glasses)
		art.add_shape(cube,Vector3(0,-.013,.253),Vector3(.096,.018,.028),glasses)
	return art.mesh() if not art.points.is_empty() else null

static func make_gear(profile: Dictionary) -> ArrayMesh:
	var art := Part.new()
	var tone: Color = profile.fabric
	var dark := tone.darkened(.37)
	var style: int = profile.wardrobe
	var key: int = profile.prop
	if style in [2,5]:
		art.add_shape(sphere,Vector3(0,-.022,-.186),Vector3(.378,.44,.28),dark)
		art.add_shape(sphere,Vector3(0,-.062,-.288),Vector3(.264,.21,.122),tone.darkened(.18))
		for side in [-1,1]:
			art.add_shape(sphere,Vector3(side*.143,.055,.091),Vector3(.061,.34,.109),dark,-side*.11)
	elif key in [0,1,7,8,10]:
		var side := -1.0 if key in [1,8] else 1.0
		art.add_shape(sphere,Vector3(side*.205,-.210,.105),Vector3(.234,.27,.15),dark,.13*side)
		art.add_shape(sphere,Vector3(side*.219,-.160,.166),Vector3(.204,.121,.068),tone)
		art.add_shape(sphere,Vector3(0,.029,.124),Vector3(.037,.421,.064),dark,.77*side)
	elif key in [2,3,4,5,6,9]:
		if key==4:
			art.add_shape(cylinder,Vector3(.184,-.196,.107),Vector3(.098,.175,.094),Color("#bec3bc"))
		elif key in [2,6]:
			art.add_shape(cube,Vector3(-.126,-.016,.138),Vector3(.055,.078,.016),Color("#dad7c4"),.11)
		else:
			art.add_shape(sphere,Vector3(.135,-.084,.111),Vector3(.118,.132,.075),dark)
	return art.mesh() if not art.points.is_empty() else null

static func style_hair(head: Part, key: int, tone: Color, width: float) -> void:
	if key==0:
		return
	if key in [10,11,12,13]:
		head.add_shape(sphere,Vector3(0,.155,-.008),Vector3(width*1.03,.236,.51),tone)
		match key:
			10: head.add_shape(sphere,Vector3(0,.126,.242),Vector3(width*.96,.058,.34),tone.darkened(.12))
			11: head.add_shape(cylinder,Vector3(0,.125,0),Vector3(.311,.064,.276),tone.darkened(.28))
			12: head.add_shape(sphere,Vector3(0,.231,0),Vector3(.144,.131,.147),tone.lightened(.22))
			13: head.add_shape(cylinder,Vector3(0,.104,0),Vector3(.342,.041,.32),tone.lightened(.26))
		return
	head.add_shape(sphere,Vector3(0,.133,-.025),Vector3(width*1.015,.264,.478),tone)
	match key:
		1,2: # asymmetrical fringe
			head.add_shape(sphere,Vector3(-.079,.122,.103),Vector3(.304,.133,.252),tone,.25 if key==1 else -.25)
		3,4: # layered bob or shoulder-length sides
			for side in [-1,1]:
				head.add_shape(sphere,Vector3(side*.201,-.047,-.053),Vector3(.186,.355+.178*float(key==4),.367),tone,side*.13)
		5,6: # high or low bun
			head.add_shape(sphere,Vector3(.058,.258 if key==5 else .035,-.146),Vector3(.192,.212,.211),tone.darkened(.13))
		7,8: # short coiled or loose curls
			for i in 6:
				var turn := TAU*i/6.0
				head.add_shape(sphere,Vector3(cos(turn)*.156,.175+(i%2)*.064,sin(turn)*.112),Vector3.ONE*(.188 if key==7 else .211),tone)
		9:
			head.add_shape(sphere,Vector3(-.168,-.142,-.134),Vector3(.147,.399,.197),tone,.29)

func pose(delta: float, pace: float, gesture: int, look: float, signed_side: float,
		reaction_age := 0.0, clip: StringName = &"", phase := -1.0) -> void:
	if not is_instance_valid(motion):
		return
	var moving := smoothstep(.05,.81,pace)
	motion.set("parameters/Gait/blend_amount",moving)
	motion.set("parameters/Stride/blend_amount",smoothstep(1.05,2.52,pace))
	var urgency := 1.09 if gesture==Gesture.RUN_HUNCHED else (.92 if gesture==Gesture.RUN_LOOK_BACK else 1.0)
	motion.set("parameters/Cadence/scale",clampf(.62+pace*.34,.68,1.32)*(.435/float(person.stride))*urgency)
	var authored := smoothstep(0.0,.13,phase)*(1.0-smoothstep(.70,1.0,phase))
	motion.set("parameters/Reaction/blend_amount",authored)
	if clip!=&"":
		action_track.animation = clip
		var player: AnimationPlayer = model.get_node("AnimationPlayer")
		motion.set("parameters/ReactionTime/seek_request",player.get_animation(clip).length*phase)
	motion.advance(delta)

	gait += delta*(2.5+pace*3.0)
	var blend := 1.0-exp(-8.0*delta)
	var arms := Vector2.ZERO
	# Pitch, roll and vertical compression, applied to the same continuous rig.
	var posture := Vector3.ZERO
	var glance := 0.0
	var side := -1.0 if int(person.id)%2 else 1.0
	var accent := sin(reaction_age*7.0)
	match gesture:
		Gesture.CHECK_TIME,Gesture.BAG,Gesture.PAUSE,Gesture.POINT: arms.x = .55
		Gesture.NOTE: arms.y = .73
		Gesture.STRETCH: arms = Vector2(.66,.62)
		Gesture.PROTEST: arms = Vector2(.53,1.24+sin(gait*1.55)*.17)
		Gesture.LISTEN: arms.y = .32
		Gesture.BACK_OFF: arms = Vector2(.53,.43)
		Gesture.FLINCH:
			arms = Vector2(1.14,1.10)*(1.0-.33*smoothstep(.2,.8,reaction_age))
			posture.x = -.20
		Gesture.DIVE:
			arms = Vector2(.76,.38)
			posture = Vector3(.38,side*.33,.11)
		Gesture.RUN: arms = Vector2(.14,.14)
		Gesture.GUARD: arms = Vector2(1.13,.99)
		Gesture.CALL: arms = Vector2(.23,1.21+sin(gait*1.6)*.18)
		Gesture.SHIELD:
			arms = Vector2(1.38,1.27)
			posture = Vector3(.24,side*.12,.07)
		Gesture.WARN: arms = Vector2(.65,1.07)
		Gesture.DOUBLE_TAKE:
			glance = side*.37*accent
			posture.y = side*.09
		Gesture.TURN_HEAD:
			glance = side*.13
			posture = Vector3(-.06,side*.08,0)
		Gesture.COVER_EARS:
			arms = Vector2(1.59,1.55)
			posture = Vector3(.20,side*.05,.10)
		Gesture.DUCK:
			arms = Vector2(.98,1.16)
			posture = Vector3(.48,side*.14,.16)
		Gesture.SIDE_STEP:
			arms = Vector2(.27,.58)
			posture = Vector3(.06,side*.24,.06)
		Gesture.BRACE:
			arms = Vector2(1.02,.52)
			posture = Vector3(-.18,side*.19,.07)
		Gesture.RUN_LOOK_BACK:
			arms = Vector2(.10,.19)
			glance = side*(.41+.24*sin(reaction_age*4.8))
			posture.y = side*.12
		Gesture.RUN_HUNCHED:
			posture = Vector3(.31,side*.06,.07)
		Gesture.PALMS_OUT:
			arms = Vector2(1.03,1.02)
			posture = Vector3(-.16,side*.06,.035)
		Gesture.SHARP_WAVE:
			arms = Vector2(.32,1.48+accent*.31)
			posture.y = side*.14
		Gesture.TIGHT_GUARD:
			arms = Vector2(1.38,.83)
			posture = Vector3(.19,side*.14,.055)
		Gesture.QUICK_DIVE:
			arms = Vector2(.30,1.01)
			posture = Vector3(.24,-side*.39,.07)
		Gesture.NOD:
			posture.x = .07*sin(reaction_age*8.0)
		Gesture.GREET:
			arms = Vector2(.12,1.18+accent*.16)
	var nod := .22*sin(reaction_age*8.0) if gesture==Gesture.NOD else 0.0
	gaze = gaze.lerp(Vector2(look+glance,signed_side),blend)
	gesture_weight = gesture_weight.lerp(arms,blend)
	bend = bend.lerp(posture,blend)*(1.0-authored*.85)
	tilt(0,Vector3(nod+(.10 if gesture in [Gesture.CHECK_TIME,Gesture.NOTE,Gesture.BAG] else -.015),-gaze.x*.76,0))
	tilt(1,Vector3(.055*gesture_weight.length()+bend.x,-gaze.y*.27,signed_side*.045+bend.y))
	var pelvis := skeleton.find_bone(&"Pelvis")
	skeleton.set_bone_pose_position(pelvis,skeleton.get_bone_pose_position(pelvis)-Vector3.UP*bend.z)
	var free_arms := 1.0-authored
	tilt(2,Vector3(-gesture_weight.x*.76,0,-gesture_weight.x*.15)*free_arms)
	tilt(3,Vector3(-gesture_weight.y*.76,0,gesture_weight.y*.15)*free_arms)
	tilt(4,Vector3(-gesture_weight.x*.77,0,0)*free_arms)
	tilt(5,Vector3(-gesture_weight.y*.77,0,0)*free_arms)
	follow(head_follow,0,Vector3(0,1.47,0))
	follow(chest_follow,1,Vector3(0,1.01,0))

func collapse(delta: float, backwards := false) -> void:
	fall_track.animation = &"fall_back" if backwards else &"fall_front"
	motion.set("parameters/Collapse/blend_amount",1.0)
	motion.advance(delta)
	follow(head_follow,0,Vector3(0,1.47,0))
	follow(chest_follow,1,Vector3(0,1.01,0))

func tilt(slot: int, angle: Vector3) -> void:
	var bone := joints[slot]
	var axis := axes[slot]
	var offset := Quaternion(axis.x,angle.x)*Quaternion(axis.y,angle.y)*Quaternion(axis.z,angle.z)
	skeleton.set_bone_pose_rotation(bone,skeleton.get_bone_pose_rotation(bone)*offset)

func follow(piece: MeshInstance3D, slot: int, origin: Vector3) -> void:
	if not piece.mesh:
		return
	var index := joints[slot]
	piece.transform = skeleton.get_bone_global_pose(index)*skeleton.get_bone_global_rest(index).affine_inverse()*Transform3D(Basis.IDENTITY,origin)

func shadows(enabled: bool) -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.cast_shadow = mode
	head_follow.cast_shadow = mode
	chest_follow.cast_shadow = mode
