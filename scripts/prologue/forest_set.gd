extends Node3D
## Grounded forest dressing for the wake clearing. Effects are visual only:
## no collision or navigation changes, including in the low renderer profile.

const WAKE := Vector2(1002,-329)
const DUFF := preload("res://assets/prologue/forest_duff.png")
const BARK := preload("res://assets/prologue/forest_bark.png")
const SUNBEAM := preload("res://assets/prologue/forest_sunbeam.png")
const MILL := preload("res://assets/island_packs/nature/Fern_1.gltf")
const ROCK := preload("res://assets/island_packs/nature/Rock_Big_1.gltf")
const BLADES := [Color("#8b8b45"),Color("#746f3b"),Color("#677844"),Color("#a29655"),Color("#616c36")]
const LITTER := [Color("#a07742"),Color("#78613b"),Color("#b77539"),Color("#7f723a"),Color("#594739")]

var terrain: Node3D
var rng := RandomNumberGenerator.new()
var low: bool
var beams: Node3D
var haze_mat: StandardMaterial3D
var trunk_geometry := SurfaceTool.new()

func build(ground: Node3D, mobile: bool, cinematic: bool) -> void:
	name = "DawnForestSet"
	terrain = ground
	low = mobile
	rng.seed = 218955
	floor_patch()
	trunk_geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	tree_silhouette()
	trunk_geometry.generate_normals()
	var bark := StandardMaterial3D.new()
	bark.albedo_texture=BARK
	bark.vertex_color_use_as_albedo=true
	bark.vertex_color_is_srgb=true
	bark.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	bark.cull_mode=BaseMaterial3D.CULL_DISABLED
	bark.roughness=1.
	visual(trunk_geometry.commit(),bark,"TexturedJoinedTrunks",true)
	understory()
	# The metro kit batches post-assembly props separately; submit the added
	# roots, logs, branch forks and their crowns here on their first frame.
	terrain.flush_metro_sectors()
	if cinematic:
		sun_shafts()

func visual(mesh: Mesh, finish: Material, label: String, shadows := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = finish
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func floor_patch() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var origin := WAKE+Vector2(-19,-24)
	for z in 38:
		for x in 38:
			var p := origin+Vector2(x,z)
			for offset in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var q: Vector2 = p+offset
				var distance: Vector2 = q-WAKE-Vector2(0,-5)
				var edge := maxf(absf(distance.x),absf(distance.y))
				var walk := 1.0-smoothstep(.55,3.8,absf(distance.x-sin(distance.y*.31)*.92))
				var mottled := sin(q.x*.53+q.y*.63)*.08+sin(q.y*1.1-q.x*.28)*.046
				var pigment := Color(.82+mottled,.94+mottled,.79+mottled).lerp(Color(1.09,.92,.79),walk*.63)
				pigment.a=1.0-smoothstep(14.5,19.05,edge)
				st.set_color(pigment)
				st.set_uv((q-WAKE)/5.5)
				st.add_vertex(terrain.at(q)+Vector3.UP*.021)
	st.generate_normals()
	var finish := StandardMaterial3D.new()
	finish.albedo_texture=DUFF
	finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	finish.vertex_color_use_as_albedo=true
	finish.vertex_color_is_srgb=true
	finish.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	finish.alpha_scissor_threshold=.43
	finish.alpha_antialiasing_mode=BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	finish.roughness=1.
	visual(st.commit(),finish,"ForestDuffWithPineNeedles")

func tree_silhouette() -> void:
	# Two staggered layers, with an opening towards the photo and no tree in the tutorial lane.
	for data in [
		Vector3(-11,-17,2.13),Vector3(13,4,1.93),
		Vector3(-8,-16,1.88),Vector3(12,-7,2.51),Vector3(13,-18,1.91),
		Vector3(-14,-10,2.26),Vector3(-13,6,2.10),Vector3(-17,-18,2.49),Vector3(14,8,2.3),
		Vector3(-11,-22,2.38),Vector3(10,-22,1.78),Vector3(17,-13,2.59),Vector3(19,-22,2.14),
	]:
		var root: Vector3=terrain.at(WAKE+Vector2(data.x,data.y))
		terrain.pine(root,data.z,rng.randf_range(.27,.96),false)
		# A fan of small tapered surface roots connects the trunk to the dirt.
		for i in 3:
			var d: Vector2 = Vector2.from_angle(i*TAU/3.0+rng.randf()*.46)*data.z*rng.randf_range(.35,.52)
			var tip: Vector3 = terrain.at(WAKE+Vector2(data.x,data.y)+d)
			terrain.beam(root+Vector3.UP*data.z*.17,tip+Vector3.UP*.018,.085*data.z,Color("#624732"),.094*data.z)
	# Taller mixed silhouettes frame the lens; these leave open air under the
	# crown, with the branch joints visible instead of a bowl of foliage.
	for spec in [
		Vector3(-4.45,1.10,7.8),Vector3(3.90,-1.7,8.0),Vector3(-5.65,-4.5,8.7),
		Vector3(6.7,-9.6,9.2),Vector3(-6.3,-10.0,9.35),Vector3(-3.9,-16.2,9.8),
		Vector3(5.1,-13.7,8.6),Vector3(3.9,-19.2,7.4),Vector3(-4.5,-21.5,10.3),
		Vector3(2.6,-26.6,11.1),Vector3(-5.65,-27.9,10.8),Vector3(8.7,-23.9,8.7),
		Vector3(-9.7,-24.4,9.3),Vector3(4.5,-33.5,11.0),Vector3(-2.2,-35.4,9.1),
	]:
		canopy_tree(WAKE+Vector2(spec.x,spec.y),float(spec.z))
	terrain.flush()

func canopy_tree(q: Vector2, height: float) -> void:
	var p: Vector3 = terrain.at(q)
	var angle := rng.randf_range(0,TAU)
	var lean := Vector3(cos(angle),0,sin(angle))
	var thick := height*.036
	var mid := p+lean*.20+Vector3.UP*(height*.57)
	var tip := p+lean*.55+Vector3.UP*height
	var root := p-Vector3.UP*.13
	trunk_segment(root,mid,thick,thick*.58,0.,.59,angle)
	trunk_segment(mid,tip,thick*.58,.034,.59,1.,angle)
	for i in 5:
		var az := angle+float(i)*2.399
		var vec := Vector3(cos(az),0,sin(az))
		var support := mid.lerp(tip,.13+i*.151)
		var leaf_tip := support+vec*(height*(.18+(.04 if i%2==0 else .0)))+Vector3.UP*.95
		terrain.beam(support,leaf_tip,.11,Color("#665142"))
		terrain.blob(leaf_tip+Vector3.UP*.28,Vector3(height*.48,height*.22,height*.35),Color("#526033").lerp(Color("#827743"),rng.randf()),az)
		if i<4:
			terrain.beam(root+Vector3.UP*.38,root+vec*thick*2.15+Vector3.UP*.16,.10,Color("#5b4834"))

func trunk_segment(a: Vector3,b: Vector3,lo: float,hi: float,uv_a: float,uv_b: float,yaw: float) -> void:
	var rings := [a,b]
	for j in 9:
		var tint := Color.WHITE.lerp(Color("#b4b1a3"),.42+.35*sin(j*2.39+yaw))
		for pair in [Vector2i(j,0),Vector2i(j+1,0),Vector2i(j+1,1),Vector2i(j,0),Vector2i(j+1,1),Vector2i(j,1)]:
			var u := float(pair.x)/9.
			var az := u*TAU+yaw
			var radius := (lo if pair.y==0 else hi)*(1.0+.11*sin(az*3.+yaw)+.07*cos(az*5.))
			var center: Vector3=rings[pair.y]
			trunk_geometry.set_uv(Vector2(u+yaw*.22,uv_a if pair.y==0 else uv_b))
			trunk_geometry.set_color(tint)
			trunk_geometry.add_vertex(center+Vector3(cos(az)*radius,0,sin(az)*radius))

func understory() -> void:
	var fl := SurfaceTool.new()
	fl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blades := 1050 if low else 1690
	for i in blades:
		var q: Vector2
		if i<blades*.68:
			var spots := [Vector2(-2.2,-2.5),Vector2(3.1,-3.2),Vector2(-4.4,-5.7),Vector2(5,-8.5),Vector2(-5.3,-12),Vector2(4.6,-14),Vector2(-8,-3),Vector2(9,-1),Vector2(3.0,1.6)]
			q=WAKE+spots[i%spots.size()]+Vector2(rng.randfn(0,.94),rng.randfn(0,1.46))
		else:
			q=WAKE+Vector2(rng.randf_range(-18,18),rng.randf_range(-21,9))
		if absf(q.x-WAKE.x)<1.02 and q.y>WAKE.y-8:
			continue
		var point: Vector3 = terrain.at(q)
		var height := rng.randf_range(.105,.43)
		for j in 3:
			var yaw := rng.randf_range(0,TAU)
			var face := Vector3(cos(yaw),0,sin(yaw))
			var tip := point+Vector3.UP*height+face*height*.43
			var narrow := Vector3(-face.z,0,face.x)*height*.145
			var tone: Color = BLADES[rng.randi_range(0,BLADES.size()-1)]
			tri(fl,[point+narrow,point-narrow,tip],[tone.darkened(.29),tone.darkened(.38),tone.lightened(.18)])
	var leaves := 390 if low else 670
	for i in leaves:
		var q := WAKE+Vector2(rng.randf_range(-12,12),rng.randf_range(-18,8))
		var p: Vector3 = terrain.at(q)+Vector3.UP*.043
		var a := rng.randf_range(0,TAU)
		var size_value := rng.randf_range(.022,.086)
		var direction := Vector3(cos(a),0,sin(a))*size_value
		var width := Vector3(-direction.z,0,direction.x)*.50
		var tint: Color=LITTER[rng.randi_range(0,LITTER.size()-1)]
		var ridge := p+Vector3.UP*.012
		tri(fl,[p-direction,p-width,ridge],[tint.darkened(.16),tint,tint.lightened(.20)])
		tri(fl,[p-width,p+direction,ridge],[tint,tint.darkened(.13),tint.lightened(.20)])
		tri(fl,[p+direction,p+width,ridge],[tint.darkened(.13),tint.darkened(.16),tint])
		tri(fl,[p+width,p-direction,ridge],[tint.darkened(.16),tint.darkened(.16),tint])
	fl.generate_normals()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo=true
	finish.vertex_color_is_srgb=true
	finish.roughness=.92
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	finish.diffuse_mode=BaseMaterial3D.DIFFUSE_BURLEY
	visual(fl.commit(),finish,"BatchGrassAndLooseLitter")
	for i in (38 if low else 58):
		var q := WAKE+Vector2(rng.randf_range(-13,14),rng.randf_range(-19,6))
		if absf(q.x-WAKE.x)<1.28:
			continue
		var node: Node3D = (MILL if i%4!=0 else ROCK).instantiate()
		node.name = "Fern" if i%4!=0 else "ForestPebble"
		node.position=terrain.at(q)-Vector3.UP*.026
		node.rotation.y=rng.randf_range(0,TAU)
		node.scale=Vector3.ONE*rng.randf_range(.38,.93)*(1. if i%4!=0 else .19)
		add_child(node,true)
	for data in [Vector3(-4.2,-2.5,2.65),Vector3(3.3,-8.2,2.65),Vector3(-6,-12.1,3.6),Vector3(6,-14,2.9),Vector3(-8,2.2,2.4)]:
		var start := WAKE+Vector2(data.x,data.y)
		var end: Vector2 = start+Vector2.from_angle(rng.randf_range(.4,2.45))*data.z
		var a: Vector3=terrain.at(start)+Vector3.UP*.18
		var b: Vector3=terrain.at(end)+Vector3.UP*.20
		var frame := Basis.looking_at(b-a)*Basis(Vector3.RIGHT,PI*.5)
		terrain.column((a+b)*.5,.20,.14,a.distance_to(b),Color("#664731"),9,frame)
		terrain.column(a.lerp(b,.992),.127,.116,.029,Color("#ad8050"),9,frame)
		terrain.beam(a.lerp(b,.47),a.lerp(b,.52)+Vector3(.34,.27,-.23),.11,Color("#704e33"))
		terrain.beam(a.lerp(b,.36)+Vector3.UP*.16,a.lerp(b,.65)+Vector3.UP*.16,.18,Color("#6e7c3d"),.035)
	terrain.flush()

func tri(st: SurfaceTool, points: Array, tints: Array) -> void:
	for i in 3:
		st.set_color(tints[i])
		st.add_vertex(points[i])

func sun_shafts() -> void:
	beams = Node3D.new()
	beams.name="SunlightBetweenPines"
	add_child(beams)
	haze_mat = StandardMaterial3D.new()
	haze_mat.albedo_texture=SUNBEAM
	haze_mat.albedo_color=Color(1.,.98,.89,.23)
	haze_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	haze_mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	haze_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	haze_mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	haze_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	haze_mat.disable_fog=true
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var incoming := Vector3(.73,.40,.55).normalized()
	var cross_axis := Vector3(-incoming.z,0,incoming.x).normalized()
	for data in [Vector3(-2,-7,.89),Vector3(3.5,-11,1.67),Vector3(4.5,-5,.93),Vector3(-5,-14,1.27),Vector3(7,-18,2.28),Vector3(-8,-1.8,.80)]:
		var foot: Vector3=terrain.at(WAKE+Vector2(data.x,data.y))+Vector3.UP*.09
		var head: Vector3 = foot+incoming*data.z*11.4
		for i in (1 if low else 2):
			var side: Vector3 = cross_axis.rotated(incoming,float(i)*.83)*data.z*.85
			var corners := [head-side*.44,head+side*.44,foot+side,foot-side]
			var uv := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
			for idx in [0,1,2,0,2,3]:
				st.set_uv(uv[idx])
				st.add_vertex(corners[idx])
	visual(st.commit(),haze_mat,"DawnLightCards").reparent(beams,false)

func set_light_strength(intensity: float) -> void:
	var color := haze_mat.albedo_color
	color.a=(.18 if low else .14)*intensity
	haze_mat.albedo_color=color
	beams.visible=intensity>.025
