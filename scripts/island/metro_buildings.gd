extends "res://scripts/island/urban_landscape.gd"

const PlaceLanguage := preload("res://scripts/island/place_language.gd")

enum District { CIVIC, FINANCIAL, MARKET, RAIL, HILLS, OCEAN, MARINA, CANAL, LIDO, SERVICE }

const METRO_STONE := Color("#d0c3ad")
const METRO_LIGHT := Color("#ddd6c9")
const METRO_DEEP := Color("#414a51")
const METRO_ROOF := Color("#858684")
const METRO_PAVERS := Color("#aa9c8b")
const METRO_LEAF := Color("#6a874a")
const METRO_GLASS := Color("#366985")
const METRO_BRONZE := Color("#b89056")
const METRO_WALLS := [
	Color("#c7b7a3"),Color("#82949e"),Color("#bc8d72"),Color("#a69584"),Color("#d2b88b"),
	Color("#b9c9c7"),Color("#bcac9a"),Color("#b77663"),Color("#d4ba91"),Color("#a5a9a7"),
]
const WINDOW_GLASS := [
	Color("#596b61"),Color("#62595a"),Color("#356a7d"),Color("#567b68"),
	Color("#36686d"),Color("#6f7a68"),Color("#4c6471"),Color("#63796c")
]
const WINDOW_TRIM := [
	Color("#807761"),Color("#6d4e43"),Color("#4a5e62"),Color("#496855"),
	Color("#877865"),Color("#565047"),Color("#53585b"),Color("#7e5d43")
]
const WINDOW_CELL_BASE := [
	Vector2(2.42,3.22),Vector2(2.40,3.30),Vector2(4.44,3.30),Vector2(2.82,3.16),
	Vector2(3.43,3.24),Vector2(3.07,3.39),Vector2(3.12,2.88),Vector2(2.55,3.19)
]
const WINDOW_RESERVE := [
	Vector2(.28,.29),Vector2(.42,.34),Vector2(.52,.38),Vector2(.33,.31),
	Vector2(.43,.33),Vector2(.37,.32),Vector2(.38,.47),Vector2(.36,.34)
]
const TOWER_WALLS := [
	Color("#baab8a"),Color("#788b90"),Color("#a9684e"),Color("#96a0a2"),Color("#728075"),
	Color("#aa957e"),Color("#889b96"),Color("#737c88"),Color("#bf9976"),Color("#98a09f")
]
var facade_audit := false
var facade_records: Array[Dictionary] = []
const SHOP_GROUPS := [
	["BANCA DELLE MAREE","LIBRERIA ORIZZONTE","CAFFÈ CENTRALE","TEATRO ASTRA","EMPORIO CIVICO","OTTICA LUNA",
	 "CASA DEL TÈ","SALA MOSTRE","BOTTEGA CORNICE","FORNO VECCHIO","FOTO MAREA","CARTOLERIA"],
	["ATLAS HOTEL","VETRO & CO.","PICCOLA GALLERIA","RIVA LOUNGE","BISTROT NORD","MERCURIO",
	 "TRAMONTO SUSHI","WEST CLUB","FONDAZIONE LUCE","CASA DEL DESIGN","MERCATO EXPRESS","ATELIER 74"],
	["PANE E SALE","FRESCO MERCATO","DISCHI ONDA","FARMACIA DEL PORTO","FIORI DEL LIDO","PASTIFICIO",
	 "SARTORIA NORD","FRUTTA FRESCA","PESCHERIA STELLA","SPEZIE DEL MOLO","CAFFÈ GIRO","OFFICINA ELETTRICA"],
	["STAZIONE PACIFIC","EDICOLA BINARIO","VALIGIE & VIAGGI","CAFFÈ TERMINAL","TAVOLA CALDA","BIGLIETTI",
	 "BAR CENTRALE","LAVASECCO","VIA FIORI","GIRO IN BICI","NOLEGGIO COSTA","CAFFÈ DEL BINARIO"],
	["CAFFÈ DEL BELVEDERE","OFFICINA VERDE","FORNO COLLINARE","BOTTEGA DI QUARTIERE","FARMACIA ALTA","DUE PALME",
	 "LIBRI IN COLLINA","FIDEL BARBIERE","EMPORIO PINI","LAVANDERIA","CICLI SALITA","PANINI 56"],
	["OCEAN DINER","HOTEL CORALLO","GELATI RIVA","SUN SURF","CAFFÈ DELLE PALME","LIBRI AL SOLE",
	 "OCEAN SODA","OASIS MOTEL","CASA AZZURRA","EMPORIO CORAL","MARE E SALE","COSTA RECORDS"],
	["MARINA CLUB","PESCA & VELE","RIVA SPORT","BANCHINA BLU","RISTORANTE DEL MOLO","VELERIA",
	 "PISCINE COSTA","FARO YACHT","SALONE RIVA","PANE SUL MARE","DOCKS ART","TAVOLA ORIENTE"],
	["CINEMA RIVA","PIZZERIA DEL CANALE","GALLERIA 12","OFFICINA CICLI","TEATRO STUDIO","MERCATO SUD",
	 "STRUMENTI ONDA","FONOTECA","COSTA POST","SET E SCENE","PASTICCERIA ROSA","CASA DEL SUONO"],
	["CHIOSCO DEL FARO","LIDO AURORA","CAFFÈ DELLE DUNE","EMPORIO SPIAGGIA","MARE LENTO","GELATI RADAR",
	 "SCUOLA DI VELA","ACQUA E COCCO","FOTO LIDO","MANGO BAR","SOLE SNACK","NOLEGGIO TAVOLE"],
	["RICAMBI","OFFICINA LAGO","DEPOSITO 24","VETRERIA","MAGAZZINO 16","PORT SERVICE",
	 "GOMME PACIFIC","LEGNO INDUSTRIA","STUDIO COSTUMI","AUTO ELETTRICA","SERVIZI DEL MOLO","LAB MOTORI"],
]
const RETAIL_COLORS := [
	Color("#924f46"),Color("#356c6a"),Color("#b48b52"),Color("#48617b"),Color("#ece3d6"),Color("#725b75"),
	Color("#75928b"),Color("#a86044"),Color("#98985e"),Color("#507b8b"),Color("#b98385"),Color("#ac884f"),
]

var metro_rng := RandomNumberGenerator.new()
var elevation_meshes := {}
var metro_roads: Array[PackedVector2Array] = []
var service_rooms: Array[Dictionary] = []
var shopfronts: Array[Dictionary] = []
var tower_inventory: Array[Dictionary] = []
var street_groups: Array[Dictionary] = []
var scene_sectors := {}
var architecture_sites: Array[Dictionary] = []
var roof_cache := {}
var contact_aprons59:Dictionary={}
var contact_faces59:=0
var contact_buildings59:=0
func assemble() -> void:
	facade_audit = "--facade-audit" in OS.get_cmdline_user_args()
	await super.assemble()
	await complete_blocks()
	flush()
	await flush_metro_sectors()
	flush_contact_aprons59()

func flush_metro_sectors() -> void:
	for sector: Vector2i in scene_sectors:
		await world_slice()
		var anchor := Node3D.new()
		anchor.name = "Scenery_%s_%s" % [sector.x,sector.y]
		anchor.position = Vector3(sector.x*144,0,sector.y*144)
		add_child(anchor,true)
		for key: Array in scene_sectors[sector]:
			var instances: Array = scene_sectors[sector][key]
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.use_colors = key[2]
			batch.use_custom_data = key[2]
			batch.mesh = key[0]
			batch.instance_count = instances.size()
			for i in instances.size():
				var item: Array = instances[i]
				var pose: Transform3D = item[0]
				pose.origin -= anchor.position
				batch.set_instance_transform(i,pose)
				if key[2]:
					batch.set_instance_color(i,item[1])
					batch.set_instance_custom_data(i,Color(float(item[2])/float(Finish.GLAZING),1.0 if item[1]==Color("#ffebaf") else 0.0,0))
			var display := MultiMeshInstance3D.new()
			display.multimesh = batch
			if key[2]:
				display.material_override = scenery_finish(Finish.PAINT,Color.WHITE,true)
			if not key[1]:
				display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if key[3]>0.0:
				display.visibility_range_end = key[3]
				display.visibility_range_end_margin = 0.0 if key[3]==pine_lod_distance() or key[0]==palm_canopy_near else 15.0
			if key[4]>0.0:
				display.visibility_range_begin = key[4]
			anchor.add_child(display)
	scene_sectors.clear()

func complete_blocks() -> void:
	pass

func batch_scenery(mesh: Mesh,pose: Transform3D,color: Color,casts: bool,tinted: bool,range_end: float,finish := Finish.PAINT,range_begin := 0.0) -> void:
	var sector := Vector2i(floori(pose.origin.x/144),floori(pose.origin.z/144))
	var key := [mesh,casts,tinted,range_end,range_begin]
	if not scene_sectors.has(sector):
		scene_sectors[sector] = {}
	var sector_batches: Dictionary = scene_sectors[sector]
	if not sector_batches.has(key):
		sector_batches[key] = []
	sector_batches[key].append([pose,color,finish])

func piece(mesh: Mesh,point: Vector3,dimensions: Vector3,color: Color,basis := Basis.IDENTITY) -> void:
	var pose := Transform3D(basis.scaled_local(dimensions),point)
	var finish := Finish.GLAZING if color in WINDOW_GLASS else material_finish(mesh,color)
	if mesh is ArrayMesh and mesh in crowns:
		batch_scenery(mesh,pose,color,casts_shadow(dimensions),true,pine_lod_distance(),finish)
		batch_scenery(distant_crown,pose,color,false,true,0.0,finish,pine_lod_distance())
		return
	if mesh==palm_canopy_near:
		var switch58:=minf(108.,maxf(71.,dimensions.x*84.)) if lean_rendering else 151.
		batch_scenery(mesh,pose,color,casts_shadow(dimensions),true,switch58,finish)
		batch_scenery(palm_canopy,pose,color,false,true,0.,finish,switch58)
		return
	var largest := dimensions[dimensions.max_axis_index()]
	if mesh==palm_canopy or mesh==palm_trunk:
		largest *= 4.5
	var range_end := 375.0 if color==Color("#ffebaf") else (104.0 if largest<1.4 else (207.0 if largest<4.2 else 0.0))
	batch_scenery(mesh,pose,color,casts_shadow(dimensions),true,range_end,finish)

func pine_lod_distance() -> float:
	return 135.0 if lean_rendering else 187.0

func lettering(text: String,p: Vector3,height: float,color := WHITE,yaw := 0.0) -> void:
	super.lettering(text,p,height,color,yaw)
	var label: Label3D = get_child(-1)
	label.visibility_range_end = clampf(height*240,44.0,170.0)

# Bulky roofs and walls use a handful of instanceable shapes. Shaders put
# facade detail in world-scale metres without a mesh per window.
func profile(shape: int) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	match shape:
		0:
			polygon = PackedVector2Array([Vector2(-.462,-.5),Vector2(.462,-.5),Vector2(.5,-.462),Vector2(.5,.462),
				Vector2(.462,.5),Vector2(-.462,.5),Vector2(-.5,.462),Vector2(-.5,-.462)])
		1:
			polygon = PackedVector2Array([Vector2(-.5,-.33),Vector2(-.35,-.5),Vector2(.37,-.5),Vector2(.5,-.36),Vector2(.5,.36),Vector2(.34,.5),Vector2(-.38,.5),Vector2(-.5,.36)])
		2:
			for i in 12:
				polygon.append(Vector2.from_angle(PI/12+i*TAU/12)*.5)
		3:
			polygon = PackedVector2Array([Vector2(-.5,-.44),Vector2(.47,-.5),Vector2(.5,.14),Vector2(.12,.50),Vector2(-.40,.42),Vector2(-.50,.12)])
		4:
			polygon = PackedVector2Array([Vector2(-.5,-.5),Vector2(.43,-.5),Vector2(.5,.08),Vector2(.29,.50),Vector2(-.5,.45)])
		6:
			polygon = PackedVector2Array([Vector2(-.5,-.4),Vector2(-.36,-.5),Vector2(.32,-.5),Vector2(.5,-.32),Vector2(.5,.31),Vector2(.38,.5),Vector2(-.47,.5),Vector2(-.5,.32)])
		7:
			for i in 20:
				var a:=float(i)*TAU/20.
				# Superellipse: long straight shoulders and round corners.
				polygon.append(Vector2(signf(cos(a))*pow(absf(cos(a)),.63),signf(sin(a))*pow(absf(sin(a)),.63))*.5)
		8:
			polygon=PackedVector2Array([Vector2(-.5,-.49),Vector2(.34,-.5),Vector2(.5,.31),Vector2(.39,.5),Vector2(-.36,.42),Vector2(-.46,.21)])
		_:
			polygon = PackedVector2Array([Vector2(-.5,-.5),Vector2(.46,-.5),Vector2(.50,.22),Vector2(.12,.22),Vector2(.12,.50),Vector2(-.50,.5)])
	return polygon

func elevation(shape: int, style: int, palette: int, finish_wall := Color.TRANSPARENT, opening := 0, structure := 0) -> Mesh:
	var key := [shape,style,palette,finish_wall,opening,structure]
	if elevation_meshes.has(key):
		return elevation_meshes[key]
	var outline := profile(shape)
	var wall_color: Color = METRO_WALLS[palette] if finish_wall.a<.01 else finish_wall
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/island_building.gdshader")
	material.set_shader_parameter("finish_library",FINISH_LIBRARY)
	material.set_shader_parameter("wall",wall_color)
	material.set_shader_parameter("exterior_materials",EXTERIOR_MATERIALS)
	var glass_tint: Color=WINDOW_GLASS[opening].lerp(wall_color.darkened(.46),.12+.043*style)
	if palette in [District.FINANCIAL,District.CIVIC,District.MARINA,District.OCEAN]:
		glass_tint = glass_tint.lerp(Color("#3187aa"),.31 if opening in [1,2,4] else .15)
	material.set_shader_parameter("glass",glass_tint)
	material.set_shader_parameter("frame_color",WINDOW_TRIM[opening].lerp(wall_color,.17))
	material.set_shader_parameter("pattern",style/4.0)
	material.set_shader_parameter("opening",opening)
	material.set_shader_parameter("structure",structure)
	material.set_shader_parameter("masonry",opening in [0,3,5,7] or palette in [District.CANAL,District.SERVICE])
	material.set_shader_parameter("finish_detail",SCENERY_DETAIL)
	material.set_shader_parameter("lite",lean_rendering)
	var mesh := ArrayMesh.new()
	var walls := SurfaceTool.new()
	walls.begin(Mesh.PRIMITIVE_TRIANGLES)
	walls.set_material(material)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i+1)%outline.size()]
		var offset := b-a
		var outward := Vector3(offset.y,0,-offset.x).normalized()
		for coord in [Vector2(0,0),Vector2(0,1),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(1,0)]:
			walls.set_normal(outward)
			walls.set_uv(coord)
			walls.set_uv2(offset)
			var corner := a.lerp(b,coord.x)
			walls.add_vertex(Vector3(corner.x,coord.y,corner.y))
	walls.commit(mesh)
	var roof := SurfaceTool.new()
	roof.begin(Mesh.PRIMITIVE_TRIANGLES)
	var roof_material := mat(wall_color.lerp(METRO_ROOF,.63))
	roof_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	roof.set_material(roof_material)
	for i in Geometry2D.triangulate_polygon(outline):
		var p := outline[i]
		roof.set_normal(Vector3.UP)
		roof.add_vertex(Vector3(p.x,1.0,p.y))
	roof.commit(mesh)
	elevation_meshes[key] = mesh
	return mesh

func building_volume(p: Vector3,dims: Vector3,yaw: float,shape: int, style: int,district: int,finish_wall := Color.TRANSPARENT, opening := 0, structure := 0) -> void:
	var mesh := elevation(shape,style,district,finish_wall,opening,structure)
	var pose := Transform3D(Basis(Vector3.UP,yaw).scaled_local(dims),p)
	batch_scenery(mesh,pose,Color.WHITE,not lean_rendering,false,0.0)
	if facade_audit:
		facade_records.append({"position":p,"size":dims,"yaw":yaw,"shape":shape,"opening":opening,"structure":structure,
			"style":style,"tone":finish_wall,"material":mesh.surface_get_material(0)})

func shop_name(district: int,index: int) -> String:
	var names: Array = SHOP_GROUPS[district]
	return names[index%names.size()]

enum BuildingFamily { ARCADE, DECO, OFFICE, ROW, TERRACE, HARBOR, DEPOT, PORCH }
const FAMILY_NAMES := ["Portico civico","Palazzo déco","Uffici a terrazze","Case di bottega","Terrazze sul mare","Case del canale","Officina a falde","Case con veranda"]
const FAMILY_PALETTES := [
	[Color("#c1a477"),Color("#9a5141"),Color("#aeac87"),Color("#918d7b")],
	[Color("#bd8958"),Color("#d0b78e"),Color("#a38679"),Color("#a58891")],
	[Color("#63848e"),Color("#7d8992"),Color("#929874"),Color("#556e7a")],
	[Color("#a65442"),Color("#b88153"),Color("#c3a45e"),Color("#6f896d")],
	[Color("#dcc99d"),Color("#75a1a1"),Color("#bd7b62"),Color("#9aaf89")],
	[Color("#965b47"),Color("#aa734e"),Color("#8a776a"),Color("#60837d")],
	[Color("#8c8580"),Color("#9a7a5e"),Color("#818787"),Color("#87948b")],
	[Color("#c49f79"),Color("#96a28b"),Color("#b99586"),Color("#d4ba91")],
]
const DISTRICT_FAMILIES := [
	[BuildingFamily.ARCADE,BuildingFamily.DECO,BuildingFamily.ARCADE,BuildingFamily.ROW],
	[BuildingFamily.OFFICE,BuildingFamily.DECO,BuildingFamily.OFFICE,BuildingFamily.ARCADE],
	[BuildingFamily.ROW,BuildingFamily.ROW,BuildingFamily.HARBOR,BuildingFamily.ARCADE],
	[BuildingFamily.DEPOT,BuildingFamily.HARBOR,BuildingFamily.DEPOT,BuildingFamily.ROW],
	[BuildingFamily.PORCH,BuildingFamily.ROW,BuildingFamily.PORCH,BuildingFamily.HARBOR],
	[BuildingFamily.TERRACE,BuildingFamily.TERRACE,BuildingFamily.OFFICE,BuildingFamily.PORCH],
	[BuildingFamily.TERRACE,BuildingFamily.HARBOR,BuildingFamily.TERRACE,BuildingFamily.ROW],
	[BuildingFamily.HARBOR,BuildingFamily.ROW,BuildingFamily.HARBOR,BuildingFamily.DECO],
	[BuildingFamily.PORCH,BuildingFamily.TERRACE,BuildingFamily.PORCH,BuildingFamily.ROW],
	[BuildingFamily.DEPOT,BuildingFamily.DEPOT,BuildingFamily.HARBOR,BuildingFamily.ROW],
]

func subdivision_front(p: Vector3,dims: Vector2,yaw: float,mode: int,index: int) -> void:
	# Keep the layout's existing random sequence independent of architecture.
	zone_rng.randi_range(0,SHOP_COLORS.size()-1)
	var old_height := 3.35+zone_rng.randf_range(.15,3.8)
	if mode==1:
		old_height+=zone_rng.randf_range(4.3,16)
	elif mode==2:
		old_height+=zone_rng.randf_range(1.5,9.0)
	elif mode==3:
		zone_rng.randf()
	var district: int=[District.HILLS,District.MARKET,District.MARINA,District.HILLS,District.SERVICE][clampi(mode,0,4)]
	var seed_value := posmod(index*31+roundi(p.x*.89+p.z*1.63),1021)
	var levels := maxi(1,roundi(old_height/3.3))
	if mode==4:
		levels=2
	street_building(p,dims,levels,yaw,district,seed_value,0 if mode in [0,3,4] else maxi(2,floori(dims.x/6.4)))
	built_fronts+=1

func site_language(p: Vector3,district: int,style: int) -> int:
	var position_signature := floori(p.x*.383)^floori(p.z*.607)
	var choices: Array=DISTRICT_FAMILIES[district]
	var place := PlaceLanguage.kind(district,Vector2(p.x,p.z))
	match place:
		PlaceLanguage.Place.TERRACED_SHORE:
			choices=[BuildingFamily.TERRACE,BuildingFamily.DECO,BuildingFamily.ARCADE,BuildingFamily.PORCH]
		PlaceLanguage.Place.MARINA_WORKS:
			choices=[BuildingFamily.HARBOR,BuildingFamily.DEPOT,BuildingFamily.ROW,BuildingFamily.HARBOR]
		PlaceLanguage.Place.OCEAN_AVENUE:
			choices=[BuildingFamily.ARCADE,BuildingFamily.DECO,BuildingFamily.OFFICE,BuildingFamily.TERRACE]
		PlaceLanguage.Place.MARINA_HOMES:
			choices=[BuildingFamily.ROW,BuildingFamily.PORCH,BuildingFamily.ROW,BuildingFamily.TERRACE]
	return choices[posmod(position_signature+style,choices.size())]

func facade_pigment(tone: Color,district: int,material_style: int) -> Color:
	var shades: Array[Color]
	var blend := .26
	match district:
		District.MARINA, District.OCEAN:
			shades = [Color("#f4dfc4"),Color("#e78c79"),Color("#a8d7ce"),Color("#ebc48b")]
			blend = .58
		District.FINANCIAL, District.CIVIC:
			shades = [Color("#d3ded7"),Color("#e8d8c6"),Color("#c1cbd9"),Color("#f0d7b6")]
			blend = .47
		District.MARKET, District.HILLS:
			shades = [Color("#dbaa83"),Color("#edd7ab"),Color("#cb826c"),Color("#bdc899")]
		District.LIDO:
			shades = [Color("#ebd8b8"),Color("#d8e2d3"),Color("#e4a998"),Color("#d5c7b1")]
		District.SERVICE, District.RAIL:
			shades = [Color("#919b9e"),Color("#ae725a"),Color("#c2b297"),Color("#84919f")]
		_:
			shades = [Color("#c8b095"),Color("#dda989"),Color("#a8b7ab"),Color("#c7c1ad")]
	return tone.lerp(shades[posmod(material_style,shades.size())],blend)

func street_building(p: Vector3,dims: Vector2,floors: int,yaw: float,district: int,style: int,shops: int) -> void:
	var family := site_language(p,district,style)
	var choices: Array=FAMILY_PALETTES[family]
	var pigment := posmod(style+floori(p.x*.27+p.z*.10),choices.size())
	for i in range(architecture_sites.size()-1,maxi(-1,architecture_sites.size()-25),-1):
		var last: Dictionary=architecture_sites[i]
		var point: Vector3=last.position
		if last.family==family and p.distance_squared_to(point)<37.0*37.0 and last.get("pigment",-1)==pigment:
			pigment=posmod(pigment+1,choices.size())
	var tone: Color=choices[pigment]
	var place := PlaceLanguage.kind(district,Vector2(p.x,p.z))
	var signature := posmod(style+roundi(p.x*.174+p.z*.391),41)
	if place!=PlaceLanguage.Place.NORMAL:
		var tint: Color=PlaceLanguage.COLORS[place]
		tone=tone.lerp(tint,.21 if place==PlaceLanguage.Place.MARINA_WORKS else .145)
	tone = facade_pigment(tone,district,style+pigment)
	floors=PlaceLanguage.stories(place,floors,signature)
	shops=PlaceLanguage.effective_shops(place,shops,signature)
	var accent: Color=RETAIL_COLORS[posmod(style+district*3,RETAIL_COLORS.size())]
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	var w := dims.x
	var d := dims.y
	var h := 3.72+maxf(0,floors-1)*3.21
	var margin := .0
	# Compute the foundation from the four actual parcel corners. Never leave a
	# sidewalk-facing floating plinth where the terrain starts sloping away.
	for dx in [-.46,.46]:
		for dz in [-.46,.46]:
			var corner := t*Vector3(w*dx,0,d*dz)
			margin=maxf(margin,p.y-ground(Vector2(corner.x,corner.z)))
	var depth_foundation := clampf(margin+.26,.33,2.4)
	box(t*Vector3(0,-depth_foundation*.48,0),Vector3(w+.19,depth_foundation,d+.15),tone.darkened(.24),false,yaw)
	var lobby := 3.65
	var front := d*.5
	var anchor := front
	match family:
		BuildingFamily.ARCADE:
			lobby=4.25
			h=maxf(h+.9,7.30)
			anchor=front-1.10
			base_volume(t,w,d,lobby,1.10,tone)
			bulk(t,Vector3(0,lobby,0),Vector3(w,h-lobby,d),0,2,district,tone,0)
			arcade_front(t,w,front,lobby,tone,accent,maxi(3,roundi(w/4.15)))
			box(t*Vector3(0,h+.24,0),Vector3(w+.22,.47,d+.25),tone.lightened(.18),false,yaw)
		BuildingFamily.DECO:
			h=maxf(h+1.25,8.35)
			base_volume(t,w,d,lobby,.0,tone)
			var pedestal := minf(7.5,h-lobby-1.45)
			bulk(t,Vector3(0,lobby,0),Vector3(w*.97,pedestal,d*.97),1,0,district,tone,1,1)
			bulk(t,Vector3(-w*.03,lobby+pedestal,-.18),Vector3(w*.71,h-lobby-pedestal,d*.72),1,3,district,tone,1)
			for offset in [-.458,.458]:
				box(t*Vector3(offset*w,lobby+pedestal*.48,front*.955),Vector3(.27,pedestal+.20,.25),tone.lightened(.25),false,yaw)
			box(t*Vector3(0,lobby+pedestal+.08,0),Vector3(w*.99,.28,d*.99),tone.lightened(.21),false,yaw)
			box(t*Vector3(-w*.03,h+.73,-.18),Vector3(w*.38,1.40,d*.52),tone.darkened(.08),false,yaw)
			box(t*Vector3(-w*.03,h+1.44,-.18),Vector3(w*.42,.13,d*.55),METRO_LIGHT,false,yaw)
		BuildingFamily.OFFICE:
			h=maxf(h+1.55,9.5)
			anchor=front-.64
			base_volume(t,w,d,lobby,.64,tone.darkened(.19))
			var lower := (h-lobby)*.63
			bulk(t,Vector3(0,lobby,-.08),Vector3(w*.97,lower,d*.94),0,4,District.FINANCIAL,tone,2,2)
			bulk(t,Vector3(w*.08,lobby+lower,-d*.13),Vector3(w*.70,h-lobby-lower,d*.66),1,1,District.FINANCIAL,tone,2)
			var ledge:=lobby+lower+.06
			box(t*Vector3(0,ledge,0),Vector3(w*.99,.25,d*.96),tone.lightened(.24),false,yaw)
			box(t*Vector3(-w*.15,ledge+.29,front*.74),Vector3(w*.44,.39,.78),METRO_LEAF,false,yaw)
			lobby_dressing(t,w,anchor,style,tone)
		BuildingFamily.ROW:
			var n:=3 if w>=17.0 else 2
			var module:=w/float(n)
			base_volume(t,w,d,lobby,0.0,tone)
			for bay in n:
				var seed_value:=posmod(style*17+bay*71,37)
				var x: float=(bay+.5)*module-w*.5
				var breadth:=module-.11
				var dz:=d*(.92+.024*float(seed_value%3))
				var z:=front-dz*.5
				var house_h:=maxf(3.65,h+float(seed_value%4-2)*1.13)
				var trim: Color=choices[(bay+style)%choices.size()]
				box(t*Vector3(x,lobby*.50,front+.037),Vector3(breadth,lobby,.075),trim,false,yaw)
				if house_h>lobby+.20:
					bulk(t,Vector3(x,lobby,z),Vector3(breadth,house_h-lobby,dz),0,seed_value%5,
						[District.MARKET,District.CIVIC,District.CANAL][seed_value%3],trim,[3,7,5][seed_value%3])
				var roof_frame:=t.translated_local(Vector3(x,0,z))
				gabled_roof(roof_frame,house_h,breadth,dz,clampf(breadth*.16,1.0,2.05),trim.darkened(.30),seed_value%2==0)
				if seed_value%2==0:
					box(roof_frame*Vector3(-breadth*.29,house_h+1.0,-dz*.16),Vector3(.62,2.0,.68),trim.darkened(.36),false,yaw)
		BuildingFamily.TERRACE:
			h=maxf(h,7.10)
			base_volume(t,w,d,lobby,.05,tone)
			var upper_depth:=d*.83
			var c_z:=-d*.06
			var levels:=maxi(1,floori((h-lobby)/3.13))
			var rise:=(h-lobby)/levels
			for floor_index in levels:
				var shift:=float(floor_index)/maxi(1,levels-1)
				var tw:=w*(.96-shift*.19)
				var td:=upper_depth*(1.-shift*.19)
				var z:=c_z-shift*d*.055
				var y:=lobby+rise*floor_index
				bulk(t,Vector3(w*.035*shift,y,z),Vector3(tw,rise,td),0,(style+1)%5,district,tone,4,2)
				if floor_index<2 or not lean_rendering:
					terrace_guard(t,Vector3(w*.035*shift,y+.10,z+td*.5),tw*.85,float(floor_index),tone)
			box(t*Vector3(0,h+.32,-d*.13),Vector3(w*.42,.45,d*.31),tone.lightened(.22),false,yaw)
		BuildingFamily.HARBOR:
			h=maxf(h*.82,7.0)
			base_volume(t,w,d,lobby,.0,tone)
			bulk(t,Vector3(0,lobby,0),Vector3(w,h-lobby,d),0,0,District.CANAL,tone,5)
			gabled_roof(t,h,w,d,clampf(d*.15,1.46,2.95),tone.darkened(.35),false)
			for side in [-1,1]:
				box(t*Vector3(w*.477*side,h*.5,front+.044),Vector3(.26,h,.22),tone.darkened(.17),false,yaw)
			var loft_y:=h+.67
			box(t*Vector3(0,loft_y,front+.105),Vector3(w*.245,.95,.20),tone.darkened(.32),false,yaw)
			box(t*Vector3(0,loft_y,front+.214),Vector3(w*.204,.72,.071),METRO_GLASS.darkened(.31),false,yaw)
		BuildingFamily.DEPOT:
			h=clampf(h*.77,4.82,7.75)
			base_volume(t,w,d,h,.0,tone)
			var count:=3 if w>20.0 else 2
			for index in count:
				var bay_w:=w/count
				var x:=(index+.5)*bay_w-w*.5
				sawtooth_roof(t.translated_local(Vector3(x,0,0)),h,bay_w,d,1.37+fmod(style,4.)*.23,tone)
			service_front(t,w,front,h,style,tone,accent)
		BuildingFamily.PORCH:
			h=clampf(h*.89,3.55,8.25)
			base_volume(t,w,d,h,.0,tone)
			gabled_roof(t,h,w,d,clampf(d*.17,1.6,2.9),tone.darkened(.37),style%3==0)
			if h>4.8:
				for x in [-.29, .29]:
					architect_window(t,Vector3(x*w,h-1.11,front),w*.22,1.19,tone)
			porch_front(t,w,front,style,tone)
	var retail := shops>0 and family not in [BuildingFamily.OFFICE,BuildingFamily.DEPOT,BuildingFamily.PORCH] and (family!=BuildingFamily.TERRACE or style%4==0)
	if retail:
		shop_row(t,w,anchor,shops,district,style,family!=BuildingFamily.ARCADE)
	elif family==BuildingFamily.TERRACE:
		shoreline_entry(t,w,anchor,style,tone)
	elif family not in [BuildingFamily.OFFICE,BuildingFamily.DEPOT,BuildingFamily.PORCH]:
		residential_front(t,w,anchor,style,tone)
	return_facades(t,Vector2(w,d),tone,style,retail)
	attached_rear(t,w,d,h,style,tone,family)
	if district not in [District.HILLS,District.RAIL]:
		contact_apron59(t,Vector2(w,d),1.87 if retail else 1.21)
	architecture_sites.append({"position":p,"district":district,"family":family,"yaw":yaw,
		"front":front,"width":w,"height":h,"retail":retail,"style":style,"pigment":pigment,"place":place})
	record(FAMILY_NAMES[family],&"edificio",p)
	record("Ingressi e retro di " + FAMILY_NAMES[family],&"dettaglio",p)

func base_volume(t: Transform3D,w: float,d: float,h: float,recess: float,tone: Color) -> void:
	box(t*Vector3(0,h*.5,-recess*.5),Vector3(w,h,d-recess),tone,true,t.basis.get_euler().y)

func bulk(t: Transform3D,local: Vector3,dims: Vector3,shape: int,style: int,district: int,finish_wall := Color.TRANSPARENT,opening := 0,structure := 0) -> void:
	if dims.y<.14:
		return
	var yaw:=t.basis.get_euler().y
	building_volume(t*local,dims,yaw,shape,style,district,finish_wall,opening,structure)
	var inset := .88 if shape!=0 else 1.0
	box_collision(t*(local+Vector3.UP*dims.y*.5),Vector3(dims.x*inset,dims.y,dims.z*inset),t.basis)

func gable_volume(saw: bool) -> ArrayMesh:
	if roof_cache.has(saw):
		return roof_cache[saw]
	var peak:=.5 if saw else .0
	var left:=Vector3(-.5,0,.5)
	var ridge:=Vector3(peak,1,.5)
	var right:=Vector3(.5,0,.5)
	var back:=Vector3(0,0,-1.)
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in [left,ridge,right,left+back,right+back,ridge+back,left,left+back,ridge+back,left,ridge+back,ridge,
			right,ridge,ridge+back,right,ridge+back,right+back,left,right+back,left+back,left,right,right+back]:
		st.add_vertex(p)
	st.generate_normals()
	var mesh:=st.commit()
	roof_cache[saw]=mesh
	return mesh

func gabled_roof(t: Transform3D,h: float,w: float,d: float,rise: float,tone: Color,crosswise: bool) -> void:
	var roof:=t*Transform3D(Basis(Vector3.UP,PI*.5 if crosswise else 0.),Vector3.UP*h)
	var width:=d if crosswise else w
	var depth:=w if crosswise else d
	piece(gable_volume(false),roof.origin,Vector3(width+.16,rise,depth+.20),tone,roof.basis)
	for side in [-1,1]:
		var inner:=roof*Vector3(0,rise+.047,0)
		var lower:=roof*Vector3(float(side)*(width*.5+.15),.009,0)
		var along:=inner.direction_to(lower)
		var norm:=roof.basis.z.cross(along)
		if norm.y<0:
			along=-along
			norm=-norm
		piece(cube,(inner+lower)*.5,Vector3(inner.distance_to(lower),.104,depth+.39),tone.darkened(.13),
			Basis(along,norm,roof.basis.z))
		beam(lower-roof.basis.z*depth*.52,lower+roof.basis.z*depth*.52,.085,tone.darkened(.23))

func sawtooth_roof(t: Transform3D,h: float,w: float,d: float,rise: float,tone: Color) -> void:
	var yaw:=t.basis.get_euler().y
	piece(gable_volume(true),t*Vector3(0,h,0),Vector3(w-.04,rise,d),tone.darkened(.31),t.basis)
	var from:=t*Vector3(-w*.5,h+.032,0)
	var to:=t*Vector3(w*.5,h+rise+.032,0)
	var axis:=from.direction_to(to)
	piece(cube,(from+to)*.5,Vector3(from.distance_to(to),.12,d+.28),tone.darkened(.39),
		Basis(axis,t.basis.z.cross(axis),t.basis.z))
	box(t*Vector3(w*.5-.057,h+rise*.58,0),Vector3(.083,rise*.55,d*.89),METRO_GLASS.darkened(.12),false,yaw)

func architect_window(t: Transform3D,center: Vector3,w: float,h: float,color: Color) -> void:
	var yaw:=t.basis.get_euler().y
	piece(ExteriorKit.mesh_for(&"stone_reveal"),t*center,Vector3(w+.16,h+.11,1.0),
		color.lightened(.27),t.basis)
	box(t*(center+Vector3.BACK*.083),Vector3((w+.16)*.80,(h+.11)*.84,.062),METRO_GLASS,false,yaw)
	box(t*(center+Vector3(0,-h*.5,.161)),Vector3(w+.26,.13,.35),color.lightened(.26),false,yaw)

func arcade_front(t: Transform3D,w: float,front: float,h: float,tone: Color,accent: Color,bays: int) -> void:
	var yaw:=t.basis.get_euler().y
	var span:=w/bays
	box(t*Vector3(0,h-.23,front-.43),Vector3(w+.16,.39,1.70),tone.lightened(.19),false,yaw)
	box(t*Vector3(0,.046,front-.45),Vector3(w,.094,1.13),tone.darkened(.04),false,yaw)
	for n in bays+1:
		var x := clampf(-w*.5+n*span,-w*.5+.22,w*.5-.22)
		box(t*Vector3(x,1.52,front-.04),Vector3(.42,3.04,.59),tone.lightened(.115),false,yaw)
		box(t*Vector3(x,.23,front-.04),Vector3(.56,.46,.74),tone.darkened(.15),false,yaw)
		for side in [-1,1]:
			if (n==0 and side==-1) or (n==bays and side==1):
				continue
			var root:=t*Vector3(x,2.68,front-.04)
			var half:=span*.5
			var diag:=t*Vector3(x+half*.45*side,3.41,front-.04)
			var middle:=t*Vector3(x+half*side,3.73,front-.04)
			beam(root,diag,.32,tone.lightened(.13),.44)
			beam(diag,middle,.32,tone.lightened(.13),.44)
		if n%2==1:
			box(t*Vector3(x,2.45,front+.27),Vector3(.18,.34,.202),accent.lightened(.36),false,yaw)

func terrace_guard(t: Transform3D,at_wall: Vector3,w: float,storey: float,tone: Color) -> void:
	var yaw:=t.basis.get_euler().y
	var protrusion:=1.00 if storey>0 else 1.21
	box(t*(at_wall+Vector3(0,0,protrusion*.34)),Vector3(w,.22,protrusion+.39),tone.lightened(.33),false,yaw)
	var rail:=Color("#748d8b")
	box(t*(at_wall+Vector3(0,.58,protrusion*.78)),Vector3(w-.08,.76,.10),rail,false,yaw)
	for side in [-1,1]:
		var x:=float(side)*(w*.5-.065)
		box(t*(at_wall+Vector3(x,.58,protrusion*.38)),Vector3(.09,.76,protrusion*.82),rail,false,yaw)
		beam(t*(at_wall+Vector3(x,-.45,.055)),t*(at_wall+Vector3(x,-.10,protrusion*.65)),.095,tone.darkened(.16))

func residential_front(t: Transform3D,w: float,front: float,style: int,tone: Color) -> void:
	var yaw:=t.basis.get_euler().y
	var door:=w*(.10 if style%3==0 else -.10)
	box(t*Vector3(door,1.12,front+.102),Vector3(1.45,2.22,.20),tone.darkened(.36),false,yaw)
	box(t*Vector3(door+.48,1.10,front+.23),Vector3(.085,.20,.08),METRO_BRONZE,false,yaw)
	box(t*Vector3(door,.078,front+.29),Vector3(1.74,.16,.59),tone.lightened(.14),false,yaw)
	for x in [-.31,.31]:
		var ww:=minf(w*(.17+.025*float(style%3)),2.65)
		var upper:=1.36+.14*float(style%3)
		var center:=Vector3(w*x,1.68,front)
		architect_window(t,center,ww,upper,tone)
		if style%3!=1:
			box(t*(center+Vector3(0,0,.183)),Vector3(.069,upper-.07,.031),tone.darkened(.41),false,yaw)
		if style%3==0:
			box(t*(center+Vector3(0,upper*.13,.182)),Vector3(ww-.05,.054,.032),tone.darkened(.41),false,yaw)
		elif style%3==2:
			for side in [-1,1]:
				box(t*(center+Vector3(float(side)*(ww*.55+.08),0,.136)),Vector3(.24,upper,.065),tone.darkened(.27),false,yaw)
	if style%2==0:
		box(t*Vector3(door,2.58,front+.29),Vector3(2.06,.14,.67),tone.lightened(.18),false,yaw)
		box(t*Vector3(door-.56,2.28,front+.152),Vector3(.16,.18,.065),Color("#c1a06c"),false,yaw)

func shoreline_entry(t: Transform3D,w: float,front: float,style: int,tone: Color) -> void:
	var yaw:=t.basis.get_euler().y
	var bright:=tone.lightened(.20)
	var entry:=w*(.075 if style%3==0 else -.075)
	var wood:=Color("#748980").lerp(tone,.32)
	box(t*Vector3(0,.29,front+.075),Vector3(w*.98,.54,.18),tone.darkened(.13),false,yaw)
	box(t*Vector3(entry,1.29,front+.10),Vector3(2.05,2.52,.23),Color("#334e52"),false,yaw)
	box(t*Vector3(entry,1.30,front+.247),Vector3(1.59,2.25,.071),METRO_GLASS.darkened(.20),false,yaw)
	box(t*Vector3(entry,1.20,front+.309),Vector3(.044,2.03,.04),wood,false,yaw)
	box(t*Vector3(entry-.19,1.16,front+.329),Vector3(.22,.047,.095),METRO_BRONZE,false,yaw)
	box(t*Vector3(entry,.085,front+.32),Vector3(2.23,.17,.65),bright,false,yaw)
	box(t*Vector3(entry,2.71,front+.38),Vector3(2.44,.14,.95),bright,false,yaw)
	for side in [-1,1]:
		var x := float(side)*w*.31
		architect_window(t,Vector3(x,1.74,front),w*.235,1.67,tone)
		# Tilted shutter banks return to the sill and give the waterfront its
		# own ground-floor rhythm even from the opposite pavement.
		for shutter_side in [-1,1]:
			var wing: float = x+shutter_side*w*.141
			box(t*Vector3(wing,1.74,front+.20),Vector3(w*.033,1.67,.142),wood,false,yaw)
			for i in (3 if lean_rendering else 6):
				box(t*Vector3(wing,1.20+i*(.51 if lean_rendering else .22),front+.278),
					Vector3(w*.03,.042,.034),bright,false,yaw)
		box(t*Vector3(x,.69,front+.19),Vector3(w*.20,.17,.32),bright,false,yaw)
	box(t*Vector3(entry,2.45,front+.283),Vector3(.49,.112,.049),METRO_BRONZE,false,yaw)

func lobby_dressing(t: Transform3D,w: float,front: float,style: int,tone: Color) -> void:
	var yaw:=t.basis.get_euler().y
	box(t*Vector3(0,1.91,front+.095),Vector3(w*.61,3.20,.17),Color("#293b43"),false,yaw)
	for m in 5:
		box(t*Vector3((m-2)*w*.116,1.91,front+.204),Vector3(w*.095,2.89,.063),
			METRO_GLASS.darkened(.16+float(m%2)*.07),false,yaw)
	box(t*Vector3(0,3.49,front+.46),Vector3(w*.66,.17,1.10),tone.lightened(.31),false,yaw)
	for x in [-.27,.27]:
		box(t*Vector3(w*x,.09,front+.44),Vector3(.48,.18,.34),tone.darkened(.10),false,yaw)
	lettering(["TORRE MERIDIANA","CENTRO LANTERNA","GALLERIA NORD","EDIFICIO DARSENA"][style%4],
		t*Vector3(0,3.12,front+.286),.29,METRO_LIGHT,yaw)

func service_front(t: Transform3D,w: float,front: float,h: float,style: int,tone: Color,accent: Color) -> void:
	var yaw:=t.basis.get_euler().y
	var size_value:=minf(4.8,w*.36)
	for x in [-.24,.24]:
		box(t*Vector3(x*w,1.73,front+.048),Vector3(size_value+.29,3.39,.18),tone.darkened(.37),false,yaw)
		box(t*Vector3(x*w,1.60,front+.157),Vector3(size_value,2.88,.085),accent.darkened(.31),false,yaw)
		for n in (4 if lean_rendering else 8):
			box(t*Vector3(x*w,.45+n*(.67 if lean_rendering else .34),front+.207),Vector3(size_value*.94,.032,.014),
				tone.darkened(.32),false,yaw)
		box(t*Vector3(x*w,.14,front+.29),Vector3(size_value+.28,.28,.59),tone.lightened(.12),false,yaw)
	box(t*Vector3(0,3.70,front+.35),Vector3(w*.67,.21,.76),tone.darkened(.21),false,yaw)
	architect_window(t,Vector3(0,minf(h-.54,4.49),front),minf(3.7,w*.26),.65,tone)
	lettering(["REVISIONI","CARICO E SCARICO","RIMESSA","REPARTO ELETTRICO"][style%4],
		t*Vector3(0,3.31,front+.146),.28,METRO_LIGHT,yaw)

func porch_front(t: Transform3D,w: float,front: float,style: int,tone: Color) -> void:
	var yaw:=t.basis.get_euler().y
	residential_front(t,w,front,style,tone)
	var porch:=w*(.49 if style%2==0 else .63)
	box(t*Vector3(0,2.72,front+.49),Vector3(porch,.19,1.18),tone.darkened(.24),false,yaw)
	for side in [-1,1]:
		var x:=float(side)*(porch*.5-.12)
		box(t*Vector3(x,1.34,front+.93),Vector3(.128,2.65,.128),tone.lightened(.23),false,yaw)
		box(t*Vector3(x,.256,front+.85),Vector3(.24,.51,.28),tone.darkened(.22),false,yaw)
	box(t*Vector3(0,.072,front+.48),Vector3(porch,.144,1.10),tone.lightened(.14),false,yaw)

func attached_rear(t: Transform3D,w: float,d: float,h: float,style: int,tone: Color,family: int) -> void:
	var yaw:=t.basis.get_euler().y
	var door:=w*.23
	var back := -d*.5
	box(t*Vector3(door,1.08,back-.045),Vector3(1.34,2.16,.19),tone.darkened(.33),false,yaw)
	box(t*Vector3(door,2.22,back-.16),Vector3(1.67,.14,.47),tone.lightened(.13),false,yaw)
	var water_pipe_x:=w*(-.354 if style%2==0 else .411)
	var y:=minf(h-.25,4.29)
	beam(t*Vector3(water_pipe_x,.12,back-.10),t*Vector3(water_pipe_x,y,back-.10),.083,Color("#776e61"))
	beam(t*Vector3(water_pipe_x,.12,back-.10),t*Vector3(water_pipe_x,.12,back-.28),.083,Color("#776e61"))
	if family in [BuildingFamily.DEPOT,BuildingFamily.OFFICE,BuildingFamily.HARBOR]:
		for i in (1 if lean_rendering else 2):
			var x: float=-w*.25+float(i)*1.22
			box(t*Vector3(x,2.52,back-.27),Vector3(.90,.71,.45),tone.darkened(.24),false,yaw)
			box(t*Vector3(x,2.52,back-.515),Vector3(.72,.49,.055),METRO_DEEP,false,yaw)

func return_facades(t: Transform3D, size: Vector2, stone: Color, style: int, retail: bool) -> void:
	var yaw := t.basis.get_euler().y
	var glass_edge := METRO_LIGHT.lerp(stone,.28)
	for side in [-1,1]:
		var wall_x: float = side*size.x*.5
		box(t*Vector3(wall_x,3.55,0),Vector3(.28,.28,size.y+.11),stone.lightened(.18),false,yaw)
		box(t*Vector3(wall_x,.41,0),Vector3(.20,.43,size.y-.14),stone.darkened(.21),false,yaw)
		for i in [0,1] if retail and style%3!=0 else [0]:
			var z: float = size.y*(.30-i*.28)
			var width := minf(2.8,size.y*.24)
			box(t*Vector3(wall_x,1.88,z),Vector3(.31,1.66,width+.22),glass_edge,false,yaw)
			box(t*Vector3(wall_x+side*.176,1.88,z),Vector3(.070,1.42,width),METRO_GLASS,false,yaw)
			box(t*Vector3(wall_x+side*.23,1.88,z),Vector3(.082,1.45,.058),METRO_DEEP,false,yaw)
			box(t*Vector3(wall_x+side*.21,1.10,z),Vector3(.41,.125,width+.32),glass_edge,false,yaw)
		if style%3==0:
			var casing: float = wall_x+side*.13
			box(t*Vector3(casing,.99,-size.y*.29),Vector3(.30,1.77,.49),stone.darkened(.30),false,yaw)
			box(t*Vector3(casing+side*.16,1.34,-size.y*.29),Vector3(.07,.22,.21),METRO_LIGHT,false,yaw)

func street_elevation_trim(t: Transform3D,dims: Vector3,stone: Color,accent: Color,style: int,district: int) -> void:
	var yaw := t.basis.get_euler().y
	var top := dims.y
	var side := dims.x*.5
	var front := dims.z*.5
	match style%8:
		0:
			# Horizontally layered Art Déco fins and a stronger base band.
			for y in range(7,floori(top),3):
				box(t*Vector3(0,y,front+.10),Vector3(dims.x*.90,.18,.66),METRO_LIGHT,false,yaw)
			for n in [-1,1]:
				box(t*Vector3(side*.74*n,2.0,front+.19),Vector3(.32,4.0,.38),METRO_LIGHT,false,yaw)
		1:
			# Mid-rise offices with rhythm from structural bays and a deep canopy.
			for n in [-.76,.0,.76]:
				box(t*Vector3(side*n,top*.49,front+.09),Vector3(.29,top*.98,.43),stone.lightened(.23),false,yaw)
			box(t*Vector3(0,4.25,front+.79),Vector3(dims.x*.92,.29,2.14),METRO_ROOF,false,yaw)
		2:
			# Masonry building with a recessed rooftop studio and roof deck.
			box(t*Vector3(-side*.28,top+.84,-front*.28),Vector3(dims.x*.36,1.68,dims.z*.38),accent,false,yaw)
			box(t*Vector3(side*.40,top+.41,front*.46),Vector3(dims.x*.34,.38,dims.z*.31),METRO_LEAF,false,yaw)
			for x in [-.79,.79]:
				box(t*Vector3(side*x,2.0,front+.12),Vector3(.68,4.02,.37),stone.darkened(.19),false,yaw)
		3:
			# Tie every gallery into the actual front plane. Three sides
			# close the railing against the wall instead of a single plate
			# floating across several apartments.
			for y in range(6,floori(top-.74),3):
				var x := side*(-.20 if y%2==0 else .19)
				var width := dims.x*(.59 if y%2==0 else .56)
				var depth := 1.56 if y%2==0 else 1.34
				var deck_mid := depth*.5-.24
				var outer := depth-.31
				var tinted := METRO_GLASS.lerp(stone,.18)
				box(t*Vector3(x,y,front+deck_mid),Vector3(width,.212,depth),METRO_LIGHT,false,yaw)
				box(t*Vector3(x,y+.51,front+outer),Vector3(width-.1,.80,.089),tinted,false,yaw)
				box(t*Vector3(x,y+.908,front+outer),Vector3(width+.012,.075,.113),METRO_DEEP,false,yaw)
				for wing in [-1,1]:
					var anchor := x+float(wing)*(width*.5-.074)
					box(t*Vector3(anchor,y+.515,front+outer*.5),Vector3(.095,.81,outer+.06),tinted,false,yaw)
					box(t*Vector3(anchor,y+.914,front+outer*.5),Vector3(.112,.077,outer+.11),METRO_DEEP,false,yaw)
					if not lean_rendering:
						beam(t*Vector3(anchor,y-.71,front+.04),t*Vector3(anchor,y-.12,front+outer*.82),.12,METRO_LIGHT)
		4:
			# Broad contemporary storefront with a wraparound lintel.
			box(t*Vector3(0,4.12,front+.27),Vector3(dims.x+.39,.51,.73),accent,false,yaw)
			for edge in [-1,1]:
				box(t*Vector3(side*edge,4.12,0),Vector3(.38,.51,dims.z*.97),accent,false,yaw)
		5:
			for edge in [-1,1]:
				box(t*Vector3(side*.86*edge,top*.5,front*.52),Vector3(.54,top+.04,.51),METRO_LIGHT,false,yaw)
			box(t*Vector3(0,top+.26,-front*.19),Vector3(dims.x*.92,.44,dims.z*.52),accent,false,yaw)
		6:
			for y in range(7,floori(top),4):
				box(t*Vector3(side*.89,y,0),Vector3(1.34,.23,dims.z*.73),stone.lightened(.26),false,yaw)
				box(t*Vector3(side*1.03,y+.32,0),Vector3(.18,.50,dims.z*.69),METRO_DEEP,false,yaw)
		7:
			var crown := t*Vector3(-side*.16,top+.28,0)
			var arched := district in [District.MARINA,District.CANAL,District.RAIL]
			if arched:
				for n in 5:
					var offset := (n-2.0)*dims.x*.136
					var ridge := crown+t.basis*Vector3(offset,.44-absf(n-2)*.18,0)
					box(ridge,Vector3(dims.x*.137,.55,dims.z*.71),stone.lightened(.13),false,yaw)
			else:
				box(crown,Vector3(dims.x*.67,.69,dims.z*.77),METRO_STONE,false,yaw)

func shop_row(t: Transform3D,width: float,front: float,count: int,district: int,style: int,allow_canopy := true) -> void:
	var start := -width*.5
	var yaw := t.basis.get_euler().y
	var bay_w := width/count
	for i in count:
		var x := start+(i+.5)*bay_w
		var accent: Color = RETAIL_COLORS[(district*4+style+i*5)%RETAIL_COLORS.size()]
		var threshold := t*Vector3(x,.045,front+.31)
		var name_value := shop_name(district,style+floori(absf(t.origin.x*.37+t.origin.z*.19))+i*5)
		var role := storefront_role(name_value)
		var frame := t.translated_local(Vector3(x,0,front+.03))
		var type: int=[(style+i*3+district)%6,1,4,0,2,5][role]
		box(frame*Vector3(0,1.68,.04),Vector3(bay_w*.91,3.01,.095),accent.darkened(.32),false,yaw)
		var door_x := (-.29 if type%2==0 else .29)*bay_w
		var display_x := (.14 if type%2==0 else -.14)*bay_w
		var door_frame := METRO_LIGHT if type%3==0 else METRO_DEEP
		box(frame*Vector3(door_x,1.32,.10),Vector3(bay_w*.245,2.38,.095),door_frame,false,yaw)
		box(frame*Vector3(door_x,1.35,.174),Vector3(bay_w*.17,1.94,.043),METRO_GLASS,false,yaw)
		box(frame*Vector3(door_x+bay_w*.071,1.22,.234),Vector3(.051,.29,.104),METRO_BRONZE,false,yaw)
		box(frame*Vector3(door_x,1.4,.155),Vector3(bay_w*.196,1.88,.027),Color("#49616a"),false,yaw)
		box(frame*Vector3(door_x+bay_w*.065,1.12,.18),Vector3(.067,.24,.055),METRO_BRONZE,false,yaw)
		box(frame*Vector3(display_x,1.52,.111),Vector3(bay_w*.54,2.09,.075),METRO_DEEP,false,yaw)
		if type==2:
			box(frame*Vector3(display_x,1.52,.15),Vector3(bay_w*.49,1.91,.068),accent.darkened(.22),false,yaw)
			if not lean_rendering:
				for n in 8:
					box(frame*Vector3(display_x,.62+n*.25,.192),Vector3(bay_w*.485,.026,.024),accent.lightened(.16),false,yaw)
		else:
			box(frame*Vector3(display_x,1.64,.15),Vector3(bay_w*.481,1.84,.041),METRO_GLASS,false,yaw)
			box(frame*Vector3(display_x,.82,.18),Vector3(bay_w*.45,.45,.06),accent.lightened(.12),false,yaw)
			box(frame*Vector3(display_x+bay_w*.045,1.56,.18),Vector3(.051,1.83,.045),door_frame,false,yaw)
			if not lean_rendering:
				display_stock(frame,display_x,bay_w,type,accent,yaw)
		box(frame*Vector3(0,3.18,.153),Vector3(bay_w*.88,.50,.21),accent,false,yaw)
		var letters := minf(.28,bay_w*.73/maxi(8,name_value.length())*1.6)
		lettering(name_value,frame*Vector3(0,3.22,.28),letters,WHITE,yaw)
		if allow_canopy and type in [0,1,4]:
			awning(frame*Vector3(0,2.91,.94),bay_w*.91,yaw,accent,type==1 or district==District.OCEAN)
		elif allow_canopy and type==5:
			box(frame*Vector3(0,3.06,1.09),Vector3(bay_w*.94,.22,2.05),accent.lightened(.12),false,yaw)
			beam(frame*Vector3(-bay_w*.38,3.65,0),frame*Vector3(-bay_w*.38,3.19,1.92),.041,METRO_DEEP)
			beam(frame*Vector3(bay_w*.38,3.65,0),frame*Vector3(bay_w*.38,3.19,1.92),.041,METRO_DEEP)
		box(threshold,Vector3(bay_w*.96,.095,.64),METRO_PAVERS,false,yaw)
		if i%2==0 and type!=2 and not lean_rendering:
			var side := bay_w*.38
			box(frame*Vector3(side,.32,1.01),Vector3(.34,.62,.34),METRO_PAVERS,false,yaw)
			shrub(frame*Vector3(side,.66,1.01),.44)
		storefront_trade(frame,display_x,bay_w,accent,yaw,role)
		shopfronts.append({"name":name_value,"district":district,"position":threshold,"trade":role})
		record("Vetrina "+name_value,&"negozio",threshold)

func storefront_role(label: String) -> int:
	for word in ["CAFFÈ","BISTROT","DINER","RISTORANTE","GELATI","LOUNGE","TAVOLA","CASA DEL TÈ","BAR "]:
		if word in label:
			return 1
	for word in ["MERCATO","FRUTTA","FORNO","PESCA","PANE","PASTIFICIO","SPEZIE","FIORI"]:
		if word in label:
			return 2
	for word in ["LIBR","DISCHI","CARTOLERIA","CORNICE","FOTO ","GALLERIA","OTTICA"]:
		if word in label:
			return 3
	for word in ["OFFICINA","RICAMBI","DEPOSITO","GOMME","VELERIA","RIMESSA","VETRERIA"]:
		if word in label:
			return 4
	for word in ["HOTEL","CICLI","NOLEGGIO","BIGLIETTI","STAZIONE","BANCA","ATELIER"]:
		if word in label:
			return 5
	return 0

func storefront_trade(t: Transform3D,x: float,w: float,accent: Color,yaw: float,trade: int) -> void:
	# Trade-specific silhouette behind the frontage line. All dressing is
	# attached or on the shop's own raised threshold, never across the footway.
	match trade:
		1:
			box(t*Vector3(x+w*.16,1.52,.211),Vector3(w*.11,.64,.046),Color("#34352f"),false,yaw)
			for i in 3:
				box(t*Vector3(x+w*.16,1.72-i*.16,.238),Vector3(w*.077,.026,.008),METRO_LIGHT,false,yaw)
			box(t*Vector3(x-w*.09,1.20,.214),Vector3(w*.19,.093,.045),accent.lightened(.20),false,yaw)
		2:
			var display:=t*Vector3(x,.96,.234)
			box(display,Vector3(w*.43,.24,.14),Color("#77604b"),false,yaw)
			for i in 3:
				box(t*Vector3(x+(i-1)*w*.121,1.132,.26),Vector3(w*.093,.132,.101),
					[Color("#bd8246"),Color("#7f9554"),Color("#cca168")][i],false,yaw)
		3:
			for i in (3 if lean_rendering else 6):
				var color: Color=RETAIL_COLORS[(i*3+2)%RETAIL_COLORS.size()]
				box(t*Vector3(x+(i-2.0)*w*.060,1.17+float(i%2)*.079,.229),
					Vector3(w*.047,.40+float(i%3)*.07,.049),color,false,yaw)
		4:
			box(t*Vector3(x,1.84,.204),Vector3(w*.33,.30,.043),METRO_DEEP,false,yaw)
			for i in 3:
				box(t*Vector3(x+(i-1)*w*.102,1.84,.229),Vector3(w*.048,.045,.009),Color("#c1a873"),false,yaw)
		5:
			box(t*Vector3(x,2.18,.219),Vector3(w*.29,.18,.074),accent.lightened(.28),false,yaw)
			box(t*Vector3(x,1.22,.221),Vector3(w*.32,.19,.076),METRO_ROOF,false,yaw)

func display_stock(frame: Transform3D,center: float,width: float,type: int,accent: Color,yaw: float) -> void:
	for j in 3:
		var x := center+width*.115*(j-1)
		var color := accent.lightened(.18+float(j)*.11)
		if type in [0,4]:
			box(frame*Vector3(x,1.22,.19),Vector3(width*.084,.31+.06*j,.048),color,false,yaw)
		else:
			box(frame*Vector3(x,1.63,.19),Vector3(width*.087,.58-.08*j,.051),color,false,yaw)

func home_entry(t: Transform3D,w: float,d: float,style: int,color: Color) -> void:
	var yaw := t.basis.get_euler().y
	for side in [-1,1]:
		var x: float = side*w*.28
		box(t*Vector3(x,1.78,d*.5+.035),Vector3(w*.27,1.60,.135),METRO_DEEP,false,yaw)
		box(t*Vector3(x,1.78,d*.5+.112),Vector3(w*.22,1.39,.05),METRO_GLASS,false,yaw)
		box(t*Vector3(x,.94,d*.5+.23),Vector3(w*.28,.14,.53),color.lightened(.28),false,yaw)
	box(t*Vector3(0,1.18,d*.5+.105),Vector3(1.62,2.42,.24),METRO_DEEP,false,yaw)
	box(t*Vector3(0,2.68,d*.5+.49),Vector3(2.71,.19,1.10),color.darkened(.18),false,yaw)
	box(t*Vector3(0,.17,d*.5+.59),Vector3(2.91,.34,1.24),color.lightened(.28),false,yaw)
	if style%2==0:
		var pos := t*Vector3(2,0,d*.5+1.6)
		bench(at(Vector2(pos.x,pos.z))+Vector3.UP*.05,yaw)
	else:
		var pos := t*Vector3(w*.42,0,d*.5+2.55)
		broadleaf(at(Vector2(pos.x,pos.z)),.66)

func rear_services(t: Transform3D,w: float,d: float,style: int) -> void:
	var yaw := t.basis.get_euler().y
	box(t*Vector3(-w*.26,1.16,-d*.5-.066),Vector3(1.37,2.30,.16),METRO_DEEP,false,yaw)
	var p := t*Vector3(-w*.29,.16,-d*.5-.90)
	if style%2==0:
		beam(p,p+Vector3.UP*3.86,.084,Color("#6f7678"))
		box(p+Vector3.UP*1.35,Vector3(.23,.71,.46),METRO_ROOF,false,yaw)
		box(t*Vector3(w*.37,.59,-d*.5-1.10),Vector3(1.52,1.16,1.04),HEDGE,false,yaw)
	else:
		var rear := t*Vector3(w*.29,4.0,-d*.5-.23)
		box(rear,Vector3(1.21,.69,.60),METRO_ROOF,false,yaw)
		beam(rear,rear+Vector3.DOWN*2.50,.083,METRO_DEEP)

func coastal_podium_returns(t: Transform3D,w: float,d: float,h: float,style: int,tone: Color,workfront: bool) -> void:
	var yaw:=t.basis.get_euler().y
	var trim:=METRO_LIGHT.lerp(tone,.32)
	var sill:=tone.lerp(METRO_DEEP,.27)
	# Corners need a full set of street bays, not the rear of a lone window.
	# Each bay is centred in a straight wall and ends before the corner.
	var count:=clampi(floori((d-2.2)/4.3),3,9)
	var pitch: float=(d-1.6)/count
	for side in [-1,1]:
		var sign_x:=float(side)
		var side_x:=sign_x*w*.5
		box(t*Vector3(side_x,.47,0),Vector3(.28,.50,d-.15),sill,false,yaw)
		box(t*Vector3(side_x,h-.52,0),Vector3(.32,.23,d+.15),trim,false,yaw)
		for j in count:
			var z: float=(j+.5-count*.5)*pitch
			var door := j==count/2
			var opening_y:=1.52 if door else (2.01 if workfront else 1.91)
			var opening_h:=2.94 if door else (1.43 if workfront else 2.20)
			var width:=minf(pitch*.72,3.8 if door else 3.5)
			var full_frame := sill if workfront else trim
			box(t*Vector3(side_x+sign_x*.07,opening_y,z),Vector3(.22,opening_h+.18,width+.24),full_frame,false,yaw)
			var panel:=METRO_GLASS.lerp(tone,.12) if not workfront else METRO_DEEP.lightened(.12)
			box(t*Vector3(side_x+sign_x*.192,opening_y,z),Vector3(.061,opening_h,width),panel,false,yaw)
			if workfront and door:
				for i in 8:
					box(t*Vector3(side_x+sign_x*.236,opening_y+(-3.5+i)*opening_h/8.0,z),Vector3(.064,.037,width),METRO_ROOF,false,yaw)
			elif not workfront:
				for x in [-.27,.0,.27]:
					box(t*Vector3(side_x+sign_x*.223,opening_y,z+x*width),Vector3(.068,opening_h,.056),sill,false,yaw)
				box(t*Vector3(side_x+sign_x*.209,opening_y-.76,z),Vector3(.067,.10,width-.133),sill,false,yaw)
			box(t*Vector3(side_x+sign_x*.13,opening_y+opening_h*.5+.17,z),Vector3(.37,.13,width+.26),trim,false,yaw)
			box(t*Vector3(side_x+sign_x*.06,3.76,z-pitch*.5),Vector3(.19,maxf(.16,h-4.1),.124),sill,false,yaw)
			if door:
				var entry:=t*Vector3(side_x+sign_x*.58,0,z)
				var p:=Vector2(entry.x,entry.z)
				if absf(ground(p)-t.origin.y)<.26 and not is_road_lane(p,.33):
					box(Vector3(entry.x,ground(p)+.095,entry.z),Vector3(.79,.165,width+.32),trim,false,yaw)
					var axis := t.basis.x*sign_x
					var out := Vector2(axis.x,axis.z)
					podium_path_to_curb(p,out,trim)

func podium_path_to_curb(entry: Vector2,out: Vector2,paving: Color) -> void:
	# A complete door bay is not useful if there is lawn between the sill
	# and the street. Add a path only when facing a real pavement nearby.
	var base := ground(entry)
	var edge:=0.0
	for i in range(1,23):
		var length:=float(i)*.55
		var point:=entry+out*length
		if absf(ground(point)-base)>.41:
			return
		if is_road_lane(point,.05):
			edge=length
			break
	if edge<3.2:
		return
	var end:=entry+out*(edge-1.42)
	var bend:=entry.lerp(end,.70)
	var walk:=PackedVector2Array([entry,bend,end])
	regional_strip(walk,1.76,.122,paving,false)
	map_features.append({"kind":"paths","points":walk,"width":1.76})

func tower_profile(p: Vector3,dims: Vector2,total_height: float,yaw: float,district: int,style: int) -> void:
	var w := dims.x
	var d := dims.y
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	var tower_key := posmod(style*3+floori(p.x*.19+p.z*.173),TOWER_WALLS.size())
	var color := facade_pigment(TOWER_WALLS[tower_key].lerp(METRO_WALLS[district],.19),district,tower_key)
	var coastal := district in [District.OCEAN,District.MARINA]
	var place := PlaceLanguage.kind(district,Vector2(p.x,p.z))
	var scale_h := .67 if place==PlaceLanguage.Place.TERRACED_SHORE else (.72 if place==PlaceLanguage.Place.MARINA_WORKS else 1.0)
	var h := total_height*scale_h
	var plinth_h := 7.7 if h>65 else 5.1
	var window_type: int=4 if coastal else [2,1,4,2,6,2][style%6]
	box(t*Vector3(0,plinth_h*.5-.17,0),Vector3(w,plinth_h+.34,d),color,true,yaw)
	contact_apron59(t,dims,2.14)
	shop_row(t,w,d*.5,maxi(3,roundi(w/6.1)),district,style)
	if coastal:
		coastal_podium_returns(t,w,d,plinth_h,style,color,place==PlaceLanguage.Place.MARINA_WORKS)
	else:
		return_facades(t,Vector2(w,d),color,style,true)
	box(t*Vector3(0,plinth_h+.08,0),Vector3(w+.62,.65,d+.81),METRO_LIGHT,false,yaw)
	# The podium footprint and its game collisions do not change. Above
	# it, select a complete typed silhouette, not a random facade color.
	var family:=skyline_choice75(p,district,style,h)
	var shaft_h:=maxf(3.2,h-plinth_h)
	var k:=Transform3D(t.basis,t*Vector3(0,plinth_h,0))
	var roof_base:=k*Vector3(0,shaft_h,0)
	var span:=Vector2(w*.94,d*.92)
	var cap_extent:=span*.68
	var crown_name:StringName=&"roof_garden"
	var faces:=0
	var bottom_form:=0
	var skin:=color
	var neutral:=METRO_LIGHT.lerp(color,.28)
	match family:
		0: # Wide rounded hotel, four terraces retreat from the sea.
			bottom_form=7
			crown_name=&"hotel_terrace"
			var lower_width:=span
			var levels:=[.35,.27,.22,.16]
			var cursor:=0.
			for i in levels.size():
				var step_height:=shaft_h*float(levels[i])
				var dims75:=lower_width*(1.-float(i)*.138)
				var stack:=Transform3D(k.basis,k*Vector3(0,cursor,-.58*float(i)))
				section75(stack,dims75,step_height,7,(style+i)%5,district,skin.lerp(neutral,.11*i),4)
				ledge75(stack,dims75,step_height,neutral,7)
				if i<2: coastal_balconies(stack,dims75.x,dims75.y,step_height,style,7,4)
				cursor+=step_height
				cap_extent=dims75*.83
				roof_base=stack.origin+Vector3.UP*step_height
				faces+=1
		1: # Two separate towers, clear transverse slot, glazed bridge.
			bottom_form=1
			crown_name=&"finned_cap"
			var part:=Vector2(span.x*.375,span.y*.86)
			var separation:=span.x*.254
			for i in 2:
				var side:=float(i)*2.-1.
				var h75:=shaft_h*(.72 if i==0 else 1.)
				var section:=Transform3D(k.basis,k*Vector3(separation*side,0.,-.58*side))
				section75(section,part,h75,1,style%5,district,skin.lightened(float(i)*.075),2 if i==0 else 4)
				ledge75(section,part,h75,neutral,1)
				crown75(section.origin+Vector3.UP*h75,yaw,part*.86,7.4,&"finned_cap" if i==1 else &"roof_garden")
				faces+=1
			crown75(k*Vector3(0.,shaft_h*.54,0.),yaw,Vector2(span.x*.69,span.y*.52),5.95,&"skybridge")
			crown_name=&""
		2: # Limestone Deco monument: ribbed lower stages, slim spired crown.
			bottom_form=0
			crown_name=&"deco_spire"
			var cursor:=0.
			for i in 3:
				var share:float=[.49,.33,.18][i]
				var width75:float=[1.,.73,.46][i]
				var step_h:=shaft_h*share
				var part:=span*width75
				var section:=Transform3D(k.basis,k*Vector3(0.,cursor,-.37*float(i)))
				var limestone:=skin.lerp(Color("#e8cca1"),.28+.07*i)
				section75(section,part,step_h,0,(style+2)%5,district,limestone,1)
				ledge75(section,part,step_h,neutral,0)
				if i<2:
					for side in [-1,1]:
						box(section*Vector3(float(side)*part.x*.375,step_h*.5,part.y*.47),
							Vector3(.38,step_h,.38),limestone.lightened(.20),false,yaw)
				cursor+=step_h
				cap_extent=part*.96
				roof_base=section.origin+Vector3.UP*step_h
				faces+=1
		3: # A very slender glass lantern on a broad, circular podium.
			bottom_form=2
			crown_name=&"round_lantern"
			var first_h:=shaft_h*.26
			section75(k,span,first_h,2,style%5,district,skin,4)
			ledge75(k,span,first_h,neutral,2)
			var part:=span*Vector2(.59,.66)
			var shaft:=Transform3D(k.basis,k*Vector3(span.x*.07,first_h,-.25))
			section75(shaft,part,shaft_h-first_h,2,(style+2)%5,district,skin.lerp(Color("#91c6c8"),.32),4)
			ledge75(shaft,part,shaft_h-first_h,neutral,2)
			cap_extent=part*.90
			roof_base=shaft.origin+Vector3.UP*(shaft_h-first_h)
			faces=2
		4: # Tapered triangular glass sail rather than another block.
			bottom_form=8
			crown_name=&"finned_cap"
			var levels:=[.53,.29,.18]
			var cursor:=0.
			for i in levels.size():
				var part:=span*(1.-.177*float(i))
				var step_h:=shaft_h*float(levels[i])
				var local_yaw:=yaw+.04*float(i)
				var section:=Transform3D(Basis(Vector3.UP,local_yaw),k*Vector3(span.x*float(i)*.071,cursor,-span.y*.038*float(i)))
				section75(section,part,step_h,8,(style+i)%5,district,skin.lerp(Color("#8ec3cd"),.32),2)
				ledge75(section,part,step_h,neutral,8)
				cursor+=step_h
				roof_base=section.origin+Vector3.UP*step_h
				cap_extent=part*.83
				faces+=1
		5: # Recessed L wing, one planted shoulder and a slim second blade.
			bottom_form=5
			crown_name=&"roof_garden"
			var h75:=shaft_h*.68
			section75(k,span,h75,5,style%5,district,skin,0 if district==District.RAIL else 6)
			ledge75(k,span,h75,neutral,5)
			crown75(k*Vector3(-span.x*.24,h75,-.10),yaw,span*.48,5.0,&"roof_garden")
			var core:=Transform3D(k.basis,k*Vector3(span.x*.07,h75,-span.y*.22))
			var part:=Vector2(span.x*.63,span.y*.50)
			section75(core,part,shaft_h-h75,1,(style+2)%5,district,skin.lightened(.12),6)
			ledge75(core,part,shaft_h-h75,neutral,1)
			roof_base=core.origin+Vector3.UP*(shaft_h-h75)
			cap_extent=part*.92
			faces=2
		_: # Horizontally layered office: asymmetric shoulders and rooftop saw teeth.
			bottom_form=6
			crown_name=&"harbor_sawtooth"
			var shoulder:=shaft_h*.68
			section75(k,span,shoulder,6,style%5,district,skin.lerp(Color("#ae8c79"),.24),2)
			ledge75(k,span,shoulder,neutral,6)
			var core:=Transform3D(k.basis,k*Vector3(-span.x*.19,shoulder,.05))
			var part:=span*Vector2(.56,.64)
			section75(core,part,shaft_h-shoulder,6,(style+1)%5,district,skin.lightened(.07),2)
			ledge75(core,part,shaft_h-shoulder,neutral,6)
			roof_base=core.origin+Vector3.UP*(shaft_h-shoulder)
			cap_extent=part*.94
			faces=2
	if not crown_name.is_empty():
		crown75(roof_base,yaw,cap_extent,clampf(h*.17,6.6,13.4),crown_name)
	tower_podium75(t,dims,plinth_h,yaw,district,family,color)
	tower_inventory.append({"height":h,"profile":bottom_form,"district":district,"position":p,
		"skyline_family75":family,"shape_sections75":faces,"asset75":crown_name,"footprint76":dims,"yaw76":yaw})
	record(SKYLINE_NAMES75[family],&"edificio",p)
	record("Facciata, terrazza e piano commerciale",&"dettaglio",p)

const SkylineKit75 := preload("res://scripts/graphics/skyline_kit75.gd")
const SKYLINE_NAMES75 := ["Hotel a terrazze tonde","Torri gemelle con passerella","Torre Art déco graduata",
	"Lanterna tonda di vetro","Torre a vela sfaccettata","Palazzo a L con giardino alto","Torre a spalle sfalsate"]

func skyline_choice75(p:Vector3,district:int,appearance:int,metres:float) -> int:
	var choices:Array
	match district:
		District.MARINA, District.OCEAN, District.LIDO:
			choices=[0,3,4,0,1,5,2,6]
		District.FINANCIAL, District.CIVIC:
			choices=[2,1,4,6,3,2,1,5,0]
		District.MARKET, District.CANAL:
			choices=[2,5,6,0,4,5,3]
		_:
			choices=[6,5,2,1,5,3]
	var start:=posmod(appearance*17+roundi(p.x*.109+p.z*.173),choices.size())
	for i in choices.size():
		var family:int=choices[(i+start)%choices.size()]
		if metres<37. and family in [1,4]:continue
		var shared:=false
		for j in range(tower_inventory.size()-1,maxi(-1,tower_inventory.size()-26),-1):
			var previous:Dictionary=tower_inventory[j]
			if previous.position.distance_squared_to(p)<75.*75. and previous.get("skyline_family75",-1)==family:
				shared=true
				break
		if not shared:return family
	return int(choices[start])

func section75(t:Transform3D,dims:Vector2,h:float,outline:int,detail:int,district:int,tint:Color,opening:int) -> void:
	var turn:=t.basis.get_euler().y
	building_volume(t.origin,Vector3(dims.x,h,dims.y),turn,outline,detail,district,tint,opening,1)
	var solid_fraction:=.58 if outline in [5,8] else (.67 if outline in [2,3,6] else .84)
	box_collision(t.origin+Vector3.UP*h*.5,Vector3(dims.x*solid_fraction,h,dims.y*solid_fraction),t.basis)

func ledge75(t:Transform3D,dims:Vector2,height:float,color:Color,form:int) -> void:
	if form in [2,7]:
		var radius:=dims*.5+Vector2.ONE*.22
		var rest:=t.origin+Vector3.UP*(height+.04)
		var unit:=Basis(Vector3.UP,t.basis.get_euler().y).scaled_local(Vector3(1.,1.,radius.y/maxf(radius.x,.01)))
		column(rest,radius.x,radius.x,.21,color,22,unit)
	else:
		var outer:=profile(form)
		for index in outer.size():
			var a:=outer[index]*(dims+Vector2.ONE*.20)
			var b:=outer[(index+1)%outer.size()]*(dims+Vector2.ONE*.20)
			beam(t*Vector3(a.x,height+.095,a.y),t*Vector3(b.x,height+.095,b.y),.235,color,.23)

func crown75(at:Vector3,yaw:float,dims:Vector2,h:float,id:StringName) -> void:
	var mesh:=SkylineKit75.mesh_for(id)
	if not mesh:return
	var basis:=Basis(Vector3.UP,yaw).scaled_local(Vector3(dims.x,h,dims.y))
	batch_scenery(mesh,Transform3D(basis,at),Color.WHITE,false,false,550.)

func tower_podium75(t:Transform3D,footprint:Vector2,height:float,yaw:float,ward:int,family:int,color:Color) -> void:
	var front:=footprint.y*.5
	var w:=footprint.x
	var tint:=color.lerp(Color("#e6cca3"),.43)
	match family:
		0,3:
			for side in [-1,1]:
				var s:=float(side)
				box(t*Vector3(s*(w*.39),3.12,front+.23),Vector3(w*.18,.17,.60),tint,yaw,false)
				beam(t*Vector3(s*w*.30,3.04,front+.18),t*Vector3(s*w*.48,3.04,front+.18),.11,METRO_LIGHT)
		1,4:
			for side in [-1,1]:
				var s:=float(side)
				box(t*Vector3(s*w*.14,3.09,front+.145),Vector3(.34,2.1,.14),tint,yaw,false)
		2:
			for j in [-1,0,1]:
				box(t*Vector3(float(j)*w*.19,height*.66,front+.19),Vector3(.32,1.77,.16),tint,yaw,false)
		5:
			box(t*Vector3(w*.28,3.18,front+.30),Vector3(w*.28,.23,.69),METRO_LEAF,yaw,false)
		_:
			box(t*Vector3(-w*.26,3.68,front+.26),Vector3(w*.33,.38,.56),METRO_DEEP,yaw,false)

func financial_cornices(frame: Transform3D,dimensions: Vector3,form: int,opening: int,style: int,tone: Color) -> void:
	var shape := profile(form)
	var color := tone.lerp(Color("#e1d3bb"),.44)
	for side in shape.size():
		var a := shape[side]*Vector2(dimensions.x,dimensions.z)
		var b := shape[(side+1)%shape.size()]*Vector2(dimensions.x,dimensions.z)
		var length := a.distance_to(b)
		if length<2.8:
			continue
		var grid := facade_cell_budget(Vector2(length,dimensions.y),opening,style%5,1)
		var pitch: Vector2 = grid.pitch
		var pad: Vector2 = grid.pad
		var floor_count: Vector2 = grid.count
		var cadence := 4 if dimensions.y>50.0 else 3
		var outer := a.direction_to(b).orthogonal()*-.12
		for row in range(cadence,int(floor_count.y),cadence):
			var height := pad.y+pitch.y*row
			var start := frame*Vector3(a.x+outer.x,height,a.y+outer.y)
			var finish := frame*Vector3(b.x+outer.x,height,b.y+outer.y)
			beam(start,finish,.16 if style%3==0 else .22,color,.40)
		var top := dimensions.y-.13
		beam(frame*Vector3(a.x+outer.x,top,a.y+outer.y),
			frame*Vector3(b.x+outer.x,top,b.y+outer.y),.24,color.lightened(.13),.44)

# The doorstep connector does not cover the return walls of most city
# lots. A narrow continuous, terrain-following plinth does. Keep it
# grounded and sector-batched; never overwrite a planted/reserved court.
func contact_apron59(t:Transform3D,footprint:Vector2,width:float)->void:
	if not has_meta(&"unified_outskirts") or t.origin.y<.8:
		return
	var before:=contact_faces59
	var half:=footprint*.5
	var ext:=half+Vector2.ONE*width
	var inner:=half-Vector2(1.34,1.34)
	var center:=Vector2(t.origin.x,t.origin.z)
	var own_bounds:=Rect2(center,Vector2.ZERO)
	for a in [-1.,1.]:
		for b in [-1.,1.]:
			var p:=t*Vector3(half.x*float(a),0,half.y*float(b))
			own_bounds=own_bounds.expand(Vector2(p.x,p.z))
	var nearby:=own_bounds.grow(width+2.2)
	var protect:Array[Rect2]=[]
	for boundary:Rect2 in reserved_lots:
		if not nearby.intersects(boundary):continue
		# Placement reserves the very footprint just authored. This is
		# the one reservation we should connect to, not treat as a park.
		if boundary.get_center().distance_to(center)<.48 and absf(boundary.size.x-own_bounds.size.x)<=3.2 and absf(boundary.size.y-own_bounds.size.y)<=3.2:
			continue
		protect.append(boundary.grow(.031))
	for park:Vector2 in road_keep_clear:
		if nearby.grow(9.).has_point(park):
			protect.append(Rect2(park-Vector2(8.5,8.5),Vector2(17.,17.)))
	var rows:=[
		[Vector2(-ext.x,-ext.y),Vector2(ext.x,-inner.y)],
		[Vector2(-ext.x,inner.y),Vector2(ext.x,ext.y)],
		[Vector2(-ext.x,-inner.y),Vector2(-inner.x,inner.y)],
		[Vector2(inner.x,-inner.y),Vector2(ext.x,inner.y)],
	]
	var anchor:=Vector2i(floori(t.origin.x/144.),floori(t.origin.z/144.))
	for row in rows:
		var low:Vector2=row[0]
		var high:Vector2=row[1]
		var dims:=high-low
		var nx:=ceili(dims.x/2.1)
		var nz:=ceili(dims.y/2.1)
		for i in nx:
			for j in nz:
				var step:=dims/Vector2(nx,nz)
				var first:=low+step*Vector2(i,j)
				var points:=PackedVector3Array()
				var legal:=true
				for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
					var v:Vector2=first+Vector2(corner)*step
					var p:=t*Vector3(v.x,0.,v.y)
					var q:=Vector2(p.x,p.z)
					var y:=ground(q)
					if y<.49 or y>t.origin.y+1.15 or y<t.origin.y-1.6 or is_road_lane(q,.13):
						legal=false
						break
					for boundary:Rect2 in protect:
						if boundary.has_point(q):
							legal=false
							break
					if not legal:break
					points.append(Vector3(q.x,y+.070,q.y))
				if not legal:continue
				if not contact_aprons59.has(anchor):
					var st0:=SurfaceTool.new()
					st0.begin(Mesh.PRIMITIVE_TRIANGLES)
					contact_aprons59[anchor]=st0
				var st:SurfaceTool=contact_aprons59[anchor]
				for index in [0,1,2,0,2,3]:
					st.set_normal(Vector3.UP)
					st.add_vertex(points[index])
				contact_faces59+=1
	if contact_faces59>before:contact_buildings59+=1

func flush_contact_aprons59()->void:
	if contact_aprons59.is_empty():return
	var finish:=ShaderMaterial.new()
	finish.shader=preload("res://assets/island_paving.gdshader")
	finish.set_shader_parameter("finish_library",FINISH_LIBRARY)
	finish.set_shader_parameter("finish_detail",SCENERY_DETAIL)
	finish.set_shader_parameter("exterior_materials",EXTERIOR_MATERIALS)
	finish.set_shader_parameter("base_color",Color("#afa99b"))
	finish.set_shader_parameter("tile_size",Vector2(1.28,1.08))
	finish.set_shader_parameter("joints",.21)
	for sector:Vector2i in contact_aprons59:
		var st:SurfaceTool=contact_aprons59[sector]
		var slab:=surface(st.commit(),finish)
		slab.name="UrbanContact_%d_%d" % [sector.x,sector.y]
		slab.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact_aprons59.clear()
	set_meta("urban_contact_buildings",contact_buildings59)
	set_meta("urban_contact_quads",contact_faces59)

func feature_bracing(t: Transform3D,w: float,d: float,sill: float,h: float,rise: float) -> void:
	var levels := maxi(2,floori(h/29))
	for side in [-1,1]:
		for i in levels:
			var z: float = side*d*.506
			var low := sill+i*(h/levels)
			var high := low+h/levels
			var points := [
				t*Vector3(-w*.36,low,z),t*Vector3(0,lerpf(low,high,rise),z),t*Vector3(w*.36,high,z),
				t*Vector3(w*.36,low,z),t*Vector3(0,lerpf(low,high,1.0-rise),z),t*Vector3(-w*.36,high,z),
			]
			for j in [0,1,3,4]:
				beam(points[j],points[j+1],.36,METRO_LIGHT)

func coastal_balcony_face(w: float,d: float,form: int) -> PackedVector2Array:
	var outline := profile(form)
	var best := PackedVector2Array()
	var best_score := -1.0
	for i in outline.size():
		var right := outline[i]*Vector2(w,d)
		var left := outline[(i+1)%outline.size()]*Vector2(w,d)
		var span := right-left
		var forward := Vector2(-span.y,span.x).normalized()
		# Prefer a broad front-facing face. On a round tower, select a real facet,
		# not an assumed rectangular plane that would disappear into the wall.
		if forward.y<.70:
			continue
		var score := span.length()*pow(forward.y,4)
		if score>best_score:
			best_score = score
			best = PackedVector2Array([left,right])
	return best

func facade_cell_budget(extent: Vector2, opening: int, style: int, structure: int) -> Dictionary:
	# Same fit as facade_grid in the shader. Placement uses exact floor
	# seams rather than a second unaligned repeat for balcony slabs.
	var nominal: Vector2=WINDOW_CELL_BASE[opening]
	var reserve: Vector2=WINDOW_RESERVE[opening]
	if opening==0:
		nominal.x=lerpf(2.42,3.54,style/4.0)
	if structure==1:
		reserve.x=maxf(reserve.x,.54)
	if structure==2:
		reserve.y=maxf(reserve.y,.46)
	var free: Vector2=(extent-reserve*2.).max(Vector2(.01,.01))
	var count: Vector2=(free/nominal+Vector2(.25,.25)).floor().max(Vector2.ONE)
	var pitch: Vector2=(free/count).min(nominal*1.35)
	return {"count":Vector2i(count),"pitch":pitch,"pad":(extent-count*pitch)*.5,"reserve":reserve}

func coastal_balconies(shaft: Transform3D,w: float,d: float,h: float,style: int,form: int,opening: int) -> void:
	var face := coastal_balcony_face(w,d,form)
	if face.size()!=2:
		return
	var edge := face[1]-face[0]
	var tangent := edge.normalized()
	var forward := Vector2(-tangent.y,tangent.x)
	var center := (face[0]+face[1])*.5
	var attachment := Transform3D(Basis(Vector3(tangent.x,0,tangent.y),Vector3.UP,
		Vector3(forward.x,0,forward.y)),Vector3(center.x,0,center.y))
	var t := shaft*attachment
	var yaw := t.basis.get_euler().y
	var frontage := edge.length()
	var width := frontage*.88
	var budget:=facade_cell_budget(Vector2(frontage,h),opening,style%5,1)
	var pitch: Vector2=budget.pitch
	var pad: Vector2=budget.pad
	var rows: Vector2i=budget.count
	var rail := Color("#7d9696")
	for i in range(1,rows.y,2 if lean_rendering else 1):
		var y := pad.y+float(i)*pitch.y-.12
		var sway := sin(i*.44)*minf(.30,frontage*.033) if style%3==0 else .0
		# The slab spans -.24..+1.53 m from this actual shaft facet. The front
		# and return guards land on top of it rather than floating off the edge.
		box(t*Vector3(sway,y,.645),Vector3(width,.24,1.77),METRO_LIGHT,false,yaw)
		box(t*Vector3(sway,y+.59,1.476),Vector3(width-.08,.94,.085),rail,false,yaw)
		for side in [-1,1]:
			box(t*Vector3(sway+side*(width*.5-.073),y+.59,.734),Vector3(.085,.94,1.485),rail,false,yaw)

func open_store(p: Vector3,yaw: float,district: int,style: int,width := 11.2,depth := 8.6) -> void:
	var frame := Basis(Vector3.UP,yaw)
	var level := p.y+.12
	for mark in [Vector2(-.45,-.46),Vector2(.44,-.45),Vector2(-.45,.46),Vector2(.44,.45),Vector2(0,-.44),Vector2(0,.44)]:
		var survey := p+frame*Vector3(width*mark.x,0,depth*mark.y)
		level = maxf(level,ground(Vector2(survey.x,survey.z))+.145)
	var t := Transform3D(frame,Vector3(p.x,level,p.z))
	var accent: Color = RETAIL_COLORS[(district*4+style)%RETAIL_COLORS.size()]
	var plaster := METRO_LIGHT.lerp(accent,.24)
	var front := depth*.5
	var clear := 2.63
	# Leave the centre bay physically open. The floor is flush with the sidewalk.
	var foundation := maxf(.20,level-p.y+.20)
	box(t*Vector3(0,-foundation*.5,0),Vector3(width,foundation,depth+.43),METRO_PAVERS,true,yaw)
	for side in [-1,1]:
		box(t*Vector3(side*(width*.5-.15),1.77,0),Vector3(.32,3.55,depth),plaster,true,yaw)
		box(t*Vector3(side*(width*.25+clear*.25),.56,front-.12),Vector3(width*.5-clear*.5,1.12,.28),plaster,true,yaw)
		box(t*Vector3(side*(width*.25+clear*.25),1.91,front+.011),Vector3(width*.5-clear*.5,1.65,.105),Color("#87a9ac"),true,yaw)
		box(t*Vector3(side*clear*.515,1.47,front+.17),Vector3(.13,2.92,.17),METRO_DEEP,false,yaw)
	box(t*Vector3(0,1.78,-front+.16),Vector3(width,3.56,.36),plaster,true,yaw)
	box(t*Vector3(0,3.58,0),Vector3(width+.31,.38,depth+.32),METRO_ROOF,true,yaw)
	box(t*Vector3(0,3.19,front+.14),Vector3(width+.27,.71,.26),accent,false,yaw)
	var name_value := shop_name(district,style)
	lettering(name_value,t*Vector3(0,3.20,front+.28),.36,WHITE,yaw)
	match (style+district)%4:
		0:
			awning(t*Vector3(0,2.87,front+1.00),width+.15,yaw,accent,true)
			box(t*Vector3(0,3.79,.15),Vector3(width*.98,.33,depth*.96),plaster,false,yaw)
		1:
			box(t*Vector3(0,2.96,front+.91),Vector3(width+.24,.28,2.12),METRO_LIGHT,false,yaw)
			for x in [-width*.42,width*.42]:
				beam(t*Vector3(x,3.56,front+.14),t*Vector3(x,3.15,front+1.82),.076,METRO_DEEP)
		2:
			awning(t*Vector3(0,2.87,front+1.00),width+.15,yaw,accent,false)
			box(t*Vector3(.32,4.37,-.76),Vector3(width*.76,1.52,depth*.67),plaster,false,yaw)
			box(t*Vector3(.32,4.60,depth*.20),Vector3(width*.53,.57,.10),METRO_GLASS,false,yaw)
		3:
			box(t*Vector3(0,2.95,front+.70),Vector3(width+.38,.34,1.76),accent.lightened(.18),false,yaw)
			for x in [-width*.40,width*.40]:
				box(t*Vector3(x,3.92,front-.10),Vector3(.62,.67,.40),METRO_LIGHT,false,yaw)
	box(t*Vector3(-width*.33,.56,-1.34),Vector3(2.42,1.13,.91),WOOD,true,yaw)
	box(t*Vector3(-width*.33,1.17,-1.34),Vector3(2.52,.14,1.14),METRO_LIGHT,false,yaw)
	for x in [-width*.39,width*.39]:
		for z in [-2.64,.81]:
			box(t*Vector3(x,.66,z),Vector3(.52,1.31,1.32),METRO_ROOF,true,yaw)
			for i in 3:
				box(t*Vector3(x,1.34,z+(i-1)*.35),Vector3(.34,.30,.22),accent.lightened(i*.13),false,yaw)
	var backdrop := t.translated_local(Vector3(0,0,-front+.57))
	box(backdrop*Vector3(0,1.78,-.18),Vector3(width*.76,2.77,.16),accent.lightened(.11),false,yaw)
	for z in [-2.30,.72]:
		box(t*Vector3(0,3.35,z),Vector3(width*.47,.071,.26),WHITE,false,yaw)
	var theme := (style+district)%4
	for i in 3:
		var shelf := backdrop.translated_local(Vector3((i-1)*width*.226,0,0))
		if theme in [0,2]:
			for j in 3:
				var y := .64+j*.60
				box(shelf*Vector3(0,y,-.015),Vector3(width*.19,.095,.46),WOOD,false,yaw)
				for k in 4:
					var product: Color = RETAIL_COLORS[(district+j*4+k*3)%RETAIL_COLORS.size()]
					box(shelf*Vector3((k-1.5)*.49,y+.24,.03),Vector3(.36,.39+float(k%3)*.07,.26),product.lightened(.18),false,yaw)
		else:
			box(shelf*Vector3(0,.62,.048),Vector3(width*.195,1.25,.49),METRO_LIGHT,false,yaw)
			box(shelf*Vector3(0,1.76,-.057),Vector3(width*.182,.90,.09),accent.darkened(.22),false,yaw)
			var sections := ["MENU","BEVANDE","DOLCI"] if theme==1 else ["NOVITÀ","SERVIZI","CASSA"]
			lettering(sections[i],shelf*Vector3(0,1.84,.01),.23,WHITE,yaw)
	var ramp_high := t*Vector3(0,.004,front+.19)
	var ramp_low := t*Vector3(0,0,front+2.65)
	ramp_low.y = ground(Vector2(ramp_low.x,ramp_low.z))+.07
	var rising := (ramp_high-ramp_low).normalized()
	var ramp_frame := Basis(rising,Vector3.UP,rising.cross(Vector3.UP)).orthonormalized()
	var ramp_middle := (ramp_high+ramp_low)*.5-ramp_frame.y*.072
	var ramp_dims := Vector3(ramp_high.distance_to(ramp_low),.144,2.76)
	piece(cube,ramp_middle,ramp_dims,METRO_PAVERS,ramp_frame)
	box_collision(ramp_middle,ramp_dims,ramp_frame)
	if district in [District.MARKET,District.OCEAN,District.LIDO]:
		var outside := t*Vector3(width*.33,.07,front+2.78)
		outside.y = ground(Vector2(outside.x,outside.z))+.07
		outdoor_table(outside,yaw,accent)
	var entrance := t*Vector3(0,.03,front+.52)
	var interior := t*Vector3(0,.02,-1.61)
	service_rooms.append({"name":name_value,"entrance":entrance,"interior":interior,"approach":ramp_low,"position":t.origin})
	shopfronts.append({"name":name_value,"district":district,"position":entrance})
	record("Negozio accessibile "+name_value,&"edificio",p)
	record("Arredo interno e ingresso aperto",&"dettaglio",p)

func outdoor_table(p: Vector3,yaw: float,color: Color) -> void:
	var frame := Basis(Vector3.UP,yaw)
	column(p+Vector3.UP*.76,.61,.64,.10,WOOD,12)
	column(p+Vector3.UP*.37,.081,.077,.69,METRO_DEEP,8)
	for side in [-1,1]:
		var stool := p+frame*Vector3(.83*side,0,0)
		column(stool+Vector3.UP*.39,.27,.25,.102,color,10)
		column(stool+Vector3.UP*.19,.052,.050,.35,METRO_DEEP,8)

func cafe_chairs(p: Vector3,yaw: float,count: int,color: Color) -> void:
	var frame := Basis(Vector3.UP,yaw)
	for i in count:
		outdoor_table(p+frame*Vector3(i*2.85,0,0),yaw,color)
		if i%2==0:
			umbrella(p+frame*Vector3(i*2.85,.54,.35),color,.93)
