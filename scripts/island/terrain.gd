extends "res://scripts/island/kit.gd"

const COAST := [
	Vector2(-199,-82),Vector2(-193,-111),Vector2(-174,-139),Vector2(-149,-153),
	Vector2(-115,-155),Vector2(-76,-157),Vector2(-49,-172),Vector2(-26,-170),Vector2(-7,-160),
	Vector2(17,-155),Vector2(36,-172),Vector2(55,-167),Vector2(75,-166),Vector2(108,-177),
	Vector2(140,-174),Vector2(167,-154),Vector2(185,-126),Vector2(191,-95),
	Vector2(174,-61),Vector2(173,-34),Vector2(172,-3),Vector2(163,25),
	Vector2(145,57),Vector2(157,82),Vector2(156,113),Vector2(137,143),
	Vector2(104,161),Vector2(63,164),Vector2(22,153),Vector2(-7,126),
	Vector2(-40,134),Vector2(-72,154),Vector2(-111,159),Vector2(-138,149),
	Vector2(-157,128),Vector2(-168,100),Vector2(-179,64),Vector2(-186,27),
	Vector2(-177,2),Vector2(-187,-29),Vector2(-183,-54),
]
const LOOP := [
	Vector2(-157,-102),Vector2(-142,-115),Vector2(-102,-119),Vector2(-52,-122),
	Vector2(-9,-121),Vector2(28,-116),Vector2(61,-108),Vector2(104,-105),
	Vector2(137,-85),Vector2(148,-51),Vector2(145,2),Vector2(137,43),
	Vector2(123,76),Vector2(128,109),Vector2(105,131),Vector2(70,137),
	Vector2(36,126),Vector2(8,106),Vector2(-22,96),Vector2(-50,109),
	Vector2(-81,132),Vector2(-122,129),Vector2(-151,104),Vector2(-157,68),
	Vector2(-163,26),Vector2(-158,-20),Vector2(-155,-60),
]
const CONNECTORS := [
	[Vector2(-160,23),Vector2(-120,23),Vector2(-83,23),Vector2(-43,21),Vector2(0,22),Vector2(41,26),Vector2(90,26),Vector2(142,25)],
	[Vector2(-101,-119),Vector2(-100,-97),Vector2(-100,-59),Vector2(-100,-18),Vector2(-101,23),Vector2(-98,56),Vector2(-100,101),Vector2(-116,131)],
	[Vector2(35,-115),Vector2(34,-91),Vector2(35,-54),Vector2(34,-18),Vector2(41,26)],
	[Vector2(8,106),Vector2(11,75),Vector2(21,51),Vector2(41,26)],
	[Vector2(77,26),Vector2(78,55),Vector2(67,93),Vector2(69,137)],
	[Vector2(-99,94),Vector2(-65,91),Vector2(-38,84),Vector2(11,75),Vector2(67,93),Vector2(126,103)],
	[Vector2(-156,-73),Vector2(-170,-79),Vector2(-173,-107),Vector2(-157,-102)],
]
const HILLS := [
	[Vector2(112,-62),Vector2(25,27),11.0],
	[Vector2(156,-139),Vector2(28,33),17.0],
	[Vector2(100,-142),Vector2(22,28),12.0],
	[Vector2(-137,-138),Vector2(27,15),8.0],
	[Vector2(143,123),Vector2(12,21),8.5],
	[Vector2(-141,132),Vector2(18,16),7.0],
]
const STAIR_TOP := Vector3(-13,-.055,-126.45)
const STAIR_BOTTOM := Vector3(-13,-1.58,-140.8)
const SEA_LEVEL := -2.35
const POOL_CENTER := Vector2(102,-12)
const POOL_RADII := Vector2(16,18)
const POND_HEIGHT := -1.22
const MESH_SIZE := Vector2i(185,168)
const TERRAIN_ORIGIN := Vector2(-220,-199)
const GRID_STEP := 2.4

var outline: PackedVector2Array
var circuit: PackedVector2Array
var map_features: Array[Dictionary] = []
var road_bounds: Array[Rect2] = []
var road_segments: Array[PackedVector2Array] = []
var contours: FastNoiseLite
var bathymetry: ImageTexture
var ocean_shader := preload("res://assets/island_water.gdshader")

func build_world() -> DirectionalLight3D:
	start_kit()
	outline = smooth_route(COAST,true)
	contours = FastNoiseLite.new()
	contours.seed = 604
	contours.frequency = .085
	circuit = smooth_route(LOOP,true)
	add_road(circuit,10.6)
	for route in CONNECTORS:
		add_road(smooth_route(route,false),8.0)
	terrain_mesh()
	water(Rect2(-510,-510,1020,1020),SEA_LEVEL,Color("#21c3bd"),Color("#14628e"),.48,.65,true)
	return daylight()

func smooth_route(points: Array, closed: bool) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in points.size() if closed else points.size()-1:
		var a: Vector2 = points[(i-1+points.size())%points.size()] if closed or i>0 else points[i]
		var b: Vector2 = points[i]
		var c: Vector2 = points[(i+1)%points.size()]
		var d: Vector2 = points[(i+2)%points.size()] if closed or i+2<points.size() else c
		var samples := maxi(2,ceili(b.distance_to(c)/3.2))
		for sample in samples:
			result.append(b.cubic_interpolate(c,a,d,float(sample)/samples))
	result.append(points[0] if closed else points[-1])
	return result

func coastal_distance(p: Vector2) -> float:
	var nearest := INF
	for i in COAST.size():
		var a: Vector2 = COAST[i]
		var b: Vector2 = COAST[(i+1)%COAST.size()]
		nearest = minf(nearest,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,a,b)))
	return sqrt(nearest) * (1 if Geometry2D.is_point_in_polygon(p,outline) else -1)

func beach_factor(p: Vector2) -> float:
	return smoothstep(-79,-60,p.x)*(1.0-smoothstep(26,42,p.x))*(1.0-smoothstep(-144,-127,p.y))

func ground(p: Vector2) -> float:
	var distance := coastal_distance(p)
	var shore := -3.1*(1.0-smoothstep(-4.0,13.0,distance))
	var basin := ((p-POOL_CENTER)/POOL_RADII).length()
	var pool := -2.1*(1.0-smoothstep(.72,1.10,basin))
	var height := minf(shore,minf(-1.55*beach_factor(p),pool))
	if absf(p.x-STAIR_TOP.x)<5.2 and p.y< -128.35 and p.y> -141.2:
		var progress := inverse_lerp(STAIR_TOP.z,STAIR_BOTTOM.z,p.y)
		var lower := lerpf(STAIR_TOP.y,STAIR_BOTTOM.y,progress)-.32
		var strength := 1.0-smoothstep(3.2,5.2,absf(p.x-STAIR_TOP.x))
		height = lerpf(height,minf(height,lower),strength)
	if detailed and height>=-.01:
		for hill in HILLS:
			var radius: float = ((p-hill[0])/hill[1]).length()
			height += hill[2]*(1.0-smoothstep(.11,1.0,radius))
	return height

func terrain_mesh() -> void:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var columns := MESH_SIZE.x
	var rows := MESH_SIZE.y
	var elevations := PackedFloat32Array()
	for row in rows:
		for col in columns:
			var p := TERRAIN_ORIGIN+Vector2(col,row)*GRID_STEP
			var elevation := ground(p)
			elevations.append(elevation)
			var variation := contours.get_noise_2dv(p)
			var meadow := Color("#83994f").lerp(Color("#566d43"),.5+variation*.5)
			var sand := Color("#e0c296").lerp(Color("#c8a378"),.5+variation*.5)
			var stony := Color("#777d7a").lerp(Color("#a2a094"),.5+variation*.5)
			var color := meadow.lerp(stony,1.0-smoothstep(-2.2,-.12,elevation))
			var beach := beach_factor(p)
			color = color.lerp(sand,maxf(beach,1.0-smoothstep(-2.2,-1.7,elevation)))
			vertices.append(Vector3(p.x,elevation,p.y))
			colors.append(color)
			if row and col:
				var index := row*columns+col
				indices.append_array(PackedInt32Array([index-columns-1,index-columns,index,index-columns-1,index,index-1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.generate_normals()
	var terrain_material := ShaderMaterial.new()
	terrain_material.shader = preload("res://assets/island_ground.gdshader")
	terrain_material.set_shader_parameter("terrain_detail",GROUND_DETAIL)
	surface(st.commit(),terrain_material,true)
	bathymetry = ImageTexture.create_from_image(
		Image.create_from_data(columns,rows,false,Image.FORMAT_RF,elevations.to_byte_array()))

func water(rect: Rect2, y: float, light: Color, dark: Color, rate: float, fade: float, coastal := false) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = rect.size
	var material := ShaderMaterial.new()
	material.shader = ocean_shader
	material.set_shader_parameter("terrain_detail",GROUND_DETAIL)
	material.set_shader_parameter("teal",light)
	material.set_shader_parameter("deep",dark)
	material.set_shader_parameter("tiling",rate)
	material.set_shader_parameter("deep_mix",fade)
	material.set_shader_parameter("lite",lean_rendering)
	if coastal:
		material.set_shader_parameter("use_bathymetry",true)
		material.set_shader_parameter("bathymetry",bathymetry)
		material.set_shader_parameter("terrain_origin",TERRAIN_ORIGIN)
		material.set_shader_parameter("terrain_span",Vector2(MESH_SIZE-Vector2i.ONE)*GRID_STEP)
	var plane := surface(mesh,material)
	plane.position = Vector3(rect.get_center().x,y,rect.get_center().y)
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func add_road(points: PackedVector2Array, width: float) -> void:
	map_features.append({"kind":"roads","points":points,"width":width})
	road_segments.append(points)
	var bounds := Rect2(points[0],Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	road_bounds.append(bounds)
	ribbon(points,width,.028,ASPHALT)
	var road_length := 0.0
	var next_mark := 4.0
	for i in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		var length := a.distance_to(b)
		var heading := a.direction_to(b)
		while road_length+length>next_mark:
			var p := a+heading*(next_mark-road_length)
			box(Vector3(p.x,ground(p)+.057,p.y),Vector3(.12,.012,1.8),YELLOW,false,heading.angle_to(Vector2.DOWN))
			next_mark += 5.2
		road_length += length

func ribbon(points: PackedVector2Array, width: float, lift: float, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prior := PackedVector3Array()
	for i in points.size():
		var direction := points[maxi(i-1,0)].direction_to(points[mini(i+1,points.size()-1)])
		var edge := direction.orthogonal()*width*.5
		var sides := PackedVector3Array()
		for p in [points[i]-edge,points[i]+edge]:
			sides.append(Vector3(p.x,ground(p)+lift,p.y))
		if i:
			for vertex in [prior[0],prior[1],sides[0],sides[0],prior[1],sides[1]]:
				st.set_normal(Vector3.UP)
				st.add_vertex(vertex)
		prior = sides
	var material := mat(color)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface(st.commit(),material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func away_from_road(p: Vector2, gap: float) -> bool:
	for i in road_segments.size():
		if not road_bounds[i].grow(gap).has_point(p):
			continue
		var points := road_segments[i]
		for n in range(1,points.size()):
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p,points[n-1],points[n]))<gap:
				return false
	return true

func daylight() -> DirectionalLight3D:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#438ed8")
	sky_material.sky_horizon_color = Color("#afdff4")
	sky_material.ground_bottom_color = Color("#4393af")
	sky_material.ground_horizon_color = Color("#bbd9e8")
	sky_material.sun_angle_max = 18.0
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d2dff4")
	environment.ambient_light_energy = .50
	environment.fog_enabled = true
	environment.fog_light_color = Color("#adcce7")
	environment.fog_density = .00095
	environment.fog_sky_affect = .15
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-43,-58,0)
	sun.light_color = Color("#fff1d9")
	sun.light_energy = .77
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 108.0
	sun.directional_shadow_split_1 = .13
	sun.directional_shadow_split_2 = .33
	sun.directional_shadow_split_3 = .64
	add_child(sun)
	return sun
