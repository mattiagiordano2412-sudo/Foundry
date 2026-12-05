extends Node3D

const CountyPlaces := preload("res://scripts/island/county_places.gd")
const HoodStreetScene := preload("res://scripts/island/hood_street_scene.gd")
const HoodMainStreet := preload("res://scripts/island/hood_main_street.gd")
const WeatherGround := preload("res://scripts/graphics/weather/local_ground.gd")
const KIT := "res://assets/environment/forest_town/"
const PROP_CELL := 18.0
const EastTrail := preload("res://scripts/forest_town/east_trail.gd")
const MAP_MATERIALS := "res://assets/environment/map_materials/"
const TreeAtlas := preload("res://scripts/graphics/district_atelier.gd")
const PineAtelier := preload("res://scripts/forest_town/pine_atelier.gd")
const PineSceneArt := preload("res://scripts/forest_town/pine_scene_art.gd")
const DISTRICT := preload("res://scenes/hood/hood.tscn")
const Finish := preload("res://scripts/graphics/production_finish.gd")
const SOUTH_LINK := [Vector2(0,-46), Vector2(0,-52), Vector2(-1,-57),
	Vector2(-4,-62), Vector2(-10,-67), Vector2(-16,-69.5), Vector2(-23,-70), Vector2(-54,-70)]
const LOOP := [
	Vector2(-3.7,-30.0), Vector2(-10,-29), Vector2(-16,-25),
	Vector2(-23,-21), Vector2(-28,-15), Vector2(-31,-7),
	Vector2(-30,2), Vector2(-27,10), Vector2(-25,18),
	Vector2(-20,25), Vector2(-14,28), Vector2(-9,30), Vector2(-3.7,30),
]
var catalog := {}
var prop_cells := {}
var wood_surfaces := {}
var palette := {}
var terrain_collision: StaticBody3D
var trees := {}
var walking_strips: Array[PackedVector2Array] = []
var rng := RandomNumberGenerator.new()
var low_power := false
var hood_open := false
var embedded_in_island := false
var day_night_lamp_points := PackedVector3Array()
var map_features: Array[Dictionary] = []
var district: Node3D
var map_detail: Node3D

func landmark(kind: String, outline: PackedVector2Array) -> void:
	if hood_open:
		map_features.append({"kind":kind,"outline":outline})

func map_footprint(p: Vector3, dimensions: Vector3, yaw: float) -> void:
	var points := PackedVector2Array()
	for corner: Vector3 in [Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)]:
		var world := (corner*dimensions*.5).rotated(Vector3.UP,yaw)+p
		points.append(Vector2(world.x,world.z))
	landmark("buildings",points)

func map_tree(p: Vector2, radius: float) -> void:
	map_features.append({"kind":"trees","position":p,"radius":radius})

func build(reduced: bool) -> DirectionalLight3D:
	low_power = reduced
	rng.seed = 623190
	terrain_collision = StaticBody3D.new()
	terrain_collision.name = "LandAndTrunks"
	add_child(terrain_collision)
	if not embedded_in_island:
		shape(terrain_collision,Vector3(0,-.34,0),Vector3(80,.68,94))
	palette.grass = material("#c1c8b3", "grass")
	palette.road = material("#e2e8eb", "asphalt")
	palette.path = material("#c2b9a2", "trail")
	palette.shoulder = material("#878770")
	palette.concrete = material("#aba899")
	palette.service = material("#787a6d", "asphalt")
	palette.gravel = material("#9b917a", "trail")
	palette.paint = material("#e2c480")
	palette.cream = material("#d8d1b3")
	palette.rock = material("#696a58")
	palette.rubber = material("#343e38")
	if hood_open:
		palette.road = art_surface(preload("res://assets/environment/art_pine/pine-asphalt.jpg"),Color("#e9e9ee"),3.65)
		palette.service = revised_material("asphalt_patch",Color("#eeeeee"),5.7)
		palette.concrete = revised_material("paving",Color("#e9dfd4"),3.8)
		palette.grass = art_surface(preload("res://assets/environment/art_pine/pine-moss.jpg"),Color("#c8d6a5"),5.90)
		palette.path = revised_material("gravel",Color("#e1d7b6"),3.2)
		palette.gravel = palette.path
	pad("Forest floor",Vector2.ZERO,Vector2(120,130),0.0,palette.grass)
	connect_paths()
	service_station()
	cabins()
	if hood_open:
		EastTrail.build(self)
	plant_forest()
	if hood_open:
		connect_hood()
	build_prop_cells()
	var mobile := low_power or OS.has_feature("mobile") or "--island-mobile" in OS.get_cmdline_user_args()
	PineAtelier.attach(self,hood_open,mobile)
	if hood_open:
		PineSceneArt.install(self,mobile)
	if embedded_in_island and hood_open:
		CountyPlaces.pine(self,mobile)
		CountyPlaces.hood(self,mobile)
		HoodStreetScene.attach(self,mobile)
		HoodMainStreet.attach(self,mobile)
	return null if embedded_in_island else light_set()

func material(html: String, tile := "") -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = Color(html)
	result.roughness = .93
	if not tile.is_empty() and ResourceLoader.exists(KIT + tile + ".png"):
		result.albedo_texture = load(KIT + tile + ".png")
		result.uv1_scale = Vector3(.37,.37,1) if tile=="grass" else Vector3(.72,.72,1)
		Finish.roughen(result,BaseMaterial3D.TEXTURE_CHANNEL_ALPHA,.96)
	return result

func art_surface(texture:Texture2D,tint:Color,metres:float) -> StandardMaterial3D:
	var finish:=StandardMaterial3D.new()
	finish.albedo_texture=texture
	finish.albedo_color=tint
	finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	finish.uv1_scale=Vector3(1./metres,1./metres,1.)
	finish.roughness=.91
	return finish

func revised_material(texture: String, tint: Color, scale: float) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = tint
	result.albedo_texture = load(MAP_MATERIALS+texture+".png")
	result.uv1_scale = Vector3(1.0/scale,1.0/scale,1)
	Finish.roughen(result,BaseMaterial3D.TEXTURE_CHANNEL_ALPHA,.94)
	return result

func road_sign(p: Vector3, yaw: float, title: String, detail: String) -> void:
	item("road_sign",p,yaw,Vector3(1.82,2.65,.34))
	var front := Vector3(0,0,.24).rotated(Vector3.UP,yaw)
	text_sign(title,p+front+Vector3.UP*2.58,yaw,.009,Color("#fff0bc"))
	text_sign(detail,p+front+Vector3.UP*2.32,yaw,.007,Color("#fff0bc"))

const HoodRoadPlan := preload("res://assets/environment/hood/layout.gd")

func is_prop_road(point: Vector2,extra := .20) -> bool:
	var points := road_z()
	for i in range(1,points.size()):
		if Geometry2D.get_closest_point_to_segment(point,points[i-1],points[i]).distance_to(point)<3.7+extra:
			return true
	if not hood_open:
		return false
	for feature in map_features:
		if feature.kind!= "roads" or not feature.has("points"):
			continue
		var road_line: PackedVector2Array = feature.points
		for i in range(1,road_line.size()):
			if Geometry2D.get_closest_point_to_segment(point,road_line[i-1],road_line[i]).distance_to(point)<float(feature.width)*.5+extra:
				return true
	for record in HoodRoadPlan.GEOMETRY["roads"]:
		var way: Array = record[1]
		for i in range(1,way.size()):
			var a := Vector2(-54.0-float(way[i-1][1]),-70.0-float(way[i-1][0]))
			var b := Vector2(-54.0-float(way[i][1]),-70.0-float(way[i][0]))
			if Geometry2D.get_closest_point_to_segment(point,a,b).distance_to(point)<float(record[0])*.5+extra:
				return true
	return false

func road_z() -> PackedVector2Array:
	return PackedVector2Array([Vector2(0,-46),Vector2(0,39),Vector2(.5,46)])

func connect_paths() -> void:
	strip("Gravel road verge",road_z(),9.36,.007,palette.shoulder)
	strip("County Road",road_z(),7.28,.012,palette.road)
	for x in [-3.35,3.35]:
		pad("White edge stripe",Vector2(x,-2.5),Vector2(.07,83),.016,palette.cream)
	var paint_st := SurfaceTool.new()
	paint_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-42,45,5):
		quad(paint_st,Vector2(-.06,z),Vector2(.06,z),Vector2(.06,z+2.25),Vector2(-.06,z+2.25),.018)
	add_surface("Broken center stripe",paint_st,palette.paint)
	strip("Loop soft edge",cornered(LOOP),3.12,.019,palette.shoulder)
	strip("Woodland loop",cornered(LOOP),2.65,.022,palette.path)
	for z in ([] if embedded_in_island else ([44.4] if hood_open else [-44.4,44.4])):
		for x in [-3.0,0.0,3.0]:
			model("fence",Vector3(x,0,z),0,Vector3(1.13,1,1))
		collision_box("County Road closed",Vector3(0,.66,z),Vector3(9.4,1.32,.37))
		item("road_sign",Vector3(-5.3,0,z+2.6),PI if z>0 else 0,Vector3(.34,2.4,.36))
	var park_sign := Vector3(-5.93 if embedded_in_island else -5.35,0,-33.5)
	item("road_sign",park_sign,PI,Vector3(1.8,2.5,.29))
	text_sign("PINE CREEK", park_sign+Vector3(0,2.53,-.25),PI,.011,Color("#fff0bc"))
	text_sign("COUNTY ROAD",park_sign+Vector3(0,2.30,-.26),PI,.007,Color("#e6d9a8"))
	if hood_open:
		road_sign(Vector3(4.91,0,28.6),0,"CABINE  /  LAGO","DISTRIBUTORE  /  HOOD")
	for z in [-32.2,-23.9,-12.8,5.6,21.8,36.4]:
		item("lamp",Vector3(5.1,0,z),0,Vector3(.31,3.65,.31))

func connect_hood() -> void:
	var points := PackedVector2Array(SOUTH_LINK)
	map_features.append({"kind":"land","points":points,"width":31.0})
	strip("South verge",points,13.4,.001,palette.grass)
	if not embedded_in_island:
		collision_box("South road foundation",Vector3(-23.3,-.26,-61.1),Vector3(62.1,.5,32.2))
	strip("County shoulder south",points,9.36,.007,palette.shoulder)
	strip("County Road south",points,7.28,.012,palette.road)
	var rng_link := RandomNumberGenerator.new()
	rng_link.seed = 166
	for index in range(1,points.size()):
		var start := points[index-1]
		var finish := points[index]
		var heading := (finish-start).normalized()
		var normal := Vector2(-heading.y,heading.x)
		var yaw := -heading.angle()
		var length := start.distance_to(finish)
		for offset in range(2,ceili(length),4):
			var dash := start + heading * offset
			strip("South lane marking",PackedVector2Array([dash,dash+heading*1.52]),.12,.019,palette.paint)
		for side in [-1,1]:
			var mid: Vector2 = (start+finish)*.5 + normal*side*6.05
			collision_box("South roadside bank",Vector3(mid.x,1.5,mid.y),Vector3(length+1.65,3,.75),yaw)
			for offset in range(1,ceili(length),3):
				var post: Vector2 = start+heading*offset+normal*side*6.0
				model("fence",Vector3(post.x,0,post.y),yaw,Vector3(1.02,1.1,1))
				for row in [8.6,13.2,19.5]:
					var tree: Vector2 = start+heading*(offset+rng_link.randf_range(-1,1))+normal*side*row
					if tree.x>-32 and tree.x<-25:
						continue
					var size := rng_link.randf_range(.85,1.25) * (1.0 if tree.x > -34 else .56)
					var kind := "pine_a" if tree.x > -31 else "shrub"
					model(kind,Vector3(tree.x,-.14,tree.y),rng_link.randf_range(0,TAU),Vector3.ONE*size)
				model("shrub",Vector3(post.x,0,post.y),0,Vector3.ONE)
	pad("South woodland floor",Vector2(-25,-70),Vector2(71,54),-.07,palette.grass)
	var brook: StandardMaterial3D = material("#558f99")
	for shore in [[Vector2(-30,-75.1),Vector2(-26,-75.2),Vector2(-24.4,-95),Vector2(-33,-95)],
		[Vector2(-32,-64.6),Vector2(-26.1,-64.6),Vector2(-27.9,-51.8),Vector2(-35.5,-51.8)]]:
		var stream := PackedVector2Array(shore)
		EastTrail.water(self,stream,.034,brook)
		landmark("water",stream)
	road_sign(Vector3(-34.45,0,-75.24),PI*.5,"PONTE DEL PINO","HOOD  /  CAMPO")
	var hood_sign := Vector3(-6.34 if embedded_in_island else -5.18,0,-41.3)
	item("road_sign",hood_sign,0,Vector3(1.82,2.65,.34))
	text_sign("HOOD",hood_sign+Vector3(0,2.60,.23),0,.015,Color("#fff0bc"))
	text_sign("CAMPO BASKET",hood_sign+Vector3(0,2.34,.23),0,.008,Color("#fff0bc"))
	district = DISTRICT.instantiate() as Node3D
	district.position = Vector3(-54,0,-70)
	district.rotation.y = PI*.5
	add_child(district)
	if embedded_in_island:
		# Use Metropoli’s continuous collider on this flat parcel. Keeping the
		# old elevated box exposes a tiny vertical edge to vehicles at the join.
		district.get_node("Ground").collision_layer = 0
	for site in [Vector3(5.40,3.38,-12.6),Vector3(-5.35,3.38,-23.2),Vector3(5.32,3.38,-34.0),
			Vector3(-5.46,3.38,-41.6),Vector3(5.36,3.38,-52.8),Vector3(-5.36,3.38,-88.2),
			Vector3(-5.39,3.38,-102.2),Vector3(5.41,3.38,-74.22),Vector3(5.41,3.38,-98.0),Vector3(-23.3,2.29,-99.42),Vector3(-23.3,2.29,-101.93)]:
		day_night_lamp_points.append(to_local(district.to_global(site)))

func service_station() -> void:
	var forecourt := Vector2(12,-18.5)
	pad("Forecourt aggregate",forecourt,Vector2(17,17),.014,palette.concrete)
	pad("Service siding",Vector2(23.95,-19),Vector2(3.88,11.0),.014,palette.concrete)
	pad("Service access",Vector2(21.3,-10.65),Vector2(7.5,2.4),.017,palette.service)
	pad("South driveway",Vector2(5,-25.1),Vector2(6.6,4.0),.017,palette.road)
	pad("North driveway",Vector2(5,-11.7),Vector2(6.6,4.0),.017,palette.road)
	pad("Station refuge",Vector2(4.9,-18.3),Vector2(2.18,7.7),.018,palette.grass)
	for x in [4.1,5.7]:
		pad("Refuge curb",Vector2(x,-18.3),Vector2(.15,7.7),.026,palette.cream)
	for z in [-22.11,-14.49]:
		pad("Refuge curb end",Vector2(4.9,z),Vector2(1.76,.14),.026,palette.cream)
	var rotation_y := -PI/2
	var market_pos := Vector3(19.2,0,-19.2)
	item("market",market_pos,rotation_y,Vector3(8.82,3.15,5.44))
	var fascia := market_pos+Vector3(-2.955,2.78,0)
	text_sign("PINE CREEK  MART",fascia,rotation_y,.018,Color("#194138"))
	var canopy_pos := Vector3(10,0,-19.4)
	day_night_lamp_points.append(canopy_pos+Vector3(0,3.36,-1.80))
	day_night_lamp_points.append(canopy_pos+Vector3(0,3.36,1.80))
	model("canopy",canopy_pos,rotation_y)
	for x in [-3.75,3.75]:
		for z in [-1.88,1.88]:
			var post := Vector3(x,1.84,z).rotated(Vector3.UP,rotation_y)+canopy_pos
			collision_box("Canopy post",post,Vector3(.48,3.68,.48))
	collision_box("Canopy overhead",canopy_pos+Vector3(0,3.79,0),Vector3(5.57,.61,9.23))
	for x in [-1.92,1.92]:
		var pump := canopy_pos+Vector3(x,0,0).rotated(Vector3.UP,rotation_y)
		item("pump",pump,rotation_y,Vector3(.79,1.62,.65))
	var canopy_brand := canopy_pos+Vector3(-2.821,3.673,0)
	text_sign("P I N E   F U E L",canopy_brand,rotation_y,.011,Color("#fff0bf"))
	for z in [-13.82,-11.47,-9.12]:
		pad("Bay line",Vector2(17.2,z),Vector2(4.65,.075),.026,palette.cream)
	pad("Parking bay head",Vector2(19.52,-11.47),Vector2(.083,4.7),.026,palette.cream)
	if not hood_open:
		item("pickup",Vector3(17.50,0,-12.49),PI/2,Vector3(1.88,1.54,3.64))
	item("bin",Vector3(16.02,0,-22.34),rotation_y,Vector3(.61,.79,.60))
	item("bench",Vector3(15.27,0,-17.38),PI/2,Vector3(1.70,.96,.53))
	item("bin",Vector3(22.84,0,-20.4),PI/2,Vector3(.61,.79,.60))
	item("woodpile",Vector3(23,0,-22.83),PI/2,Vector3(1.22,.69,.79))
	for z in [-24.6,-21.76,-18.92,-16.08,-13.24]:
		item("fence",Vector3(25.0,0,z),PI/2,Vector3(2.84,1.12,.18))
	var fuel_sign := Vector3(5.02,0,-20.40)
	var sign_turn := PI + .42
	item("road_sign",fuel_sign,sign_turn,Vector3(1.92,2.65,.33))
	text_sign("PINE FUEL",fuel_sign+Vector3(0,2.51,.254).rotated(Vector3.UP,sign_turn),sign_turn,.011,Color("#fff1c4"))
	finish_forecourt()

func finish_forecourt() -> void:
	# Give the forecourt a pedestrian edge and pump/service markings without
	# altering its road surface classification or putting collisions in the bays.
	var concrete_detail := SurfaceTool.new()
	var wear := SurfaceTool.new()
	var markings := SurfaceTool.new()
	var caution := SurfaceTool.new()
	for tool: SurfaceTool in [concrete_detail,wear,markings,caution]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	finish_rect(concrete_detail,Vector2(15.56,-19.2),Vector2(1.48,8.48),.028)
	finish_rect(concrete_detail,Vector2(10.0,-19.4),Vector2(1.44,6.42),.023)
	for z in [-22.35,-20.77,-17.64,-16.10]:
		finish_rect(wear,Vector2(15.56,z),Vector2(1.38,.043),.033)
	for z in [-24.25,-14.35]:
		finish_rect(wear,Vector2(13.45,z),Vector2(1.42,.38),.034)
		for slat in 6:
			finish_rect(markings,Vector2(12.95+slat*.20,z),Vector2(.046,.27),.038)
	for x in [12.4,12.85,13.3,13.75,14.20]:
		finish_rect(markings,Vector2(x,-15.24),Vector2(.24,1.21),.029)
	for z in [-21.08,-20.57,-20.04,-18.96,-18.43,-17.92]:
		finish_rect(caution,Vector2(10.66,z),Vector2(.104,.32),.030)
	for x in [9.44,10.56]:
		finish_rect(wear,Vector2(x,-24.86),Vector2(.83,.63),.025)
	for z in [-24.2,-13.1]:
		finish_rect(caution,Vector2(7.13,z),Vector2(.23,1.10),.026)
		finish_rect(caution,Vector2(6.88,z+.47),Vector2(.73,.19),.026)
	add_surface("Pine Fuel - walkway and pump islands",concrete_detail,palette.concrete)
	add_surface("Pine Fuel - grates and service seams",wear,material("#4d5550"))
	add_surface("Pine Fuel - foot crossing and grates",markings,palette.cream)
	add_surface("Pine Fuel - fuel lane markings",caution,palette.paint)

func finish_rect(tool: SurfaceTool, center: Vector2, dimensions: Vector2, elevation: float) -> void:
	var half := dimensions*.5
	quad(tool,center-half,center+Vector2(half.x,-half.y),center+half,center+Vector2(-half.x,half.y),elevation)

func cabins() -> void:
	cabin("cabin_a",Vector3(-14.6,0,-17.3),0.50,Vector3(6.19,2.83,5.26),[Vector2(-15.3,-12.1),Vector2(-19.1,-13.0),
		Vector2(-20.0,-17.2),Vector2(-23.3,-21.0)],"01")
	cabin("cabin_b",Vector3(-18.1,0,-1.7),-1.42,Vector3(5.44,2.72,5.00),[Vector2(-30.8,-3.0)],"02")
	cabin("cabin_c",Vector3(-16.7,0,13.3),-1.22,Vector3(6.19,2.78,5.26),[Vector2(-26.1,13.3)],"03")
	strip("Cabin lane",cornered([Vector2(-3.86,4.7),Vector2(-13.1,4.2),Vector2(-20.7,4.4),Vector2(-26,3.8),Vector2(-29.3,4.7)]),2.45,.025,palette.path)
	strip("Lower cabin lane",PackedVector2Array([Vector2(-3.86,-14),Vector2(-9.0,-13),Vector2(-12.8,-12.3)]),2.38,.025,palette.path)
	strip("Clearing spur",PackedVector2Array([Vector2(-24.6,19.5),Vector2(-27.2,21.0)]),1.9,.024,palette.path)
	clearing(Vector2(-27.45,21.48),Vector2(2.00,1.88))
	item("bench",Vector3(-27.5,0,22.03),PI,Vector3(1.71,.89,.53))
	item("bin",Vector3(-24.6,0,19.65),0,Vector3(.61,.79,.60))
	item("stump",Vector3(-23.3,0,18.3),0,Vector3(.67,.47,.67))
	model("road_sign",Vector3(-26.92,0,19.05),PI*.71,Vector3(.65,.46,.70))
	collision_box("Trail sign footing",Vector3(-26.92,.58,19.05),Vector3(1.37,1.16,.22),PI*.71)
	text_sign("NORTH LOOP",Vector3(-26.77,1.13,18.94),PI*.71,.0064,Color("#fff0bc"))
	item("rock",Vector3(-25.8,0,22.72),.6,Vector3(1.79,.9,1.31))
	item("bench",Vector3(-9.5,0,-7.8),.28,Vector3(1.71,.89,.53))
	if not hood_open:
		item("pickup",Vector3(-9.22,0,-15.58),-.15,Vector3(1.88,1.54,3.64))

func cabin(key: String, point: Vector3, yaw: float, dimensions: Vector3, branch: Array, plaque: String) -> void:
	item(key,point,yaw,dimensions)
	var front := Vector3(0,0,dimensions.z*.5+1.93).rotated(Vector3.UP,yaw)+point
	collision_box("Porch foundation",front-Vector3(0,0,1.22).rotated(Vector3.UP,yaw)+Vector3.UP*.11,Vector3(dimensions.x,.22,1.18),yaw)
	var near := front + Vector3(0,0,1.15).rotated(Vector3.UP,yaw)
	strip("Porch path "+plaque,cornered([Vector2(front.x,front.z),Vector2(near.x,near.z)]+branch),1.46,.027,palette.path)
	var post := near + Vector3(1.04,0,0).rotated(Vector3.UP,yaw)
	item("mailbox",post,yaw,Vector3(.34,1.21,.55))
	var number := post + Vector3(0,.96,.27).rotated(Vector3.UP,yaw)
	text_sign(plaque,number,yaw,.006,Color("#fff2c2"))
	var pile := Vector3(dimensions.x*.54,0,-1.22).rotated(Vector3.UP,yaw)+point
	item("woodpile",pile,yaw,Vector3(1.26,.71,.76))

func plant_forest() -> void:
	for x in [-39.4,39.4]:
		if hood_open and x>0:
			collision_box("Rocky tree line south",Vector3(x,1.4,-28.3),Vector3(1.5,2.8,38.0))
			collision_box("Rocky tree line north",Vector3(x,1.4,39.4),Vector3(1.5,2.8,13.5))
		else:
			collision_box("Rocky tree line",Vector3(x,1.4,0),Vector3(1.5,2.8,94))
		for z in [-24.0,-9.6,6.1,19.5,34.1]:
			if hood_open and x>0 and z>-10 and z<32:
				continue
			model("fence",Vector3(x-signf(x)*.76,0,z),PI*.5,Vector3(1.5,.88,1))
	if embedded_in_island:
		for side in [-1,1]:
			collision_box("County entrance verge",Vector3(side*23.35,1.4,46),Vector3(33.3,2.8,1.5))
	else:
		collision_box("Woodland bank",Vector3(0,1.4,46),Vector3(80,2.8,1.5))
	if hood_open:
		for side in [-1,1]:
			collision_box("South woodland bank",Vector3(side*23.35,1.4,-46),Vector3(33.3,2.8,1.5))
	else:
		collision_box("Woodland bank",Vector3(0,1.4,-46),Vector3(80,2.8,1.5))
	for i in range(-3,4):
		var x := i*12.7
		for side in [-1,1]:
			var z: float = side*(46.8+rng.randf_range(-.5,2.2))
			var yaw := rng.randf_range(-.44,.44)
			if hood_open and (side<0 or embedded_in_island) and absi(i)<=1:
				continue
			if i==0:
				# Keep the visual road and the closure flat. The central ridge sits behind it.
				z += side*8.9
			embankment(Vector3(x,-.34,z),yaw,Vector3(1.15,1.09,1))
	for i in range(-3,4):
		for side in [-1,1]:
			if hood_open and side>0 and i in [-1,0,1,2]:
				continue
			embankment(Vector3(side*41.7,-.24,i*13.8),PI*.5,Vector3(1.08,1.31,1))
	for row in range(23):
		for column in range(22):
			var x := -49.0+column*4.6+rng.randf_range(-1.78,1.78)
			var z := -52.0+row*4.65+rng.randf_range(-1.70,1.70)
			var p := Vector2(x,z)
			if not tree_lot(p) or rng.randf()<.14:
				continue
			var key: String = ["pine_a","pine_b","pine_c"][rng.randi_range(0,2)]
			var scale_factor := rng.randf_range(.73,1.28)
			var position_3d := Vector3(x,perimeter_height(p),z)
			var stretch := Vector3(scale_factor,scale_factor*rng.randf_range(.93,1.22),scale_factor)
			var yaw := rng.randf_range(-PI,PI)
			var keep := not hood_open or z>=-44 or absf(x)>=8.0
			if hood_open and x>38 and z>-9.4 and z<32.3:
				keep = false
			var reserved_for_ranger := embedded_in_island and (CountyPlaces.PINE_SITE.has_point(p) or (
				absf(p.x-24.65)<1.70 and p.y>=-5.7 and p.y<=24.10))
			if keep and not reserved_for_ranger:
				var available: Array[String] = ["birch_01","birch_04","maple_05","pine_05"]
				var selector := posmod(row*7+column*13,23)
				var alternate := (x<-26 and z>-37 and z<37 and selector<4) or (x>19 and x<38 and z>-16 and z<37 and selector<3)
				if alternate:
					mixed_tree(key,available[selector],position_3d,yaw,stretch)
				elif hood_open and absf(x)<32 and absf(z)<34:
					PineSceneArt.foliage(self,key,position_3d,yaw,stretch)
				else:
					batch(key,position_3d,yaw,stretch)
				if hood_open and (row+column)%3==0:
					map_tree(p,2.8*scale_factor)
				if absf(x)<39 and absf(z)<45:
					shape(terrain_collision,position_3d+Vector3.UP*1.03,Vector3(.5,2.06,.5)*scale_factor)
			if rng.randf()<.45:
				var bush := position_3d+Vector3(rng.randf_range(-.9,1.2),0,rng.randf_range(-1.1,1.0))
				var bush_yaw := rng.randf_range(0,PI)
				var bush_scale := Vector3.ONE*rng.randf_range(.72,1.55)
				if keep and not reserved_for_ranger:
					batch("shrub",bush,bush_yaw,bush_scale)
			if rng.randf()<.065 and keep:
				var rock := position_3d+Vector3(1,0,.8)
				var rock_turn := rng.randf_range(0,PI)
				if not reserved_for_ranger:
					item("rock",rock,rock_turn,Vector3(1.45,.71,1.12))
	for m in [
		Vector3(-10,0,-35),Vector3(-14,0,-31),Vector3(-22,0,-26),Vector3(-33,0,-18),
		Vector3(-34,0,-5),Vector3(-33,0,4),Vector3(-31,0,15),Vector3(-28,0,21),
		Vector3(-21,0,29),Vector3(-10,0,33),Vector3(5.9,0,-29),Vector3(6.7,0,6),
		Vector3(13,0,4), Vector3(14,0,15),Vector3(8.8,0,25),Vector3(-8.1,0,39),
	]:
		batch("shrub",m,-.34,Vector3.ONE*rng.randf_range(1.0,1.35))
	for key in trees:
		for type in range(2):
			var transforms: Array = trees[key][type]
			if transforms.is_empty():
				continue
			var mesh := model_mesh(key)
			var instances := MultiMesh.new()
			instances.transform_format = MultiMesh.TRANSFORM_3D
			instances.mesh = mesh
			instances.instance_count = transforms.size()
			for i in transforms.size():
				instances.set_instance_transform(i,transforms[i])
			var stand := MultiMeshInstance3D.new()
			stand.name = key+("_Near" if type==0 else "_Backdrop")
			stand.multimesh = instances
			if type==1 or (low_power and key=="shrub"):
				stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(stand)

func embankment(p: Vector3,yaw: float,stretch: Vector3) -> void:
	model("mound",p,yaw,stretch)
	var faces: PackedVector3Array = model_mesh("mound").get_faces()
	for i in faces.size():
		faces[i] = faces[i]*stretch
	var earth := ConcavePolygonShape3D.new()
	earth.set_faces(faces)
	var body := StaticBody3D.new()
	body.name = "Embankment terrain"
	body.position = p
	body.rotation.y = yaw
	add_child(body)
	var collider := CollisionShape3D.new()
	collider.shape = earth
	body.add_child(collider)

func clearing(center: Vector2, dimensions: Vector2) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 20:
		for index in [-1,i,i+1]:
			var p := center
			if index>=0:
				var angle := TAU*float(index)/20.0
				p += Vector2(cos(angle),sin(angle))*dimensions*(1.0+.12*sin(3*angle))
			tool.set_normal(Vector3.UP)
			tool.set_uv(p)
			tool.add_vertex(Vector3(p.x,.024,p.y))
	add_surface("Gravel clearing",tool,palette.gravel)

func perimeter_height(p: Vector2) -> float:
	return clampf(maxf(absf(p.x)-38.0,absf(p.y)-44.0)*.20,0,1.40)

func tree_lot(p: Vector2) -> bool:
	if absf(p.x)>39 or absf(p.y)>45:
		return true
	if absf(p.x)<5.35 or Rect2(3.2,-32.8,24.7,26.5).has_point(p):
		return false
	if Rect2(-20,-23,14,31).has_point(p) or Rect2(-22,7,10,12).has_point(p):
		return false
	for path in walking_strips:
		for i in range(1,path.size()):
			if Geometry2D.get_closest_point_to_segment(p,path[i-1],path[i]).distance_squared_to(p)<10.3:
				return false
	return true

func batch(key: String,p: Vector3,yaw: float,stretch: Vector3) -> void:
	if not trees.has(key):
		trees[key] = [[],[]]
	var index := int(absf(p.x)>37 or absf(p.z)>43)
	trees[key][index].append(Transform3D(Basis.from_scale(stretch).rotated(Vector3.UP,yaw),p))

func mixed_tree(old: String,variant: String,p: Vector3,yaw: float,stretch: Vector3) -> void:
	TreeAtlas.load_atlas()
	var source: Mesh = TreeAtlas.atlas.get(variant)
	if not source:
		batch(old,p,yaw,stretch)
		return
	var before := model_mesh(old).get_aabb()
	var new := source.get_aabb()
	var size_value := before.size*stretch
	var factors := Vector3(size_value.x/maxf(new.size.x,.001),size_value.y/maxf(new.size.y,.001),size_value.z/maxf(new.size.z,.001))
	var key := "forest_variant_"+variant
	catalog[key] = source
	# The CC0 assets have centred horizontal origins and sit on the ground.
	batch(key,p,yaw,factors)

func model_mesh(key: String) -> Mesh:
	if not catalog.has(key):
		var scene: PackedScene = load(KIT+key+".glb")
		var asset := scene.instantiate()
		var instance := asset.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
		var mesh := instance.mesh.duplicate() as Mesh
		for index in mesh.get_surface_count():
			var surface := mesh.surface_get_material(index) as StandardMaterial3D
			var tiled_roof := surface and key=="cabin_b" and surface.resource_name=="Slate"
			if hood_open and tiled_roof:
				if not wood_surfaces.has("Shingle"):
					wood_surfaces["Shingle"] = revised_material("shingle",Color("#d5cdc6"),.66)
				mesh.surface_set_material(index,wood_surfaces["Shingle"])
			if surface and surface.albedo_texture==null and surface.resource_name in ["Cedar","Cedar light","Walnut","Bark"]:
				if not wood_surfaces.has(surface.resource_name):
					var timber := surface.duplicate() as StandardMaterial3D
					timber.albedo_texture = preload("res://assets/environment/art_pine/pine-cedar.jpg") if hood_open and surface.resource_name!="Bark" else preload("res://assets/environment/forest_town/wood.png")
					timber.albedo_color = timber.albedo_color.lerp(Color.WHITE,.40) if hood_open else timber.albedo_color
					wood_surfaces[surface.resource_name] = timber
				mesh.surface_set_material(index,wood_surfaces[surface.resource_name])
			var applied := mesh.surface_get_material(index) as StandardMaterial3D
			if applied:
				mesh.surface_set_material(index,Finish.environment_finish(applied))
		catalog[key] = mesh
		asset.free()
	return catalog[key]

func model(key: String,p: Vector3,yaw: float,stretch := Vector3.ONE) -> void:
	var cell := Vector2i(floori(p.x/PROP_CELL),floori(p.z/PROP_CELL))
	if not prop_cells.has(cell):
		prop_cells[cell] = []
	var origin := Vector3(cell.x*PROP_CELL,0,cell.y*PROP_CELL)
	var transform_in_cell := Transform3D(Basis.from_scale(stretch).rotated(Vector3.UP,yaw),p-origin)
	prop_cells[cell].append([model_mesh(key),transform_in_cell])

func build_prop_cells() -> void:
	for cell: Vector2i in prop_cells:
		var tools := {}
		for entry: Array in prop_cells[cell]:
			var source: Mesh = entry[0]
			for i in source.get_surface_count():
				var mat := source.surface_get_material(i)
				var key: String = mat.resource_name
				if not tools.has(key):
					var surface := SurfaceTool.new()
					surface.begin(Mesh.PRIMITIVE_TRIANGLES)
					surface.set_material(mat)
					tools[key] = surface
				var surface: SurfaceTool = tools[key]
				surface.append_from(source,i,entry[1])
		var mesh := ArrayMesh.new()
		for surface: SurfaceTool in tools.values():
			surface.commit(mesh)
		var instance := MeshInstance3D.new()
		instance.name = "Static props %d %d" % [cell.x,cell.y]
		instance.position = Vector3(cell.x*PROP_CELL,0,cell.y*PROP_CELL)
		instance.mesh = mesh
		add_child(instance)
	prop_cells.clear()

func item(key: String,p: Vector3,yaw: float,dimensions: Vector3) -> void:
	if key=="lamp":
		day_night_lamp_points.append(p+Vector3(0,3.55,0))
	model(key,p,yaw)
	if hood_open and (key.begins_with("cabin") or key=="market"):
		map_footprint(p,dimensions,yaw)
	collision_box(key.capitalize()+" collider",p+Vector3.UP*dimensions.y*.5,dimensions,yaw)

func collision_box(label: String,p: Vector3,dimensions: Vector3,yaw := 0.0) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = p
	body.rotation.y = yaw
	add_child(body)
	shape(body,Vector3.ZERO,dimensions)

func shape(body: StaticBody3D,p: Vector3,dimensions: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dimensions
	collider.shape = box
	collider.position = p
	body.add_child(collider)

func pad(label: String,center: Vector2,dimensions: Vector2,height: float,mat: Material) -> void:
	var corner := dimensions*.5
	if hood_open and mat in [palette.road,palette.service,palette.concrete]:
		landmark("paving",PackedVector2Array([center-corner,center+Vector2(corner.x,-corner.y),center+corner,center+Vector2(-corner.x,corner.y)]))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	quad(tool,center-corner,center+Vector2(corner.x,-corner.y),center+corner,
		center+Vector2(-corner.x,corner.y),height)
	if mat==palette.concrete and is_instance_valid(map_detail):
		detail_quad(center-corner,center+Vector2(corner.x,-corner.y),
			center+Vector2(-corner.x,corner.y),center+corner,height,1)
	add_surface(label,tool,mat)

func strip(label: String,points: PackedVector2Array,width: float,height: float,mat: Material) -> void:
	if mat==palette.path and not label.begins_with("Gravel"):
		walking_strips.append(points)
	if hood_open and (mat==palette.road or mat==palette.service or mat==palette.path):
		map_features.append({"kind":"roads" if mat==palette.road or mat==palette.service else "paths","points":points,"width":width})
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tangent := (points[1]-points[0]).normalized()
	var normal := Vector2(-tangent.y,tangent.x)*width*.5
	var left := points[0]+normal
	var right := points[0]-normal
	for i in range(1,points.size()):
		var previous := (points[i]-points[i-1]).normalized()
		var next := (points[mini(i+1,points.size()-1)]-points[i]).normalized() if i+1<points.size() else previous
		tangent = (previous+next).normalized()
		normal = Vector2(-tangent.y,tangent.x)*width*.5/maxf(tangent.dot(previous),.60)
		var new_left := points[i]+normal
		var new_right := points[i]-normal
		quad(tool,left,right,new_right,new_left,height)
		if is_instance_valid(map_detail) and mat in [palette.path,palette.road,palette.service]:
			detail_quad(left,right,new_left,new_right,height,0 if mat==palette.path else 2)
		left = new_left
		right = new_right
	add_surface(label,tool,mat)

func detail_quad(a: Vector2,b: Vector2,c: Vector2,d: Vector2,h: float,mode: int) -> void:
	map_detail.record_quad(to_global(Vector3(a.x,h,a.y)),to_global(Vector3(b.x,h,b.y)),
		to_global(Vector3(c.x,h,c.y)),to_global(Vector3(d.x,h,d.y)),mode,9)

func cornered(points: Array) -> PackedVector2Array:
	var result := PackedVector2Array([points[0]])
	for i in range(1,points.size()-1):
		result.append(points[i].lerp(points[i-1],.21))
		result.append(points[i].lerp(points[i+1],.21))
	result.append(points.back())
	return result

func quad(tool: SurfaceTool,a: Vector2,b: Vector2,c: Vector2,d: Vector2,y: float) -> void:
	for p in [a,b,c,a,c,d]:
		tool.set_normal(Vector3.UP)
		tool.set_uv(p)
		tool.add_vertex(Vector3(p.x,y,p.y))

func add_surface(label: String,tool: SurfaceTool,mat: Material) -> void:
	var exterior: Material=mat
	if embedded_in_island and mat is StandardMaterial3D:
		if mat in [palette.road,palette.service]:
			exterior=WeatherGround.porch_material(mat,1.)
		elif mat in [palette.grass,palette.path,palette.gravel,palette.concrete,palette.shoulder]:
			exterior=WeatherGround.porch_material(mat,.29 if mat==palette.grass else .68)
	tool.set_material(exterior)
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = tool.commit()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

func text_sign(copy: String,p: Vector3,yaw: float,ratio: float,color: Color) -> void:
	var label := Label3D.new()
	label.name = "Painted lettering"
	label.text = copy
	label.font_size = 30
	label.outline_size = 0
	label.modulate = color
	label.pixel_size = ratio
	label.position = p
	label.rotation.y = yaw
	label.shaded = true
	label.double_sided = false
	add_child(label)

func light_set() -> DirectionalLight3D:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	var atmosphere := ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("#568ac0") if hood_open else Color("#587e9d")
	atmosphere.sky_horizon_color = Color("#85b9e6") if hood_open else Color("#bac9c6")
	atmosphere.ground_horizon_color = Color("#91bae0") if hood_open else Color("#bac9c6")
	atmosphere.ground_bottom_color = Color("#71836b")
	atmosphere.sun_angle_max = 0.0
	atmosphere.sky_curve = .28 if hood_open else .125
	var sky := Sky.new()
	sky.sky_material = atmosphere
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d8e9f4")
	environment.ambient_light_energy = .48 if hood_open else .37
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = .82
	environment.tonemap_white = 1.32
	environment.fog_enabled = true
	environment.fog_sky_affect = .16 if hood_open else 1.0
	environment.fog_light_color = Color("#a6bdcc") if hood_open else Color("#b0c4c0")
	environment.fog_density = .0028 if hood_open else .007
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52,-153,0) if hood_open else Vector3(-51,-134,0)
	sun.light_energy = .55 if hood_open else .63
	sun.light_color = Color("#ffe4b9")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 36
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.65
	sun.shadow_normal_bias = 1.6
	sun.shadow_bias = .11
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20,75,0)
	fill.light_energy = .13
	fill.light_color = Color("#c2e0fc")
	add_child(fill)
	return sun

