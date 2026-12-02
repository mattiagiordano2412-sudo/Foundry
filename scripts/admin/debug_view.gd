class_name SandboxDebug
extends MeshInstance3D

var hero: SandboxHero
var spawner: DummySpawner
var draw_paths := false
var draw_hurt := false
var draw_colliders := false
var draw_ai := false
var draw_nav := false
var draw_protect := false
var draw_skeleton := false
var history: Array[Vector4] = []
var points := PackedVector3Array()
var contact_shapes: Array[Vector4] = []
var last_contact_tick := 0
var ink := ImmediateMesh.new()
var material := StandardMaterial3D.new()

func setup(player: SandboxHero, spawn: DummySpawner) -> void:
	hero = player
	spawner = spawn
	mesh = ink
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true

func trace(from: Vector3, to: Vector3, radius: float) -> void:
	if draw_paths:
		history.append(Vector4(from.x,from.y,from.z,Time.get_ticks_msec()+610))
		points.append(to)
		if history.size() > 230:
			history.pop_front()
			points.remove_at(0)
	if draw_hurt:
		var tick := Engine.get_physics_frames()
		if tick != last_contact_tick:
			contact_shapes.clear()
			last_contact_tick = tick
		contact_shapes.append(Vector4(to.x,to.y,to.z,radius))

func _process(_delta: float) -> void:
	ink.clear_surfaces()
	if not (draw_paths or draw_hurt or draw_colliders or draw_ai or draw_nav or draw_protect or draw_skeleton):
		return
	var axes := draw_paths and hero.claws.fraction>.006
	if history.is_empty() and not (axes or draw_colliders or draw_ai or draw_nav or draw_protect or draw_skeleton) and (not draw_hurt or (spawner.enemies.is_empty() and contact_shapes.is_empty())):
		return
	ink.surface_begin(Mesh.PRIMITIVE_LINES,material)
	line(Vector3(0,-10,0),Vector3(0,-9,0),Color.BLACK)
	if draw_skeleton:
		var rig := hero.graph.skeleton
		for i in rig.get_bone_count():
			var parent := rig.get_bone_parent(i)
			if parent>=0:
				line(rig.to_global(rig.get_bone_global_pose(parent).origin),rig.to_global(rig.get_bone_global_pose(i).origin),Color("#74d5ff"))
		for i in 2:
			if hero.planted[i]:
				line(hero.foot_anchors[i],hero.foot_anchors[i]+Vector3.UP*.13,Color("#86ffd1"))
			if hero.hand_planted[i]:
				line(hero.hand_anchor[i],hero.hand_anchor[i]+Vector3.UP*.13,Color("#86ffd1"))
	for i in range(history.size()-1,-1,-1):
		var origin := history[i]
		if origin.w < Time.get_ticks_msec():
			history.remove_at(i)
			points.remove_at(i)
			continue
		if draw_paths:
			line(Vector3(origin.x,origin.y,origin.z),points[i],Color("#ffd491"))
	if axes:
		for i in hero.claws.blades.size():
			var blade := hero.claws.blades[i]
			var base := hero.claws.strike_point(i,0.0)
			var tip := hero.claws.strike_point(i,1.0)
			var color := Color("#76e2ff") if i<2 else Color("#d9b4ff")
			line(base,tip,color)
			line(tip-blade.global_basis.x*.013,tip+blade.global_basis.x*.013,color)
	if draw_colliders:
		for node in get_parent().find_children("*","CollisionShape3D",true,false):
			var collision := node as CollisionShape3D
			if not collision.disabled and collision.get_parent() is not Area3D:
				wire(collision,Color("#74d5ff"))
	if draw_hurt:
		if Engine.get_physics_frames()-last_contact_tick > 5:
			contact_shapes.clear()
		for sample in contact_shapes:
			var center := Vector3(sample.x,sample.y,sample.z)
			for i in 12:
				var a := i*TAU/12.0
				var b := (i+1)*TAU/12.0
				for axis in [Vector3.RIGHT,Vector3.BACK]:
					line(center+(axis*cos(a)+Vector3.UP*sin(a))*sample.w,
						center+(axis*cos(b)+Vector3.UP*sin(b))*sample.w,Color("#fff6a4"))
		for enemy in spawner.enemies:
			for hurt in enemy.hurtboxes:
				if hurt.collision_layer:
					wire(hurt.get_child(0),Color("#ffaf89"))
	if draw_ai or draw_nav or draw_protect:
		ai_overlay()
	ink.surface_end()

func ai_overlay() -> void:
	var world := spawner.intelligence
	if draw_nav and world.navigation_ready:
		var nav := world.region.navigation_mesh
		var vertices := nav.get_vertices()
		for i in nav.get_polygon_count():
			var polygon := nav.get_polygon(i)
			for j in polygon.size():
				line(vertices[polygon[j]]+Vector3.UP*.021,vertices[polygon[(j+1)%polygon.size()]]+Vector3.UP*.021,
					Color("#5c93a9"))
	for enemy in spawner.enemies:
		if draw_protect and enemy.protector.amount>.025:
			var target: Vector3 = enemy.protector.target_global
			for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
				line(target-axis*.08,target+axis*.08,Color("#86ffd1"))
		if not draw_ai or enemy.brain==null:
			continue
		if is_instance_valid(world.inspected) and world.inspected!=enemy:
			continue
		var brain: EnemyBrain = enemy.brain
		var tip := enemy.global_position+Vector3.UP*1.35
		var tone := Color("#a5efd6") if brain.memory.visible else Color("#ffce93")
		for orientation in [-1,1]:
			var edge := enemy.global_basis.z.rotated(Vector3.UP,orientation*acos(EnemyPerception.CONE_DOT))
			line(tip,tip+edge*minf(4.0,enemy.profile.sight),tone)
		if is_instance_valid(brain.memory.target):
			line(tip,brain.memory.last_position+Vector3.UP*.09,tone)
		var route := brain.navigation.waypoints
		for i in range(1,route.size()):
			line(route[i-1]+Vector3.UP*.064,route[i]+Vector3.UP*.064,Color("#77cde2"))
		line(brain.destination,brain.destination+Vector3.UP*.32,Color("#ffce93"))

func line(from: Vector3, to: Vector3, color: Color) -> void:
	ink.surface_set_color(color)
	ink.surface_add_vertex(from)
	ink.surface_add_vertex(to)

func wire(collision: CollisionShape3D, color: Color) -> void:
	var shape := collision.shape
	if shape is BoxShape3D:
		var half_size: Vector3 = shape.size*.5
		for i in 8:
			for j in [1,2,4]:
				if i & j:
					continue
				var a := corner(i)*half_size
				var b := corner(i|j)*half_size
				line(collision.to_global(a),collision.to_global(b),color)
	elif shape is CapsuleShape3D:
		var radius: float = shape.radius
		var height: float = shape.height/2.0-radius
		for i in 16:
			var a := i*TAU/16.0
			var b := (i+1)*TAU/16.0
			for side in [-1,1]:
				var c := Vector3(cos(a)*radius,height*side,sin(a)*radius)
				var d := Vector3(cos(b)*radius,height*side,sin(b)*radius)
				line(collision.to_global(c),collision.to_global(d),color)
			for axis in [Vector3.RIGHT,Vector3.BACK]:
				var c: Vector3 = Vector3.UP*(cos(a)*radius+signf(cos(a))*height)+axis*sin(a)*radius
				var d: Vector3 = Vector3.UP*(cos(b)*radius+signf(cos(b))*height)+axis*sin(b)*radius
				line(collision.to_global(c),collision.to_global(d),color)

func corner(i: int) -> Vector3:
	return Vector3(1 if i&1 else -1,1 if i&2 else -1,1 if i&4 else -1)
