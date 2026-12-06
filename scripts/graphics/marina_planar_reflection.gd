extends Node
## A small, real reflected-camera render of the existing Marina.
## No second physics scene, cloned content, reflected terrain, or water feedback.
const LAYER := 1 << 18
const DISTRICT := Rect2(916.,724.,825.,615.)
const BAY_AREA := Rect2(1110.,1046.,748.,513.)
const WATER_VIEW := [Vector2(.20,.72),Vector2(.51,.58),Vector2(.80,.72),
	Vector2(.50,.89),Vector2(.25,.91),Vector2(.75,.91)]
const BAY_CHECKS := [Vector2(1404,1171),Vector2(1464,1240),Vector2(1584,1202),
	Vector2(1701,1175),Vector2(1510,1350),Vector2(1310,1280),Vector2(1210,1255)]
var target:SubViewport
var mirror:Camera3D
var root_view:Viewport
var surface:MeshInstance3D
var landscape:Node3D
var material:ShaderMaterial
var mobility:=false
var next_frame:=0.
var wanted:=false
var reflectors:=0
var mirrored_plane:=0.
var seen_camera:Camera3D
var nearby:=0.
var initial_setup:=false

static func install_on(stage:Node3D,land:Node3D,mobile:bool)->void:
	if DisplayServer.get_name()=="headless" or "--no-coast-reflections" in OS.get_cmdline_user_args():return
	var ocean:=land.get_node_or_null("RegionalOceanSurface") as MeshInstance3D
	if not ocean or not ocean.material_override is ShaderMaterial:return
	var effect:=new()
	effect.name="MarinaPlanarReflection"
	stage.add_child(effect)
	effect.setup(stage,land,ocean,mobile)

func setup(stage:Node3D,land:Node3D,ocean:MeshInstance3D,mobile:bool)->void:
	surface=ocean
	landscape=land
	mobility=mobile
	root_view=stage.get_viewport()
	mirrored_plane=ocean.global_position.y+.035
	material=ocean.material_override as ShaderMaterial
	target=SubViewport.new()
	target.name="RealMirroredMarina"
	target.size=Vector2i(320,180) if mobile else Vector2i(520,292)
	target.world_3d=stage.get_world_3d()
	target.render_target_update_mode=SubViewport.UPDATE_DISABLED
	target.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
	target.positional_shadow_atlas_size=0
	target.msaa_3d=Viewport.MSAA_DISABLED
	target.mesh_lod_threshold=3.0
	target.gui_disable_input=true
	add_child(target)
	mirror=Camera3D.new()
	mirror.name="SeaPlaneCamera"
	mirror.cull_mask=LAYER
	target.add_child(mirror)
	mirror.make_current()
	material.set_shader_parameter("marina_live_color",target.get_texture())
	allow_scene(land)
	initial_setup=true
	print("MARINA_PLANAR actual visual instances inside coastal reflection band=",reflectors," mobile=",mobility)

func mark_one(n:Node)->void:
	if not (n is MeshInstance3D or n is MultiMeshInstance3D):return
	var obj:=n as GeometryInstance3D
	if not obj.visible or obj==surface or obj.layers & LAYER:return
	var src:=obj.get_aabb()
	var aabb:AABB=obj.global_transform*src
	# Reject regional terrain and any submerged surface. The actual quay,
	# storefronts, street furniture, cranes and tower meshes stay in scene.
	if aabb.size.y<.025 or aabb.position.y<mirrored_plane-.15 or aabb.size.x>310. or aabb.size.z>310.:return
	if not DISTRICT.intersects(Rect2(Vector2(aabb.position.x,aabb.position.z),Vector2(aabb.size.x,aabb.size.z))):return
	obj.layers|=LAYER
	reflectors+=1

func allow_scene(n:Node)->void:
	mark_one(n)
	for child in n.get_children():
		allow_scene(child)

func focus_sea(source:Camera3D)->bool:
	var p:=source.global_position
	if p.y<mirrored_plane+.12 or p.y>490.:return false
	if not DISTRICT.grow(465.).has_point(Vector2(p.x,p.z)):return false
	# A player can stand close to a rail and look down into a small part
	# of the water between the fixed wide-view points. Use camera rays
	# against the plane and check actual terrain below them.
	var rect:=root_view.get_visible_rect()
	for sample:Vector2 in WATER_VIEW:
		var ray:=source.project_ray_normal(rect.position+rect.size*sample)
		if ray.y>=-.008:continue
		var distance:float=(mirrored_plane-p.y)/ray.y
		if distance<.05 or distance>850.:continue
		var projected:=p+ray*distance
		var xy:=Vector2(projected.x,projected.z)
		if BAY_AREA.has_point(xy) and float(landscape.ground(xy))<mirrored_plane-.045:return true
	for q:Vector2 in BAY_CHECKS:
		var sample:=Vector3(q.x,mirrored_plane,q.y)
		if p.distance_squared_to(sample)<1060.*1060. and source.is_position_in_frustum(sample):return true
	return false

func _process(delta:float)->void:
	if not initial_setup or not is_instance_valid(root_view):return
	var current:=root_view.get_camera_3d()
	var active:=current!=null and focus_sea(current)
	if not active:
		if wanted:
			wanted=false
			material.set_shader_parameter("marina_live_valid",false)
		return
	next_frame-=delta
	nearby-=delta
	if nearby<=0.:
		nearby=.68
		var stage:=get_parent()
		for group in ["Fleet","CivilianPopulation"]:
			var n:=stage.get_node_or_null(group)
			if n:allow_scene(n)
	if wanted and current==seen_camera and next_frame>0.:return
	seen_camera=current
	next_frame=.125 if mobility else .067
	wanted=true
	render_from(current)

func render_from(source:Camera3D)->void:
	var real:=source.get_camera_transform()
	var eye:=real.origin
	eye.y=2.*mirrored_plane-eye.y
	var f:=-real.basis.z
	f.y=-f.y
	var u:=real.basis.y
	u.y=-u.y
	mirror.global_position=eye
	mirror.look_at(eye+f,u)
	mirror.keep_aspect=source.keep_aspect
	mirror.fov=source.fov
	mirror.near=maxf(.13,source.near)
	mirror.far=minf(1225.,source.far)
	var size:=root_view.get_visible_rect().size
	var wide:=320 if mobility else 520
	target.size=Vector2i(wide,maxi(92,roundi(wide*size.y/maxf(1.,size.x))))
	var v:=Projection(mirror.get_camera_transform().affine_inverse())
	var vp:=mirror.get_camera_projection()*v
	material.set_shader_parameter("marina_view_projection",vp)
	material.set_shader_parameter("marina_live_valid",true)
	target.render_target_update_mode=SubViewport.UPDATE_ONCE
