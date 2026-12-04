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

func start_kit() -> void:
	rng.seed = 238415
	rounded = bevel_mesh()
	cliff_mesh = build_cliff_mesh()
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

func mat(color: Color) -> StandardMaterial3D:
	if not material_cache.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = .86
		material_cache[color] = material
	return material_cache[color]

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
		instance.material_override = mat(key[1])
		if not key[2]:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(instance)
	batches.clear()

func casts_shadow(dimensions: Vector3) -> bool:
	return not lean_rendering or dimensions[dimensions.min_axis_index()]>.095

func box(point: Vector3, dimensions: Vector3, color: Color, collision := false, yaw := 0.0) -> void:
	var frame := Basis(Vector3.UP, yaw)
	var bevel := detailed and not lean_rendering and dimensions[dimensions.min_axis_index()]>.12 and dimensions[dimensions.max_axis_index()]<dimensions[dimensions.min_axis_index()]*13.0
	piece(rounded if bevel else cube,point,dimensions,color,frame)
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
	var bark := Color("#705139")
	var green := Color("#7d9d38").lerp(Color("#386a37"),snappedf(shade,.2))
	column(p+Vector3.UP*scale_value*.92,.29*scale_value,.19*scale_value,1.84*scale_value,bark,7)
	if blocks:
		var collider := CollisionShape3D.new()
		var trunk := CylinderShape3D.new()
		trunk.radius = .29*scale_value
		trunk.height = 2.0*scale_value
		collider.shape = trunk
		collider.position = p+Vector3.UP*scale_value
		solid.add_child(collider)
	for tier in 3:
		var radius := [1.32,1.05,.72][tier] as float
		var tier_center := (2.12+tier*.87)*scale_value
		column(p+Vector3.UP*(tier_center-.63*scale_value),radius*scale_value,radius*.98*scale_value,.22*scale_value,green.darkened(.16),8)
		column(p+Vector3.UP*tier_center,radius*scale_value,radius*.16*scale_value,1.42*scale_value,green.lightened(.04*tier),8)

func broadleaf(p: Vector3, scale_value: float) -> void:
	column(p+Vector3.UP*1.14*scale_value,.23,.15,2.4*scale_value,WOOD,7)
	for i in 4:
		var angle := TAU*i/4.0
		var offset := Vector3(cos(angle),0,sin(angle))*scale_value*.7
		blob(p+offset+Vector3.UP*(2.5+.22*i)*scale_value,Vector3(2.4,2.6,2.3)*scale_value,Color("#6b9937").lightened(.05*i),angle)

func lamp(p: Vector3, yaw := 0.0) -> void:
	var mount := Basis(Vector3.UP,yaw)
	var dome := p+mount*Vector3(1.13,3.98,0)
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
	for side in [-.63,.63]:
		box(p+Vector3(side,.23,0).rotated(Vector3.UP,yaw),Vector3(.11,.46,.51),METAL,false,yaw)
	for z in [-.18,0.0,.18]:
		box(p+Vector3(0,.48,z).rotated(Vector3.UP,yaw),Vector3(1.65,.095,.15),WOOD,false,yaw)
	for y in [.67,.84]:
		box(p+Vector3(0,y,-.24).rotated(Vector3.UP,yaw),Vector3(1.65,.13,.09),WOOD,false,yaw)

func signboard(p: Vector3, text: String, yaw := 0.0) -> void:
	var width := .46+text.length()*.19
	column(p+Vector3.UP, .07, .07, 2.0, METAL, 8)
	box(p+Vector3.UP*1.92,Vector3(width,.58,.12),Color("#183f44"),false,yaw)
	lettering(text,p+Vector3(0,1.92,.075).rotated(Vector3.UP,yaw),.31,WHITE,yaw)
