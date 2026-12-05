extends SceneTree

const MODELS := {
	"hero": preload("res://assets/characters/player.glb"),
	"enemy": preload("res://assets/characters/enemy.glb"),
}
const PHASES := [.03,.28,.53,.80]
var stage: Node3D
var output := ""
var players: Array[AnimationPlayer] = []
var rigs: Array[Skeleton3D] = []
var models: Array[Node3D] = []
var rows := PackedStringArray(["model,clip,seconds,track_count,missing_track_nodes,invalid_pose,seam_translation_m,seam_angle_deg"])
var offenders := 0

func _initialize() -> void:
	call_deferred(&"run")

func make_view() -> void:
	root.size = Vector2i(1280,420)
	root.content_scale_size = Vector2i(1280,420)
	stage = Node3D.new()
	root.add_child(stage)
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#192734")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#eaf3ff")
	environment.ambient_light_energy = .83
	world.environment = environment
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38,-26,0)
	sun.light_energy = .85
	stage.add_child(sun)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(30,8)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#526677")
	floor_mesh.material = floor_mat
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	stage.add_child(floor_node)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.75
	stage.add_child(camera)
	camera.position = Vector3(0,2.1,11)
	camera.look_at(Vector3(0,1.05,0))
	camera.make_current()

func add_models(scene: PackedScene) -> void:
	for i in 8:
		var model: Node3D = scene.instantiate()
		stage.add_child(model)
		model.position = Vector3((float(i)-3.5)*1.48,0,0)
		model.rotation.y = .26 if i<4 else PI*.5
		var anim := model.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
		anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		players.append(anim)
		rigs.append(model.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D)
		models.append(model)

func sample(player: AnimationPlayer, rig: Skeleton3D, clip: StringName, seconds: float) -> void:
	player.play(clip,0.0,1.0)
	player.seek(seconds,true,true)
	rig.force_update_all_bone_transforms()

func faults(rig: Skeleton3D) -> int:
	var bad := 0
	for b in rig.get_bone_count():
		var pose := rig.get_bone_global_pose(b)
		if not pose.origin.is_finite() or not pose.basis.is_finite() or absf(pose.basis.determinant())<.00001:
			bad += 1
	return bad

func register(model: String, clip: StringName, folder: String) -> void:
	var anim := players[0].get_animation(clip)
	if anim==null or anim.length<=0.0:
		offenders += 1
		return
	var root_node := players[0].get_node(players[0].root_node)
	var missing := 0
	for track in anim.get_track_count():
		var path := anim.track_get_path(track)
		var parent_path := path.get_concatenated_names()
		if not String(parent_path).is_empty() and not root_node.has_node(NodePath(parent_path)):
			missing += 1
	var unsound := 0
	var positions: Array[Vector3] = []
	var angles: Array[Quaternion] = []
	sample(players[0],rigs[0],clip,0.0)
	for b in rigs[0].get_bone_count():
		var initial := rigs[0].get_bone_pose(b)
		positions.append(initial.origin)
		angles.append(initial.basis.get_rotation_quaternion())
	for i in 17:
		sample(players[0],rigs[0],clip,anim.length*minf(float(i)/16.0,.9999))
		unsound += faults(rigs[0])
	var shift := 0.0
	var rotation := 0.0
	for b in rigs[0].get_bone_count():
		var final_pose := rigs[0].get_bone_pose(b)
		shift = maxf(shift,positions[b].distance_to(final_pose.origin))
		rotation = maxf(rotation,rad_to_deg(angles[b].angle_to(final_pose.basis.get_rotation_quaternion())))
	for i in players.size():
		sample(players[i],rigs[i],clip,anim.length*float(PHASES[i%4]))
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	var still := root.get_texture().get_image()
	if still.save_jpg(folder.path_join(String(clip).replace("/","__")+".jpg"),.90)!=OK:
		offenders += 1
	rows.append("%s,%s,%.4f,%d,%d,%d,%.5f,%.2f" % [model,clip,anim.length,anim.get_track_count(),missing,unsound,shift,rotation])
	offenders += int(missing>0 or unsound>0)

func run() -> void:
	var argv := OS.get_cmdline_user_args()
	if argv.size()!=1:
		quit(2)
		return
	output = argv[0]
	DirAccess.make_dir_recursive_absolute(output)
	RenderingServer.render_loop_enabled = false
	make_view()
	for key in MODELS:
		var folder := output.path_join(String(key))
		DirAccess.make_dir_recursive_absolute(folder)
		add_models(MODELS[key])
		var names := players[0].get_animation_list()
		for clip in names:
			if clip!="RESET":
				await register(key,clip,folder)
		for model in models:
			model.free()
		models.clear()
		players.clear()
		rigs.clear()
	var file := FileAccess.open(output.path_join("clips.csv"),FileAccess.WRITE)
	if file==null:
		quit(2)
		return
	file.store_string("\n".join(rows)+"\n")
	file.close()
	print("INVENTORY: %d authored clips; %d integrity/capture flags" % [rows.size()-1,offenders])
	quit(0 if offenders==0 else 1)
