extends Node3D
## Static scenery uses one MultiMesh per primitive and material.
## Collision is authored separately so decorative trim never catches tyres.

const IVORY := Color("#d9cdbf")
const ASPHALT := Color("#484951")
const WHITE := Color("#fff2d6")
const YELLOW := Color("#ffcf49")
const WOOD := Color("#9e5e37")
const METAL := Color("#394a58")
const GLASS := Color("#2177ac")
const ROCK := Color("#88868f")
const SCENERY_DETAIL := preload("res://assets/environment/detail/scenery.png")
const GROUND_DETAIL := preload("res://assets/environment/detail/terrain.png")
const STREET_CHAMFER := preload("res://scripts/graphics/chamfer_batch.gd")
const FINISH_LIBRARY := preload("res://assets/environment/detail/finish_library57.png")
const EXTERIOR_MATERIALS := preload("res://assets/environment/world_art/coat-stone.jpg")
const ExteriorKit := preload("res://scripts/graphics/exterior_kit.gd")
const FINISH_SHADER := preload("res://assets/scenery_finish.gdshader")

enum Finish { PAINT, MINERAL, TIMBER, LEAVES, METAL, GLAZING }

var detailed := true
var lean_rendering := false
var rng := RandomNumberGenerator.new()
var material_cache := {}
var batches := {}
var solid: StaticBody3D
var cube := BoxMesh.new()
var rock_mesh: ArrayMesh
var rounded: ArrayMesh
var cliff_mesh: ArrayMesh
var crowns: Array[ArrayMesh] = []
var distant_crown: ArrayMesh
var finishes := {}
var grass_mesh: ArrayMesh

func start_kit() -> void:
	rng.seed = 238415
	rounded = bevel_mesh()
	cliff_mesh = build_cliff_mesh()
	for i in 3:
		crowns.append(pine_crown(i,7 if lean_rendering else 9,3 if lean_rendering else 4))
	distant_crown = pine_crown(1,5,2)
	grass_mesh = build_grass()
	var source := SphereMesh.new()
	source.radial_segments = 8
	source.rings = 3
	var facets := SurfaceTool.new()
	facets.create_from(source,0)
	facets.deindex()
	facets.generate_normals()
	rock_mesh = facets.commit()
	solid = StaticBody3D.new()
	solid.name = "SceneryCollision"
	add_child(solid)

func bevel_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const CORE := .446
	const EDGE: Array[float] = [-.5,-CORE,CORE,.5]
	for outward in [Vector3.UP,Vector3.DOWN,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		var across: Vector3 = Vector3.RIGHT if absf(outward.y)>.5 else Vector3.UP
		var forward: Vector3 = across.cross(outward)
		for y in 3:
			for x in 3:
				for grid in [Vector2i(x,y),Vector2i(x+1,y),Vector2i(x,y+1),Vector2i(x,y+1),Vector2i(x+1,y),Vector2i(x+1,y+1)]:
					var v: Vector3 = outward*.5+across*EDGE[grid.x]+forward*EDGE[grid.y]
					var closest := v.clamp(Vector3.ONE*-CORE,Vector3.ONE*CORE)
					var normal := (v-closest).normalized()
					st.set_normal(normal)
					st.add_vertex(closest+normal*(.5-CORE))
	return st.commit()

func build_cliff_mesh() -> ArrayMesh:
	# Two bevel rings and a slightly sloping crown make the rock faceted at road scale.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 8
	const RADII: Array[float] = [.39,.53,.50,.40]
	const LEVELS: Array[float] = [-.52,-.30,.29,.47]
	var edges: Array[PackedVector3Array] = []
	for layer in LEVELS.size():
		var ring := PackedVector3Array()
		for i in SIDES:
			var angle := TAU*i/SIDES+sin(i*4.2)*.10
			var radius := RADII[layer]*(.94+cos(i*3.1)*.12)
			var height := LEVELS[layer]+sin(i*1.73+layer*.8)*.04
			ring.append(Vector3(cos(angle)*radius,height,sin(angle)*radius))
		edges.append(ring)
	for i in SIDES:
		var j := (i+1)%SIDES
		for row in range(1,edges.size()):
			var low := edges[row-1]
			var high := edges[row]
			st.set_smooth_group(-1)
			for vertex in [low[i],low[j],high[j],low[i],high[j],high[i]]:
				st.add_vertex(vertex)
		st.set_smooth_group(-1)
		for vertex in [edges[-1][i],edges[-1][j],Vector3(-.06,.49,.01)]:
			st.add_vertex(vertex)
	st.generate_normals()
	return st.commit()

func build_grass() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in (5 if lean_rendering else 7):
		var yaw := i*2.39
		var lean := Vector3(cos(yaw),0,sin(yaw))
		var spread := lean.cross(Vector3.UP)
		var height := .29+.24*(.5+.5*cos(i*4.2))
		var foot := lean*.155
		var bend := foot+Vector3.UP*height*.61+lean*.10
		var tip := foot+Vector3.UP*height+lean*.26
		var left := foot-spread*.051
		var right := foot+spread*.051
		var left_bend := bend-spread*.036
		var right_bend := bend+spread*.036
		st.set_smooth_group(-1)
		st.set_color(Color.WHITE.darkened(.21+float(i%3)*.07))
		for vertex in [left,right,right_bend,left,right_bend,left_bend,right_bend,right,left,left_bend,right_bend,left]:
			st.add_vertex(vertex)
		st.set_color(Color.WHITE.lightened(.10))
		for vertex in [left_bend,right_bend,tip,tip,right_bend,left_bend]:
			st.add_vertex(vertex)
	st.generate_normals()
	return st.commit()

func grass_patch(p: Vector3,size_value: float,yaw: float) -> void:
	var color := Color("#687b36").lerp(Color("#9fa64c"),.5+.5*sin(p.z*.623+p.x*.72))
	piece(grass_mesh,p,Vector3.ONE*size_value,color,Basis(Vector3.UP,yaw))

func mat(color: Color) -> StandardMaterial3D:
	if not material_cache.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = .86
		material_cache[color] = material
	return material_cache[color]

func material_finish(mesh: Mesh, color: Color) -> Finish:
	if color==GLASS or color==Color("#366985"):
		return Finish.GLAZING
	if color.g>color.r*.99 and color.g>color.b*1.24:
		return Finish.LEAVES
	if mesh==cliff_mesh or color==ROCK or color==IVORY or color==ASPHALT:
		return Finish.MINERAL
	if color==WOOD or color==Color("#705139") or color==Color("#855b3c"):
		return Finish.TIMBER
	if color==METAL or (color.r<.41 and color.b>color.r*1.18):
		return Finish.METAL
	return Finish.PAINT

func scenery_finish(finish: Finish, color: Color, instanced := false) -> ShaderMaterial:
	var key := [finish,color,instanced]
	if not finishes.has(key):
		var material := ShaderMaterial.new()
		material.shader = FINISH_SHADER
		material.set_shader_parameter("finish_detail",SCENERY_DETAIL)
		material.set_shader_parameter("exterior_materials",EXTERIOR_MATERIALS)
		material.set_shader_parameter("finish_library",FINISH_LIBRARY)
		material.set_shader_parameter("base_color",color)
		material.set_shader_parameter("finish",finish)
		material.set_shader_parameter("instanced_finish",instanced)
		material.set_shader_parameter("lamp_finish",color==Color("#ffebaf"))
		finishes[key] = material
	return finishes[key]

func piece(mesh: Mesh, point: Vector3, dimensions: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	var key := [mesh, color, casts_shadow(dimensions)]
	if not batches.has(key):
		batches[key] = []
	batches[key].append(Transform3D(basis.scaled_local(dimensions), point))

func flush() -> void:
	for key in batches:
		var transforms: Array = batches[key]
		var instance := MultiMeshInstance3D.new()
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = key[0]
		multi.instance_count = transforms.size()
		for index in transforms.size():
			multi.set_instance_transform(index, transforms[index])
		instance.multimesh = multi
		instance.material_override = scenery_finish(material_finish(key[0],key[1]),key[1])
		if not key[2]:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
	batches.clear()

func casts_shadow(dimensions: Vector3) -> bool:
	return not lean_rendering or dimensions[dimensions.min_axis_index()]>.095

func box(point: Vector3, dimensions: Vector3, color: Color, collision := false, yaw := 0.0) -> void:
	var frame := Basis(Vector3.UP, yaw)
	var bevel := detailed and not lean_rendering and dimensions[dimensions.min_axis_index()]>.12 and dimensions[dimensions.max_axis_index()]<dimensions[dimensions.min_axis_index()]*13.0
	var minimum:=dimensions[dimensions.min_axis_index()]
	var maximum:=dimensions[dimensions.max_axis_index()]
	var mobile_detail:=lean_rendering and detailed and not collision and minimum>=.105 and maximum<=2.5 and maximum/minimum<=22. and color in [METAL,WOOD,IVORY]
	piece(rounded if bevel else (STREET_CHAMFER.asset() if mobile_detail else cube),point,dimensions,color,frame)
	if collision:
		box_collision(point, dimensions, frame)

func box_collision(point: Vector3, dimensions: Vector3, frame := Basis.IDENTITY) -> void:
	var node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	node.shape = shape
	node.transform = Transform3D(frame, point)
	solid.add_child(node)

func surface(mesh: Mesh, material: Material, collision := false) -> MeshInstance3D:
	var display := MeshInstance3D.new()
	display.mesh = mesh
	display.material_override = material
	add_child(display)
	if collision:
		display.create_trimesh_collision()
	return display

func column(point: Vector3, bottom: float, top: float, height: float, color: Color, sides := 12, basis := Basis.IDENTITY) -> void:
	var radius := maxf(bottom,top)
	var profile := Vector3(snappedf(bottom/radius,.002),snappedf(top/radius,.002),sides)
	if not material_cache.has(profile):
		var mesh := CylinderMesh.new()
		mesh.bottom_radius = profile.x
		mesh.top_radius = profile.y
		mesh.height = 1.0
		mesh.radial_segments = sides
		mesh.rings = 0
		material_cache[profile] = mesh
	piece(material_cache[profile], point, Vector3(radius,height,radius), color, basis)

func beam(a: Vector3, b: Vector3, width: float, color: Color, depth := 0.0) -> void:
	var direction := (b-a).normalized()
	var cross_axis := Vector3.RIGHT if absf(direction.dot(Vector3.FORWARD))>.95 else Vector3.FORWARD
	var x := direction.cross(cross_axis).normalized()
	var frame := Basis(x,direction,x.cross(direction))
	piece(cube,(a+b)*.5,Vector3(width,a.distance_to(b),depth if depth>0.0 else width),color,frame)

func blob(point: Vector3, dimensions: Vector3, color: Color, yaw := 0.0) -> void:
	piece(rock_mesh,point,dimensions,color,Basis(Vector3.UP,yaw))

func lettering(copy: String, point: Vector3, height: float, color := WHITE, yaw := 0.0) -> void:
	var label := Label3D.new()
	label.text = copy
	label.font_size = 100
	label.pixel_size = height*.01
	label.modulate = color
	label.outline_size = 0
	label.position = point
	label.rotation.y = yaw
	label.double_sided = false
	add_child(label)

func pine(p: Vector3, scale_value: float, shade: float, blocks := false) -> void:
	var green := Color("#9db54d").lerp(Color("#3a734e"),shade)
	var form := posmod(floori(p.x*.81)+floori(p.z*1.81),crowns.size())
	var yaw := fposmod(p.x*.57+p.z*.41,TAU)
	# Grow the tapered core through the upper canopy, not just up to its skirt.
	# This also joins the open silhouette of the cheap two-tier LOD from below.
	column(p+Vector3.UP*scale_value*1.93,.285*scale_value,.045*scale_value,4.12*scale_value,Color("#73523a"),7)
	piece(crowns[form],p,Vector3.ONE*scale_value,green,Basis(Vector3.UP,yaw))
	if blocks:
		var collider := CollisionShape3D.new()
		var trunk := CylinderShape3D.new()
		trunk.radius = .29*scale_value
		trunk.height = 2.0*scale_value
		collider.shape = trunk
		collider.position = p+Vector3.UP*scale_value
		solid.add_child(collider)

func pine_crown(form: int, sides: int, tiers: int) -> ArrayMesh:
	var canopy := SurfaceTool.new()
	canopy.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tier in tiers:
		var height_in_crown := float(tier)/(tiers-1.0)
		var radius := lerpf(1.34,.57,height_in_crown)*(1.0+.06*sin(form*1.7+tier))
		var bottom := 1.4+height_in_crown*2.15
		var tip := Vector3(.10*sin(form+tier),bottom+1.53,.08*cos(form-tier*.82))
		var lower := PackedVector3Array()
		var shoulder := PackedVector3Array()
		for i in sides:
			var angle := TAU*i/sides + tier*.39 + sin(i*3.1+form)*.15
			var spread := radius*(1.0+sin(i*4.17+tier*2.0+form)*(.21 if tiers>2 else .11))
			var leaf := Vector2.from_angle(angle)*spread
			lower.append(Vector3(leaf.x,bottom+.19*sin(i*2.14+tier),leaf.y))
			shoulder.append(Vector3(leaf.x*.69,bottom+.52+.11*cos(i*2.38+form),leaf.y*.69))
		for i in sides:
			var next := (i+1)%sides
			canopy.set_smooth_group(-1)
			canopy.set_color(Color.WHITE.darkened(.31+float(i%3)*.035))
			if tiers>1:
				for vertex in [lower[i],Vector3(0,bottom+.20,0),lower[next]]:
					canopy.add_vertex(vertex)
			canopy.set_color(Color.WHITE.darkened(.095+float(i%3)*.040))
			var panels := [lower[i],lower[next],shoulder[next],lower[i],shoulder[next],shoulder[i]]
			if tiers==2:
				panels = [lower[i],lower[next],tip]
			for vertex in panels:
				canopy.add_vertex(vertex)
			if tiers>2:
				canopy.set_color(Color.WHITE.darkened(.025+float(i%3)*.036))
				for vertex in [shoulder[i],shoulder[next],tip]:
					canopy.add_vertex(vertex)
	canopy.generate_normals()
	return canopy.commit()

func broadleaf(p: Vector3, scale_value: float) -> void:
	column(p+Vector3.UP*1.71*scale_value,.23*scale_value,.10*scale_value,3.54*scale_value,WOOD,7)
	var heading := fposmod(p.x*.317+p.z*.579,TAU)
	var greens := Color("#6a943a").lerp(Color("#719c40"),.5+.5*sin(p.z*.125+p.x*.238))
	piece(ExteriorKit.mesh_for(&"street_crown"),p+Vector3.UP*2.83*scale_value,Vector3.ONE*scale_value,greens,Basis(Vector3.UP,heading))

var day_night_lamp_points := PackedVector3Array()

func lamp(p: Vector3, yaw := 0.0) -> void:
	var mount := Basis(Vector3.UP,yaw)
	var dome := p+mount*Vector3(1.13,3.98,0)
	day_night_lamp_points.append(dome-Vector3.UP*.17)
	column(p+Vector3.UP*.22,.25,.19,.44,Color("#28776c"),8)
	column(p+Vector3.UP*1.96,.073,.064,3.50,METAL,12)
	var last := p+Vector3.UP*3.68
	for step in range(1,9):
		var angle := PI*.5*step/8.0
		var point := p+mount*Vector3(1.05*(1.0-cos(angle)),3.68+.37*sin(angle),0)
		beam(last,point,.12,METAL)
		last = point
	column(dome,.295,.25,.135,METAL,16)
	column(dome-Vector3.UP*.076,.241,.242,.029,Color("#ffebaf"),16)

func bench(p: Vector3, yaw := 0.0) -> void:
	var frame := Transform3D(Basis(Vector3.UP,yaw),p)
	for side in [-.63,.63]:
		box(frame*Vector3(side,.035,0),Vector3(.17,.072,.63),METAL,false,yaw)
		beam(frame*Vector3(side,.04,.22),frame*Vector3(side,.48,.12),.071,METAL,.083)
		beam(frame*Vector3(side,.04,-.21),frame*Vector3(side,.82,-.26),.072,METAL,.083)
		beam(frame*Vector3(side,.67,-.23),frame*Vector3(side,.64,.18),.063,METAL,.065)
	for z in [-.18,0.0,.18]:
		box(frame*Vector3(0,.48,z),Vector3(1.65,.076,.157),WOOD,false,yaw)
	for y in [.67,.84]:
		box(frame*Vector3(0,y,-.264),Vector3(1.65,.133,.073),WOOD,false,yaw)

func signboard(p: Vector3, text: String, yaw := 0.0) -> void:
	var width := .46+text.length()*.19
	column(p+Vector3.UP, .07, .07, 2.0, METAL, 8)
	box(p+Vector3.UP*1.92,Vector3(width,.58,.12),Color("#183f44"),false,yaw)
	lettering(text,p+Vector3(0,1.92,.075).rotated(Vector3.UP,yaw),.31,WHITE,yaw)

