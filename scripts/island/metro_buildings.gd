extends "res://scripts/island/urban_landscape.gd"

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
func assemble() -> void:
	super.assemble()
	complete_blocks()
	flush()
	flush_metro_sectors()

func flush_metro_sectors() -> void:
	for sector: Vector2i in scene_sectors:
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
					batch.set_instance_custom_data(i,Color(float(item[2])/float(Finish.GLAZING),0,0))
			var display := MultiMeshInstance3D.new()
			display.multimesh = batch
			if key[2]:
				display.material_override = scenery_finish(Finish.PAINT,Color.WHITE,true)
			if not key[1]:
				display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if key[3]>0.0:
				display.visibility_range_end = key[3]
				display.visibility_range_end_margin = 15.0 if key[3]!=pine_lod_distance() else 0.0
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
	var finish := material_finish(mesh,color)
	if mesh is ArrayMesh and mesh in crowns:
		batch_scenery(mesh,pose,color,casts_shadow(dimensions),true,pine_lod_distance(),finish)
		batch_scenery(distant_crown,pose,color,false,true,0.0,finish,pine_lod_distance())
		return
	var largest := dimensions[dimensions.max_axis_index()]
	if mesh==palm_canopy or mesh==palm_trunk:
		largest *= 4.5
	var range_end := 104.0 if largest<1.4 else (207.0 if largest<4.2 else 0.0)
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
			polygon = PackedVector2Array([Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)])
		1:
			polygon = PackedVector2Array([Vector2(-.5,-.33),Vector2(-.35,-.5),Vector2(.37,-.5),Vector2(.5,-.36),Vector2(.5,.36),Vector2(.34,.5),Vector2(-.38,.5),Vector2(-.5,.36)])
		2:
			for i in 12:
				polygon.append(Vector2.from_angle(PI/12+i*TAU/12)*.5)
		3:
			polygon = PackedVector2Array([Vector2(-.5,-.44),Vector2(.47,-.5),Vector2(.5,.14),Vector2(.12,.50),Vector2(-.40,.42),Vector2(-.50,.12)])
		4:
			polygon = PackedVector2Array([Vector2(-.5,-.5),Vector2(.43,-.5),Vector2(.5,.08),Vector2(.29,.50),Vector2(-.5,.45)])
		_:
			polygon = PackedVector2Array([Vector2(-.5,-.5),Vector2(.46,-.5),Vector2(.50,.22),Vector2(.12,.22),Vector2(.12,.50),Vector2(-.50,.5)])
	return polygon

func elevation(shape: int, style: int, palette: int) -> Mesh:
	var key := Vector3i(shape,style,palette)
	if elevation_meshes.has(key):
		return elevation_meshes[key]
	var outline := profile(shape)
	var wall_color: Color = METRO_WALLS[palette]
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/island_building.gdshader")
	material.set_shader_parameter("wall",wall_color)
	var ocean := palette in [District.OCEAN,District.MARINA]
	material.set_shader_parameter("glass", Color("#5bafba") if ocean else Color("#3888b8"))
	material.set_shader_parameter("pattern",style/4.0)
	material.set_shader_parameter("glazing",[.45,.66,.42,.55,.73][style])
	material.set_shader_parameter("curtain",palette in [District.FINANCIAL,District.OCEAN] and style in [1,3,4])
	material.set_shader_parameter("masonry",palette in [District.MARKET,District.CANAL,District.SERVICE])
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

func building_volume(p: Vector3,dims: Vector3,yaw: float,shape: int, style: int,district: int) -> void:
	var mesh := elevation(shape,style,district)
	var pose := Transform3D(Basis(Vector3.UP,yaw).scaled_local(dims),p)
	batch_scenery(mesh,pose,Color.WHITE,not lean_rendering,false,0.0)

func shop_name(district: int,index: int) -> String:
	var names: Array = SHOP_GROUPS[district]
	return names[index%names.size()]

func street_building(p: Vector3,dims: Vector2,floors: int,yaw: float,district: int,style: int,shops: int) -> void:
	var accent: Color = RETAIL_COLORS[(district*4+style)%RETAIL_COLORS.size()]
	var weight := .15 if district==District.FINANCIAL else (.42 if district==District.OCEAN else .25)
	var color: Color = METRO_WALLS[district].lerp(accent,weight*float(style%5)/4.0)
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	var w := dims.x
	var d := dims.y
	var h := 4.12+maxf(0,floors-1)*3.28
	var foundation := color.darkened(.24)
	box(t*Vector3(0,-.55,0),Vector3(w+.62,1.48,d+.60),foundation,false,yaw)
	# The base stays orthogonal to the pedestrian edge. Rooflines and upper
	# volume changes are large enough to read across a block.
	box(t*Vector3(0,1.93,0),Vector3(w,3.86,d),color,true,yaw)
	if h>4.18:
		var upper_width := w*(.76 if style%6==0 else .98)
		var upper_depth := d*(.81 if style%6==0 else .99)
		var upper := t*Vector3(0,3.85,-.37 if style%3==0 else 0)
		building_volume(upper,Vector3(upper_width,h-3.85,upper_depth),yaw,(style%5 if floors>3 else 0),style%5,district)
		box_collision(t*Vector3(0,(h+3.85)*.5,-.37 if style%3==0 else 0),Vector3(upper_width,h-3.85,upper_depth),t.basis)
	else:
		box(t*Vector3(0,3.98,0),Vector3(w+.46,.22,d+.48),METRO_LIGHT,false,yaw)
	box(t*Vector3(0,3.81,d*.5+.15),Vector3(w+.23,.31,.36),color.lightened(.20),false,yaw)
	var size_factor := d*.24
	if floors>=2:
		if style%7==3:
			box(t*Vector3(-w*.26,h+.32,-size_factor),Vector3(w*.42,.65,size_factor*1.3),METRO_LEAF,false,yaw)
			if not lean_rendering:
				box(t*Vector3(-w*.28,h+.73,-size_factor),Vector3(w*.23,.20,size_factor*.8),POOL,false,yaw)
		elif style%3==0:
			box(t*Vector3(w*.25,h+.88,-size_factor),Vector3(3.55,1.52,3.20),METRO_ROOF,false,yaw)
		else:
			box(t*Vector3(0,h+.2,0),Vector3(w*.93,.37,d*.93),color.darkened(.12),false,yaw)
	if district in [District.HILLS,District.MARINA] and style%4==0:
		roof_wings(t,h,w,d,color)
	street_elevation_trim(t,Vector3(w,h,d),color,accent,style,district)
	return_facades(t,Vector2(w,d),color,style,shops>0)
	if shops>0:
		shop_row(t,w,d*.5,shops,district,style)
	else:
		home_entry(t,w,d,style,color)
	if not lean_rendering:
		rear_services(t,w,d,style)
	record("Edificio "+str(district)+"/"+str(style%7),&"edificio",p)
	record("Fondazioni, attici e ingressi",&"dettaglio",p)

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

func roof_wings(t: Transform3D,h: float,w: float,d: float,color: Color) -> void:
	for side in [-1,1]:
		var roof := t.basis*Basis(Vector3.BACK,side*.14)
		piece(cube,t*Vector3(side*w*.24,h+.38,0),Vector3(w*.535,.23,d+.82),color.darkened(.32),roof)

func shop_row(t: Transform3D,width: float,front: float,count: int,district: int,style: int) -> void:
	var start := -width*.5
	var yaw := t.basis.get_euler().y
	var bay_w := width/count
	for i in count:
		var x := start+(i+.5)*bay_w
		var accent: Color = RETAIL_COLORS[(district*4+style+i*5)%RETAIL_COLORS.size()]
		var threshold := t*Vector3(x,.045,front+.31)
		var frame := t.translated_local(Vector3(x,0,front+.03))
		var type := (style+i*3+district)%6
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
		var name_value := shop_name(district,style+floori(absf(t.origin.x*.37+t.origin.z*.19))+i*5)
		var letters := minf(.28,bay_w*.73/maxi(8,name_value.length())*1.6)
		lettering(name_value,frame*Vector3(0,3.22,.28),letters,WHITE,yaw)
		if type in [0,1,4]:
			awning(frame*Vector3(0,2.91,.94),bay_w*.91,yaw,accent,type==1 or district==District.OCEAN)
		elif type==5:
			box(frame*Vector3(0,3.06,1.09),Vector3(bay_w*.94,.22,2.05),accent.lightened(.12),false,yaw)
			beam(frame*Vector3(-bay_w*.38,3.65,0),frame*Vector3(-bay_w*.38,3.19,1.92),.041,METRO_DEEP)
			beam(frame*Vector3(bay_w*.38,3.65,0),frame*Vector3(bay_w*.38,3.19,1.92),.041,METRO_DEEP)
		box(threshold,Vector3(bay_w*.96,.095,.64),METRO_PAVERS,false,yaw)
		if i%2==0 and type!=2 and not lean_rendering:
			var side := bay_w*.38
			box(frame*Vector3(side,.32,1.01),Vector3(.34,.62,.34),METRO_PAVERS,false,yaw)
			shrub(frame*Vector3(side,.66,1.01),.44)
		shopfronts.append({"name":name_value,"district":district,"position":threshold})
		record("Vetrina "+name_value,&"negozio",threshold)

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
		bench(t*Vector3(2,.03,d*.5+1.6),yaw)
	else:
		broadleaf(t*Vector3(w*.42,.05,d*.5+2.55),.66)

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

func tower_profile(p: Vector3,dims: Vector2,total_height: float,yaw: float,district: int,style: int) -> void:
	var w := dims.x
	var d := dims.y
	var h := total_height
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	var color: Color = METRO_WALLS[district]
	var plinth_h := 7.7 if h>65 else 5.1
	var coastal := district in [District.OCEAN,District.MARINA]
	box(t*Vector3(0,plinth_h*.5-.17,0),Vector3(w,plinth_h+.34,d),color,true,yaw)
	shop_row(t,w,d*.5,maxi(3,roundi(w/6.1)),district,style)
	return_facades(t,Vector2(w,d),color,style,true)
	box(t*Vector3(0,plinth_h+.08,0),Vector3(w+.62,.65,d+.81),METRO_LIGHT,false,yaw)
	var shaft_h := h-plinth_h
	var tier_p := t*Vector3(0,plinth_h,0)
	var shaft_w := w*(.76+.045*(style%3))
	var shaft_d := d*(.70+.06*(style%3))
	var form := style%6
	if coastal:
		form = [2,1,3,2,4,1][style%6]
	var shaft_yaw := yaw+(.11 if style%3==2 else 0.0)
	var type_color := district
	if not coastal and style%5==2:
		type_color = District.CIVIC
	var lower := shaft_h*([1.0,.785,.61,.90,.77,.71][style%6] as float)
	building_volume(tier_p,Vector3(shaft_w,lower,shaft_d),shaft_yaw,form,style%5,type_color)
	var inset := .86 if form in [1,2,3] else .95
	box_collision(tier_p+Vector3.UP*(lower*.5),Vector3(shaft_w*inset,lower,shaft_d*inset),Basis(Vector3.UP,shaft_yaw))
	if lower<shaft_h-.2:
		var step_position := tier_p+Vector3.UP*lower+t.basis*Vector3(-shaft_w*.09,0,shaft_d*.05)
		var upper := shaft_h-lower
		building_volume(step_position,Vector3(shaft_w*.69,upper,shaft_d*.69),shaft_yaw-.055*(style%3), (form+1)%5,(style+1)%5,type_color)
		box_collision(step_position+Vector3.UP*upper*.5,Vector3(shaft_w*.57,upper,shaft_d*.59),Basis(Vector3.UP,shaft_yaw))
		box(t*Vector3(0,plinth_h+lower+.015,0),Vector3(shaft_w*.91,.15,shaft_d*.83),METRO_LIGHT,false,yaw)
	if coastal:
		coastal_balconies(Transform3D(Basis(Vector3.UP,shaft_yaw),tier_p),shaft_w,shaft_d,lower,style,form)
	elif style%3==1:
		for side in [-1,1]:
			box(t*Vector3(shaft_w*.35*side,(plinth_h+lower*.5),shaft_d*.411),
				Vector3(.39,lower+.41,.62),color.lightened(.26),false,yaw)
		if h>95.0:
			feature_bracing(t,shaft_w,shaft_d,plinth_h,lower,.31 if h>125.0 else .19)
	elif style%3==2:
		for i in range(1, floori(lower/9.84)):
			box(t*Vector3(0,plinth_h+i*9.84,shaft_d*.482),Vector3(shaft_w*.89,.21,.65),METRO_LIGHT,false,yaw)
	var roof := t*Vector3(-shaft_w*.08,h+.21,-shaft_d*.10)
	if style%7==5:
		column(roof+Vector3.UP*.1,5.25,4.92,1.04,METRO_ROOF,14)
		column(roof+Vector3.UP*.65,4.48,4.48,.10,METRO_LIGHT,20)
		beam(roof+Vector3(-3.2,.72,0),roof+Vector3(3.2,.72,0),.15,METRO_DEEP)
		beam(roof+Vector3(0,.72,-3.2),roof+Vector3(0,.72,3.2),.15,METRO_DEEP)
	elif style%7==1 or h>128:
		var antenna := 5.9+fmod(h,17.1)
		column(roof+Vector3.UP*antenna*.5,.34,.15,antenna,METRO_LIGHT,8)
		if h>135.0:
			column(roof+Vector3.UP*antenna,.38,.38,.37,Color("#ce6f5c"),8)
	elif coastal and not lean_rendering:
		box(roof,Vector3(shaft_w*.38,.41,shaft_d*.22),METRO_LIGHT,false,yaw)
		box(roof+Vector3.UP*.25,Vector3(shaft_w*.32,.085,shaft_d*.17),POOL,false,yaw)
	else:
		box(roof+Vector3.UP*1.05,Vector3(shaft_w*.31,2.1,shaft_d*.29),color.darkened(.17),false,yaw)
	tower_inventory.append({"height":h,"profile":form,"district":district,"position":p})
	record("Torre con podio e coronamento "+str(form),&"edificio",p)
	record("Facciata, terrazza e piano commerciale",&"dettaglio",p)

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

func coastal_balconies(shaft: Transform3D,w: float,d: float,h: float,style: int,form: int) -> void:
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
	var spacing := 6.56 if lean_rendering else 3.28
	var rail := Color("#8da8ae")
	for i in range(1, floori(h/spacing)):
		var y := i*spacing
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
