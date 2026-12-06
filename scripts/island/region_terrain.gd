extends "res://scripts/island/districts.gd"

const OutskirtsLayout := preload("res://scripts/island/outskirts_layout.gd")

var detail_dressing: Node3D

const REGION_COAST := [
	Vector2(-1680,-950),Vector2(-1500,-1200),Vector2(-1110,-1370),Vector2(-790,-1300),
	Vector2(-540,-1080),Vector2(-260,-1005),Vector2(70,-1080),Vector2(310,-1360),
	Vector2(770,-1505),Vector2(1280,-1475),Vector2(1715,-1250),Vector2(1820,-880),
	Vector2(1740,-440),Vector2(1620,-90),Vector2(1730,320),Vector2(1710,720),
	Vector2(1580,1110),Vector2(1230,1350),Vector2(815,1500),Vector2(360,1420),
	Vector2(120,1265),Vector2(-125,1390),Vector2(-490,1530),Vector2(-915,1430),
	Vector2(-1290,1240),Vector2(-1575,940),Vector2(-1750,550),Vector2(-1820,90),
	Vector2(-1740,-335),Vector2(-1830,-640),
]
const REGION_BOUNDS := Rect2(-1900,-1600,3800,3200)
const SAMPLE_ORIGIN := Vector2(-2048,-1792)
const SAMPLE_GRID := Vector2i(513,449)
const SAMPLE_STEP := 8.0
const TILE := 32
const CANAL_WIDTH := 29.0
const AIRFIELD_HEIGHT := 38.0
const ROAD_CELL := 26.0
const REGION_HILLS := [
	[Vector2(920,-1090),Vector2(480,380),215.0],
	[Vector2(1430,-1050),Vector2(340,385),265.0],
	[Vector2(1550,-500),Vector2(220,310),116.0],
	[Vector2(610,-590),Vector2(410,440),54.0],
	[Vector2(-1380,640),Vector2(350,480),66.0],
	[Vector2(-920,930),Vector2(280,300),34.0],
	[Vector2(-1010,-1120),Vector2(260,175),29.0],
]
const LOWER_LAKE := Vector2(1240,-450)
const UPPER_LAKE := Vector2(1220,-735)
const MAIN_ROADS := [
	[Vector2(-1610,-880),Vector2(-1450,-735),Vector2(-1240,-645),Vector2(-960,-620),Vector2(-580,-638),Vector2(-305,-780),Vector2(-60,-875),Vector2(255,-820),Vector2(480,-630),Vector2(630,-460),Vector2(910,-380)],
	[Vector2(-1240,-645),Vector2(-1320,-320),Vector2(-1390,-20),Vector2(-1450,220),Vector2(-1340,420),Vector2(-1150,660),Vector2(-920,795),Vector2(-590,860),Vector2(-315,855),Vector2(-252,855),Vector2(36,855),Vector2(135,855),Vector2(475,830),Vector2(820,800),Vector2(1440,800)],
	[Vector2(-1390,-20),Vector2(-1160,65),Vector2(-820,120),Vector2(-518,193),Vector2(-320,345),Vector2(-252,345),Vector2(36,345),Vector2(170,345),Vector2(480,315),Vector2(790,300),Vector2(1100,375),Vector2(1440,500)],
	[Vector2(-960,-620),Vector2(-909,-318),Vector2(-786,-125),Vector2(-518,193)],
	[Vector2(480,-630),Vector2(480,-382),Vector2(500,-100),Vector2(480,315),Vector2(475,830),Vector2(540,1120)],
	[Vector2(790,300),Vector2(850,85),Vector2(1000,-140),Vector2(910,-380),Vector2(1090,-398)],
	[Vector2(1440,500),Vector2(1440,800),Vector2(1380,1020),Vector2(1080,1150),Vector2(800,1110),Vector2(540,1120)],
	[Vector2(-320,345),Vector2(-325,580),Vector2(-315,855),Vector2(-320,1110)],
	[Vector2(170,345),Vector2(170,595),Vector2(135,855),Vector2(140,1130)],
]
const TRAILS := [
	[Vector2(910,-380),Vector2(1090,-342),Vector2(1150,-330),Vector2(1320,-323),Vector2(1420,-400),Vector2(1440,-598),Vector2(1347,-704),Vector2(1377,-822),Vector2(1268,-894),Vector2(1240,-1020),Vector2(1140,-1028),Vector2(1160,-1100),Vector2(1070,-1145),Vector2(1010,-1110),Vector2(950,-1045)],
	[Vector2(950,-1045),Vector2(866,-987),Vector2(720,-908),Vector2(730,-802),Vector2(618,-758),Vector2(693,-668),Vector2(813,-614),Vector2(850,-527),Vector2(958,-501),Vector2(1005,-425),Vector2(1090,-342)],
	[Vector2(-305,-780),Vector2(-460,-915),Vector2(-410,-995),Vector2(-240,-952),Vector2(-30,-987),Vector2(178,-1055),Vector2(231,-1190),Vector2(312,-1235),Vector2(350,-1160)],
	[Vector2(-1450,220),Vector2(-1540,433),Vector2(-1470,538),Vector2(-1430,624),Vector2(-1500,718),Vector2(-1410,805),Vector2(-1320,905),Vector2(-1180,955),Vector2(-1040,987),Vector2(-930,1050),Vector2(-800,1130),Vector2(-650,1120),Vector2(-475,1125),Vector2(-320,1110)],
	[Vector2(-320,345),Vector2(-225,367),Vector2(-222,550),Vector2(-228,720),Vector2(-236,850),Vector2(-228,1015),Vector2(-244,1115),Vector2(-263,1260),Vector2(-173,1310),Vector2(-110,1250),Vector2(18,1220),Vector2(140,1130)],
	[Vector2(170,345),Vector2(29,388),Vector2(35,545),Vector2(10,730),Vector2(-28,860),Vector2(-21,1020),Vector2(-5,1130),Vector2(122,1190),Vector2(275,1280),Vector2(405,1198),Vector2(540,1120),Vector2(710,1220),Vector2(852,1250),Vector2(1060,1210),Vector2(1225,1120),Vector2(1380,1020)],
]
const REGION_PINS := [
	[Vector2(-1580,-923),"Porto"],[Vector2(-1120,-371),"Downtown"],
	[Vector2(-220,-970),"Lido"],[Vector2(1200,-620),"Foresta"],
	[Vector2(683,-464),"Aerodromo"],[Vector2(-1350,575),"Colline"],
	[Vector2(52,617),"Studi"],[Vector2(-470,580),"Deposito"],
	[Vector2(765,209),"Piccola Città"],[Vector2(1180,913),"Marina"],
]

# The water mesh is clipped to these same terrain triangles, never drawn as an
# oversized floating ellipse across the valley. Keep a drowned center and a
# continuous rim so isolated low points outside the basin cannot become water.
var regional_lakes: Array[Dictionary] = []
const LAKE_PROFILES := [
	[UPPER_LAKE,Vector2(90,64),30.0],
	[LOWER_LAKE,Vector2(124,92),3.0],
]

var samples := PackedFloat32Array()
var walking_routes: Array[PackedVector2Array] = []
var shore_edges := PackedVector2Array()
var counted_area := 0.0
var road_cells := {}
var road_lines: Array[Vector4] = []
var road_half_widths := PackedFloat32Array()
var maximum_half_width := 0.0

func build_world() -> DirectionalLight3D:
	start_kit()
	outline = smooth_route(REGION_COAST,true)
	shore_edges = PackedVector2Array(REGION_COAST)
	contours = FastNoiseLite.new()
	contours.seed = 604
	contours.frequency = .014
	await build_heightfield()
	await build_tiles()
	for route in MAIN_ROADS:
		await world_slice()
		add_regional_road(smooth_route(route,false),12.2)
	for route in TRAILS:
		add_walk(smooth_route(route,false))
	circuit = road_segments[0]
	water(Rect2(-7000,-7000,14000,14000),SEA_LEVEL,Color("#28c9ba"),Color("#155983"),.35,.67,true)
	for crossing in [345.0,855.0]:
		box_collision(Vector3(-108,1.12,crossing),Vector3(185,.56,12.25))
	var light := daylight()
	var world: WorldEnvironment = get_children().filter(func(node): return node is WorldEnvironment)[0]
	world.environment.fog_density = .000086
	world.environment.ambient_light_energy = .38
	light.light_energy = .78
	light.shadow_blur = 1.48
	light.directional_shadow_max_distance = 90.0 if lean_rendering else 148.0
	return light

func canal_x(z: float) -> float:
	return -117.0+sin(z*.0042)*24.0

func coastal_distance(p: Vector2) -> float:
	var nearest := INF
	var inside := false
	for i in shore_edges.size():
		var a := shore_edges[i]
		var b := shore_edges[(i+1)%shore_edges.size()]
		nearest = minf(nearest,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,a,b)))
		if (a.y>p.y)!=(b.y>p.y) and p.x<(b.x-a.x)*(p.y-a.y)/(b.y-a.y)+a.x:
			inside = not inside
	return sqrt(nearest)*(1.0 if inside else -1.0)

func beach_factor(p: Vector2) -> float:
	return smoothstep(-655,-470,p.x)*(1.0-smoothstep(230,320,p.x))*(1.0-smoothstep(-940,-895,p.y))

func raw_height(p: Vector2) -> float:
	var coastal := coastal_distance(p)
	var inland := smoothstep(-10,54,coastal+contours.get_noise_2dv(p*.28)*14.0)
	var relief := 1.4
	var edge := (1.0-smoothstep(12,135,coastal))*(1.0-beach_factor(p))
	if p.x>1550 or (p.x<-1450 and p.y>20):
		relief += edge*18.0*(.5+.5*contours.get_noise_2dv(p*.32))
	for hill in REGION_HILLS:
		var radius: float = ((p-hill[0])/hill[1]).length()
		relief += hill[2]*(1.0-smoothstep(.03,1.0,radius))
	var beach := beach_factor(p)
	var waves := contours.get_noise_2dv(p)
	var slope_zone := smoothstep(13,50,relief)
	relief += waves*2.7*slope_zone
	relief = lerpf(relief,-1.15,beach)
	var runway := (p-Vector2(710,-525)).abs()
	var platform := (1.0-smoothstep(220,355,runway.x))*(1.0-smoothstep(105,235,runway.y))
	relief = lerpf(relief,AIRFIELD_HEIGHT,platform)
	for lake in LAKE_PROFILES:
		var offset: Vector2 = p-lake[0]
		var radial: Vector2 = offset/lake[1]
		var nominal := radial.length()
		if nominal>1.46:
			continue
		var variation := contours.get_noise_2dv(p*.53)*.098+sin(radial.angle()*3.0)*.023
		var radius := nominal+variation*smoothstep(.35,.68,nominal)
		var altitude: float = lake[2]
		# There was no southern rim on the high lake: some of the plain was
		# below its water level and the large flat blue cap showed from below.
		var grade := lerpf(altitude-4.1,altitude+1.55,smoothstep(.68,1.14,radius))
		var core_blend := 1.0-smoothstep(1.13,1.45,nominal)
		relief = lerpf(relief,grade,core_blend)
		if nominal<1.38:
			var rim := altitude+1.35
			var defended := rim - smoothstep(1.16,1.38,nominal)*8.0
			if radius>=1.14:
				relief=maxf(relief,defended)
	if p.y>-100:
		var valley := absf(p.x-canal_x(p.y))
		var bed := lerpf(-3.9,minf(relief,1.4),smoothstep(CANAL_WIDTH,CANAL_WIDTH+29.0,valley))
		relief = lerpf(relief,minf(relief,bed),smoothstep(-100,30,p.y))
	var harbor: float = ((p-Vector2(1530,1197))/Vector2(145,114)).length()
	relief = lerpf(-4.4,relief,smoothstep(.72,1.10,harbor))
	return lerpf(-5.0,relief,inland)

func build_heightfield() -> void:
	samples.resize(SAMPLE_GRID.x*SAMPLE_GRID.y)
	for row in SAMPLE_GRID.y:
		if row%6==0: await world_slice()
		for col in SAMPLE_GRID.x:
			var p := SAMPLE_ORIGIN+Vector2(col,row)*SAMPLE_STEP
			samples[row*SAMPLE_GRID.x+col] = raw_height(p)
	bathymetry = ImageTexture.create_from_image(
		Image.create_from_data(SAMPLE_GRID.x,SAMPLE_GRID.y,false,Image.FORMAT_RF,samples.to_byte_array()))

func ground(p: Vector2) -> float:
	if samples.is_empty():
		return -5.0
	var cell := (p-SAMPLE_ORIGIN)/SAMPLE_STEP
	if cell.x<0 or cell.y<0 or cell.x>=SAMPLE_GRID.x-1 or cell.y>=SAMPLE_GRID.y-1:
		return -5.0
	var corner := cell.floor()
	var f := cell-corner
	var index := int(corner.y)*SAMPLE_GRID.x+int(corner.x)
	var a := samples[index]
	var b := samples[index+1]
	var c := samples[index+SAMPLE_GRID.x]
	var d := samples[index+SAMPLE_GRID.x+1]
	if f.x>=f.y:
		return a+(b-a)*f.x+(d-b)*f.y
	return a+(d-c)*f.x+(c-a)*f.y

func terrain_color(p: Vector2, height: float, incline: float) -> Color:
	var noise := contours.get_noise_2dv(p)
	var color := Color("#4b692f").lerp(Color("#778747"),.5+noise*.5)
	# Give the inland corridor, foothills and waterfront different soils.
	# This is a blend in vertex color, not a second field of terrain props.
	var valley_floor:=1.0-smoothstep(.33,1.02,((p-Vector2(-144,682))/Vector2(712,408)).length())
	var gravel:=smoothstep(-.42,.51,noise+contours.get_noise_2dv(p*.53)*.39)
	var canal_meadow:=1.0-smoothstep(58.0,95.0,absf(p.x-canal_x(p.y)))
	var coast_floor:=1.0-smoothstep(.32,1.02,((p-Vector2(1130,1051))/Vector2(530,339)).length())
	var valley_ground:=Color("#7b8052").lerp(Color("#9c9570"),gravel*.59).lerp(Color("#69814b"),canal_meadow*.81)
	color=color.lerp(valley_ground,valley_floor*.83).lerp(Color("#a2a57a").lerp(Color("#9e956d"),gravel),coast_floor*.58)
	var dry := smoothstep(6,31,height)*(1.0-smoothstep(-600,-225,-p.y))
	color = color.lerp(Color("#a88b60"),dry*.69)
	var woods := smoothstep(730,1120,p.x)*(1.0-smoothstep(-655,-380,p.y))
	color = color.lerp(Color("#24462c"),woods*.83)
	var stone := maxf(0,height+noise*95.0)
	var rock := Color("#9997a0").lerp(Color("#6d7785"),.5+noise*.5)
	color = color.lerp(rock,maxf(smoothstep(.31,.73,incline),smoothstep(140,224,stone)))
	var sand := Color("#d8b27f")
	var beach := beach_factor(p)
	if p.x>-370.0 and p.x<265.0 and p.y<-884.0 and p.y>-1120.0:
		# The Lido gets actual zones of material: dry sand, damp margin and
		# planted dunes inland. Evoke a beach without turning the whole island beige.
		var dry_mix := .47+.26*noise+.21*sin(p.x*.031+p.y*.038)*cos(p.y*.058)
		sand=Color("#d4b283").lerp(Color("#eacb97"),clampf(dry_mix,0.,1.))
		sand=sand.lerp(Color("#b79271"),(1.0-smoothstep(-2.36,-1.23,height))*.43)
	color=color.lerp(sand,maxf(beach,1.0-smoothstep(-2.10,-.62,height)))
	if p.x>-300.0 and p.x<239.0 and height>SEA_LEVEL+.43:
		var dune_line := -987.0-p.x*.242+noise*5.2
		var distance := absf(p.y-dune_line)
		var belt := (1.0-smoothstep(4.0,13.50,distance))*smoothstep(-.7,.55,noise)
		color=color.lerp(Color("#839062"),belt*.84)
	return color

func build_tiles() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/island_ground.gdshader")
	material.set_shader_parameter("terrain_detail",GROUND_DETAIL)
	material.set_shader_parameter("dense_detail",is_instance_valid(detail_dressing))
	material.set_shader_parameter("underwater_cutoff",SEA_LEVEL-.40)
	for ty in range(0,SAMPLE_GRID.y-1,TILE):
		for tx in range(0,SAMPLE_GRID.x-1,TILE):
			await world_slice()
			var vertices := PackedVector3Array()
			var colors := PackedColorArray()
			var indices := PackedInt32Array()
			var has_land := false
			for y in TILE+1:
				for x in TILE+1:
					var gx := tx+x
					var gy := ty+y
					var idx := gy*SAMPLE_GRID.x+gx
					var point := SAMPLE_ORIGIN+Vector2(gx,gy)*SAMPLE_STEP
					var h := samples[idx]
					var dx := (samples[idx+1]-h)/SAMPLE_STEP if gx<SAMPLE_GRID.x-1 else 0.0
					var dz := (samples[idx+SAMPLE_GRID.x]-h)/SAMPLE_STEP if gy<SAMPLE_GRID.y-1 else 0.0
					var incline := Vector2(dx,dz).length()
					has_land = has_land or h>SEA_LEVEL
					if x<TILE and y<TILE and h>SEA_LEVEL+.2 and incline<.47:
						counted_area += SAMPLE_STEP*SAMPLE_STEP
					vertices.append(Vector3(point.x,h,point.y))
					colors.append(terrain_color(point,h,incline))
					if x and y:
						var v := y*(TILE+1)+x
						indices.append_array(PackedInt32Array([v-TILE-2,v-TILE-1,v,v-TILE-2,v,v-1]))
			if has_land:
				var arrays := []
				arrays.resize(Mesh.ARRAY_MAX)
				arrays[Mesh.ARRAY_VERTEX] = vertices
				arrays[Mesh.ARRAY_COLOR] = colors
				arrays[Mesh.ARRAY_INDEX] = indices
				var draw := SurfaceTool.new()
				draw.create_from_arrays(arrays)
				draw.generate_normals()
				surface(draw.commit(),material,true)

func add_regional_road(points: PackedVector2Array, width: float) -> void:
	map_features.append({"kind":"roads","points":points,"width":width})
	road_segments.append(points)
	index_regional_road(points,width*.5)
	var bounds := Rect2(points[0],Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	road_bounds.append(bounds)
	regional_strip(points,width,.11,ASPHALT,true)
	var next_dash := 6.0
	var travelled := 0.0
	for i in range(1,points.size()):
		var from := points[i-1]
		var to := points[i]
		var length := from.distance_to(to)
		var heading := from.direction_to(to)
		while travelled+length>next_dash:
			var p := from+heading*(next_dash-travelled)
			var tangent := Vector3(heading.x,0,heading.y)
			tangent.y = (road_height(p+heading,width)-road_height(p-heading,width))*.5
			var right := Vector3.UP.cross(tangent).normalized()
			var along := tangent.normalized()
			piece(cube,Vector3(p.x,road_height(p,width)+.126,p.y),Vector3(.17,.015,2.1),YELLOW,
				Basis(right,along.cross(right),along))
			next_dash += 8.0
		travelled += length
	flush()

func road_height(p: Vector2, _width: float) -> float:
	if p.x<-1620 and p.y<-858:
		return maxf(ground(p),1.4)
	if absf(p.y-345)<16.0 or absf(p.y-855)<16.0:
		return maxf(ground(p),1.4)
	return ground(p)

func index_regional_road(points: PackedVector2Array,half_width: float) -> void:
	maximum_half_width = maxf(maximum_half_width,half_width)
	for i in range(1,points.size()):
		var a := points[i-1]
		var b := points[i]
		var start := (a.min(b)/ROAD_CELL).floor()
		var finish := (a.max(b)/ROAD_CELL).floor()
		var id := road_lines.size()
		road_lines.append(Vector4(a.x,a.y,b.x,b.y))
		road_half_widths.append(half_width)
		for z in range(int(start.y),int(finish.y)+1):
			for x in range(int(start.x),int(finish.x)+1):
				var cell := Vector2i(x,z)
				if not road_cells.has(cell):
					road_cells[cell] = []
				road_cells[cell].append(id)

func road_overlap(p: Vector2,reach: float,allowance: float,include_width: bool) -> bool:
	var padding := Vector2.ONE*reach
	var start := ((p-padding)/ROAD_CELL).floor()
	var finish := ((p+padding)/ROAD_CELL).floor()
	for z in range(int(start.y),int(finish.y)+1):
		for x in range(int(start.x),int(finish.x)+1):
			var cell := Vector2i(x,z)
			if not road_cells.has(cell):
				continue
			for id: int in road_cells[cell]:
				var line := road_lines[id]
				var closest := Geometry2D.get_closest_point_to_segment(p,Vector2(line.x,line.y),Vector2(line.z,line.w))
				var gap := road_half_widths[id]+allowance if include_width else reach
				if p.distance_squared_to(closest)<gap*gap:
					return true
	return false

func away_from_road(p: Vector2,gap: float) -> bool:
	if has_meta(&"unified_outskirts") and OutskirtsLayout.protect_from_infill(p,gap):
		return false
	return not road_overlap(p,gap,0.0,false)

func is_road_lane(p: Vector2,allowance := 0.0) -> bool:
	return road_overlap(p,maximum_half_width+allowance,allowance,true)

func regional_strip(points: PackedVector2Array, width: float, lift: float, color: Color, road: bool) -> void:
	var draw := SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prior := PackedVector3Array()
	var previous_center := Vector2.ZERO
	var distance := 0.0
	var included := false
	var trail := color.r>color.g+.095 or width<2.8 and color.r>color.g+.02
	for i in points.size():
		var tangent := points[maxi(i-1,0)].direction_to(points[mini(i+1,points.size()-1)])
		var edge := tangent.orthogonal()*width*.5
		var sides := PackedVector3Array()
		for p in [points[i]-edge,points[i]+edge]:
			var height := road_height(p,width) if road else ground(p)
			var surface_lift := lift
			if not road and trail and p.x>-239 and p.x<51 and p.y<-951.0 and p.y>-996.0:
				surface_lift=minf(lift,.037)
			sides.append(Vector3(p.x,height+surface_lift,p.y))
		var center := points[i]
		var span := previous_center.distance_to(center) if i else 0.0
		if i and (road or not strip_crosses_road(previous_center,center,width)):
			included = true
			var vertices := [prior[0],prior[1],sides[0],sides[0],prior[1],sides[1]]
			var uv := [Vector2(0.,distance),Vector2(width,distance),Vector2(0.,distance+span),
				Vector2(0.,distance+span),Vector2(width,distance),Vector2(width,distance+span)]
			for k in vertices.size():
				draw.set_normal(Vector3.UP)
				draw.set_uv(uv[k])
				draw.add_vertex(vertices[k])
			if is_instance_valid(detail_dressing):
				detail_dressing.record_quad(prior[0],prior[1],sides[0],sides[1],2 if road else (0 if trail else 1))
		prior = sides
		previous_center = center
		distance += span
	if not included:
		return
	var material: Material
	if road and color==ASPHALT:
		if not material_cache.has(&"regional_asphalt"):
			var asphalt := ShaderMaterial.new()
			asphalt.shader = preload("res://assets/island_asphalt.gdshader")
			asphalt.set_shader_parameter("terrain_detail",GROUND_DETAIL)
			asphalt.set_shader_parameter("base_color",ASPHALT)
			asphalt.set_shader_parameter("dense_detail",is_instance_valid(detail_dressing))
			material_cache[&"regional_asphalt"] = asphalt
		material = material_cache[&"regional_asphalt"]
	elif not road and is_instance_valid(detail_dressing):
		material = detail_paving(color,trail)
	else:
		var color_material := mat(color)
		color_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material = color_material
	# Only roads on the raised port deck need their own physics surface.
	# Inland roads follow the terrain, which provides a continuous collider
	# through intersections even when painted strips at different angles overlap.
	var dock_deck := road and points[0].x<-1500 and points[-1].x<-1500 and points[0].y<-858 and points[-1].y<-858
	surface(draw.commit(),material,dock_deck).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func detail_paving(color: Color, trail: bool, apron := false) -> ShaderMaterial:
	var key: Array = [&"surface_dressing",color,trail,apron]
	if not material_cache.has(key):
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://assets/island_walk_surface.gdshader")
		finish.set_shader_parameter("finish_library",FINISH_LIBRARY)
		finish.set_shader_parameter("finish_detail",GROUND_DETAIL)
		finish.set_shader_parameter("exterior_materials",EXTERIOR_MATERIALS)
		finish.set_shader_parameter("base_color",color)
		finish.set_shader_parameter("trail",trail)
		finish.set_shader_parameter("apron",apron)
		material_cache[key] = finish
	return material_cache[key]

func strip_crosses_road(a: Vector2,b: Vector2,width: float) -> bool:
	var clearance := maxf(width*.5-.4,0.0)
	return is_road_lane(a,clearance) or is_road_lane(b,clearance) or is_road_lane((a+b)*.5,clearance)

func add_walk(points: PackedVector2Array, width := 3.2, color := Color("#c59b75")) -> void:
	walking_routes.append(points)
	regional_strip(points,width,.12,color,false)

func region_water() -> void:
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .56
	var draw := SurfaceTool.new()
	draw.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(20,1440,8):
		var a := canal_x(z)
		var b := canal_x(z+8)
		for p in [Vector2(a-29,z),Vector2(a+29,z),Vector2(b-29,z+8),Vector2(b-29,z+8),Vector2(a+29,z),Vector2(b+29,z+8)]:
			draw.set_normal(Vector3.UP)
			var drop := smoothstep(1220,1360,p.y)
			draw.set_color(Color("#2aaab5").lerp(Color("#147c91"),drop))
			draw.add_vertex(Vector3(p.x,lerpf(-1.95,SEA_LEVEL-.05,drop),p.y))
	surface(draw.commit(),material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for lake in LAKE_PROFILES:
		lake_surface(lake[0],lake[1],lake[2])

func lake_inundates(point: Vector2,above := .0) -> bool:
	for lake in LAKE_PROFILES:
		var relative: Vector2 = (point-lake[0])/lake[1]
		if relative.length_squared()<1.21 and ground(point)<float(lake[2])+above:
			return true
	return false

func lake_vertex(p: Vector3,altitude: float,mesh: SurfaceTool) -> void:
	mesh.set_uv(Vector2(p.x,p.z)*.035)
	mesh.set_uv2(Vector2(maxf(altitude-p.y,0.0),0.0))
	mesh.set_normal(Vector3.UP)
	mesh.set_tangent(Plane(1,0,0,1))
	mesh.add_vertex(Vector3(p.x,altitude,p.z))

func clipped_lake_triangle(triangle: Array[Vector3],altitude: float,mesh: SurfaceTool) -> int:
	var wet: Array[Vector3] = []
	for i in 3:
		var a := triangle[i]
		var b := triangle[(i+1)%3]
		if a.y<altitude:
			wet.append(a)
		if (a.y<altitude)!=(b.y<altitude):
			wet.append(a.lerp(b,(altitude-a.y)/(b.y-a.y)))
	for i in range(1,wet.size()-1):
		for point in [wet[0],wet[i],wet[i+1]]:
			lake_vertex(point,altitude,mesh)
	return maxi(0,wet.size()-2)

func lake_surface(center: Vector2, radii: Vector2, altitude: float) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lower := ((center-radii*1.10-SAMPLE_ORIGIN)/SAMPLE_STEP).floor()
	var upper := ((center+radii*1.10-SAMPLE_ORIGIN)/SAMPLE_STEP).ceil()
	var triangles := 0
	for z in range(int(lower.y),int(upper.y)):
		for x in range(int(lower.x),int(upper.x)):
			var cell := SAMPLE_ORIGIN+Vector2(x,z)*SAMPLE_STEP
			if ((cell+Vector2.ONE*SAMPLE_STEP*.5-center)/radii).length()>1.14:
				continue
			var a := at(cell)
			var b := at(cell+Vector2(SAMPLE_STEP,0))
			var c := at(cell+Vector2(0,SAMPLE_STEP))
			var d := at(cell+Vector2.ONE*SAMPLE_STEP)
			triangles+=clipped_lake_triangle([a,b,d],altitude,mesh)
			triangles+=clipped_lake_triangle([a,d,c],altitude,mesh)
	if triangles<=0:
		return
	var material := ShaderMaterial.new()
	material.shader = ocean_shader
	material.set_shader_parameter("terrain_detail",GROUND_DETAIL)
	material.set_shader_parameter("teal",Color("#649a8a") if altitude>10.0 else Color("#58928f"))
	material.set_shader_parameter("deep",Color("#2b6573") if altitude>10.0 else Color("#2a6470"))
	material.set_shader_parameter("tiling",.57)
	material.set_shader_parameter("deep_mix",.30)
	material.set_shader_parameter("lake_depth_uv",true)
	material.set_shader_parameter("shelf_depth",2.4)
	material.set_shader_parameter("lite",lean_rendering)
	var water_mesh := surface(mesh.commit(),material)
	water_mesh.name="RivaLagoAlto" if altitude>10.0 else "RivaLagoBasso"
	water_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	regional_lakes.append({"center":center,"altitude":altitude,"triangles":triangles,"mesh":water_mesh})

func water(rect: Rect2, y: float, light: Color, dark: Color, rate: float, fade: float, coastal := false) -> void:
	super.water(rect,y,light,dark,rate,fade,coastal)
	if coastal:
		var plane: MeshInstance3D = get_child(-1)
		plane.material_override.set_shader_parameter("terrain_origin",SAMPLE_ORIGIN)
		plane.material_override.set_shader_parameter("terrain_span",Vector2(SAMPLE_GRID-Vector2i.ONE)*SAMPLE_STEP)
		plane.material_override.set_shader_parameter("shelf_depth",2.65)
		plane.name="RegionalOceanSurface"

func at(p: Vector2) -> Vector3:
	return Vector3(p.x,ground(p),p.y)
