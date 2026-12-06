extends "res://scripts/island/metro_districts.gd"

# Back lots complete each neighbourhood in the direction of its local streets.
# Coastal, hillside and canal blocks use a different grain and building program.
const BLOCKS := [
	[Vector2(-1376,-574),Vector2(184,104),-.28,District.MARKET],
	[Vector2(-1571,-421),Vector2(119,208),-.29,District.MARKET],
	[Vector2(-1519,-218),Vector2(112,130),.53,District.RAIL],
	[Vector2(-1130,-481),Vector2(274,122),.22,District.FINANCIAL],
	[Vector2(-1159,-272),Vector2(249,125),.37,District.CIVIC],
	[Vector2(-1027,-104),Vector2(274,149),-.26,District.RAIL],
	[Vector2(-1240,41),Vector2(184,124),.32,District.RAIL],
	[Vector2(-814,-295),Vector2(180,198),.42,District.MARKET],
	[Vector2(-728,-502),Vector2(166,112),-.41,District.CANAL],
	[Vector2(-1188,140),Vector2(210,144),.30,District.HILLS],
	[Vector2(-944,233),Vector2(234,146),-.24,District.HILLS],
	[Vector2(-1230,618),Vector2(268,164),.51,District.HILLS],
	[Vector2(-1050,824),Vector2(156,142),-.35,District.HILLS],
	[Vector2(-763,765),Vector2(168,167),.48,District.HILLS],
	[Vector2(-484,690),Vector2(181,196),-.46,District.SERVICE],
	[Vector2(298,560),Vector2(135,184),.19,District.CANAL],
	[Vector2(587,618),Vector2(182,185),-.43,District.CANAL],
	[Vector2(363,922),Vector2(196,140),.49,District.CANAL],
	[Vector2(676,131),Vector2(189,156),.27,District.HILLS],
	[Vector2(877,225),Vector2(164,132),-.41,District.LIDO],
	[Vector2(1164,606),Vector2(221,156),.30,District.OCEAN],
	[Vector2(1268,815),Vector2(231,156),.37,District.OCEAN],
	[Vector2(1481,866),Vector2(91,182),.27,District.MARINA],
	[Vector2(1201,991),Vector2(194,98),.47,District.MARINA],
	[Vector2(825,916),Vector2(173,138),-.42,District.MARINA],
	[Vector2(658,1034),Vector2(145,131),.18,District.LIDO],
	[Vector2(-1185,-727),Vector2(173,80),.20,District.SERVICE],
	[Vector2(-490,-783),Vector2(175,63),.48,District.LIDO],
	[Vector2(81,-766),Vector2(170,69),-.31,District.LIDO],
	[Vector2(274,-718),Vector2(133,79),.39,District.HILLS],
	[Vector2(274,-241),Vector2(164,147),.43,District.HILLS],
	[Vector2(-302,-473),Vector2(173,147),-.34,District.HILLS],
	[Vector2(-1381,-707),Vector2(91,58),.39,District.RAIL],
	[Vector2(-1008,-696),Vector2(115,62),-.16,District.FINANCIAL],
	[Vector2(-747,-663),Vector2(129,56),.23,District.MARKET],
	[Vector2(-657,25),Vector2(119,87),-.44,District.HILLS],
	[Vector2(-867,539),Vector2(107,90),.43,District.HILLS],
	[Vector2(419,356),Vector2(100,58),.42,District.CANAL],
	[Vector2(1474,670),Vector2(92,78),-.17,District.MARINA],
	[Vector2(1056,527),Vector2(82,73),.31,District.OCEAN],
]

var block_rng := RandomNumberGenerator.new()
var parcels_by_cell := {}
var infill_buildings: Array[Vector3] = []
var inner_courts: Array[Dictionary] = []

func complete_blocks() -> void:
	block_rng.seed = 789348
	for area in reserved_lots:
		index_parcel(area)
	for entry in BLOCKS:
		await world_slice()
		var middle: Vector2 = entry[0]
		var radius: Vector2 = entry[1]
		var angle: float = entry[2]
		var ward: int = entry[3]
		interior_block(middle,radius,angle,ward)
	finish_courts()

func index_parcel(bounds: Rect2) -> void:
	var start := (bounds.position/42.0).floor()
	var end := (bounds.end/42.0).floor()
	for y in range(int(start.y),int(end.y)+1):
		for x in range(int(start.x),int(end.x)+1):
			var cell := Vector2i(x,y)
			if not parcels_by_cell.has(cell):
				parcels_by_cell[cell] = []
			parcels_by_cell[cell].append(bounds)

func intersects_parcel(bounds: Rect2) -> bool:
	var start := (bounds.position/42.0).floor()
	var end := (bounds.end/42.0).floor()
	for y in range(int(start.y),int(end.y)+1):
		for x in range(int(start.x),int(end.x)+1):
			var cell := Vector2i(x,y)
			if not parcels_by_cell.has(cell):
				continue
			for occupied: Rect2 in parcels_by_cell[cell]:
				if bounds.intersects(occupied):
					return true
	return false

func reserve_back_lot(center: Vector2, dimensions: Vector2, yaw: float, max_grade: float) -> bool:
	var h := ground(center)
	if h<1.02 or (center.y>12 and absf(center.x-canal_x(center.y))<67):
		return false
	var bounds := Rect2(center,Vector2.ZERO)
	for corner in [Vector2(-.5,-.5),Vector2(-.5,.5),Vector2(.5,.5),Vector2(.5,-.5)]:
		bounds = bounds.expand(center+(dimensions*corner).rotated(-yaw))
	var clearance := bounds.grow(2.2)
	if intersects_parcel(clearance):
		return false
	for spot in road_keep_clear:
		if bounds.grow(7).has_point(spot):
			return false
	for p in [bounds.position,bounds.end,Vector2(bounds.position.x,bounds.end.y),Vector2(bounds.end.x,bounds.position.y),center]:
		if absf(ground(p)-h)>max_grade or not away_from_road(p,9.45):
			return false
	for route in walking_routes:
		for i in range(0,route.size(),4):
			if bounds.grow(4.0).has_point(route[i]):
				return false
	index_parcel(bounds)
	reserved_lots.append(bounds)
	return true

func interior_block(middle: Vector2,radius: Vector2,angle: float,ward: int) -> void:
	var step := Vector2(26,30) if ward in [District.HILLS,District.LIDO] else Vector2(23,28)
	var is_service := ward==District.SERVICE
	if is_service:
		step = Vector2(41,49)
	var ny := floori(radius.y/step.y)
	var nx := floori(radius.x/step.x)
	for r in range(-ny,ny+1):
		for c in range(-nx,nx+1):
			var local := Vector2((c+.43*float(r%2))*step.x,r*step.y)
			local += Vector2(block_rng.randf_range(-4.1,4.1),block_rng.randf_range(-4.6,4.6))
			if (local/radius).length_squared()>1.0:
				continue
			var center := middle+local.rotated(angle)
			if (r+2*c)%11==0 and ward!=District.SERVICE:
				inner_courts.append({"position":center,"yaw":-angle,"ward":ward})
				continue
			var yaw := -angle+block_rng.randf_range(-.087,.087)+(PI if r%2==0 else 0.0)
			var dimensions := Vector2(block_rng.randf_range(14.5,23.5),block_rng.randf_range(12.4,22.0))
			var compact := ward in [District.HILLS,District.LIDO]
			if compact:
				dimensions = Vector2(block_rng.randf_range(9.8,16.9),block_rng.randf_range(10.2,17.2))
			elif is_service:
				dimensions *= 1.30
			if not reserve_back_lot(center,dimensions+Vector2(3.0,3.8),yaw,3.0 if compact else 1.45):
				continue
			var point := at(center)
			var style := block_rng.randi_range(0,47)
			if compact and point.y>4.5:
				terrace_house(point,dimensions,yaw,style)
				retaining_garden(point,dimensions,yaw,style)
			elif is_service:
				service_building(point,dimensions,yaw,style)
			elif compact:
				street_building(point,dimensions,1+style%3,yaw,ward,style,0)
				retaining_garden(point,dimensions,yaw,style)
			else:
				var floors := 2+style%4
				if ward in [District.FINANCIAL,District.OCEAN]:
					floors += 2+style%5
				street_building(point,dimensions,floors,yaw,ward,style,0)
				inner_frontage(point,dimensions,yaw,style,ward)
			infill_buildings.append(point)
	flush()

func retaining_garden(p: Vector3,dims: Vector2,yaw: float,style: int) -> void:
	var pose := Transform3D(Basis(Vector3.UP,yaw),p)
	var color := METRO_WALLS[District.HILLS].lightened(.20)
	var width := dims.x*.80
	for side in [-1,1]:
		var place := pose*Vector3(width*.54*side,.0,dims.y*.35)
		var base := at(planar(place))
		box(base+Vector3.UP*.43,Vector3(.32,.85,dims.y*.49),color,false,yaw)
		if side==1:
			var tree := at(planar(pose*Vector3(width*.63,0,dims.y*.43)))
			if ground(planar(tree))>.88:
				broadleaf(tree,.84+float(style%5)*.11)
	front_path(pose,dims,.99,METRO_PAVERS)
	record("Giardino terrazzato con accesso a piedi",&"dettaglio",p)

func inner_frontage(p: Vector3,dims: Vector2,yaw: float,style: int,ward: int) -> void:
	var pose := Transform3D(Basis(Vector3.UP,yaw),p)
	front_path(pose,dims,1.0,METRO_PAVERS.lightened(.10))
	var v := pose*Vector3(-dims.x*.35,0,dims.y*.5+1.5)
	var base := at(planar(v))
	if style%3==0:
		flower_box(base,Vector2(2.45,1.39),yaw)
		broadleaf(base,1.12)
	elif ward==District.OCEAN or ward==District.MARINA:
		palm(base,1.04+style%3*.15)
	else:
		bench(base,yaw)
		if style%2==0:
			bicycle_racks(base+pose.basis.x*2.7,yaw)
	record("Accesso residenziale, pavimentazione e arredo di corte",&"dettaglio",base)

func front_path(pose: Transform3D,dims: Vector2,extension: float,color: Color) -> void:
	var polygon := PackedVector2Array()
	for corner in [Vector2(-.48,.46),Vector2(.48,.46),Vector2(.57,.50+extension/dims.y),Vector2(-.57,.50+extension/dims.y)]:
		polygon.append(planar(pose*Vector3(corner.x*dims.x,0,corner.y*dims.y)))
	ground_patch(polygon,.126,color)

func service_building(p: Vector3,dims: Vector2,yaw: float,style: int) -> void:
	var pose := Transform3D(Basis(Vector3.UP,yaw),p)
	var width := dims.x
	var depth := dims.y
	var h := 4.5+(style%4)*1.3
	var tint: Color = METRO_WALLS[District.SERVICE].lerp(METRO_WALLS[District.RAIL],float(style%4)*.26)
	box(p+Vector3.UP*h*.5,Vector3(width,h,depth),tint,true,yaw)
	for side in [-1,1]:
		var q := pose*Vector3(width*.23*side,h+.36,0)
		var basis := pose.basis.rotated(pose.basis.z,.13*side)
		piece(cube,q,Vector3(width*.55,.40,depth+.78),METRO_ROOF,basis)
	var offset := depth*.5
	for i in 2:
		var lane := pose.translated_local(Vector3((i-.5)*width*.42,0,offset))
		shop_shutter(lane,width*.32,style)
		if i==0:
			lettering(["RIVA LOGISTICA","STUDIO COSTA","LAB 24","OFFICINA PACIFIC"][style%4],lane*Vector3(0,3.98,.49),.25,METRO_LIGHT,yaw)
	front_path(pose,dims,2.4,Color("#b6ab9a"))
	record("Capannone di retrovia con due accessi di carico",&"edificio",p)
	record("Baie, copertura e piazzale di servizio",&"dettaglio",p)

func shop_shutter(pose: Transform3D,width: float,style: int) -> void:
	var yaw := pose.basis.get_euler().y
	box(pose*Vector3(0,1.78,.07),Vector3(width,3.55,.18),METRO_DEEP,false,yaw)
	for i in 8:
		box(pose*Vector3(0,.34+i*.40,.179),Vector3(width*.90,.355,.065),METRO_ROOF.lightened(float((style+i)%2)*.11),false,yaw)
	for side in [-1,1]:
		box(pose*Vector3(width*.49*side,.73,.75),Vector3(.23,1.46,.22),Color("#be961e"),false,yaw)

func finish_courts() -> void:
	for i in inner_courts.size():
		var entry: Dictionary = inner_courts[i]
		var p: Vector2 = entry.position
		var yaw: float = entry.yaw
		var width := 13.0+float(i%4)*1.2
		if not reserve_back_lot(p,Vector2(width+2.5,13.2),yaw,1.8):
			continue
		var base := at(p)
		var pose := Transform3D(Basis(Vector3.UP,yaw),base)
		var outline := PackedVector2Array()
		for q in [Vector2(-.50,-.45),Vector2(.38,-.50),Vector2(.53,.19),Vector2(.40,.47),Vector2(-.50,.50)]:
			outline.append(planar(pose*Vector3(q.x*width,0,q.y*11.0)))
		ground_patch(outline,.15,METRO_PAVERS.lightened(.12) if i%3 else Color("#a07657"))
		for side in [-1,1]:
			var edge := pose*Vector3(width*.32*side,0,2.8)
			var q := at(planar(edge))+Vector3.UP*.145
			bench(q,yaw+PI)
			broadleaf(q-pose.basis.z*1.6,.95+float(i%3)*.10)
		match i%4:
			0:
				for t in [-2.7,2.7]:
					outdoor_table(pose*Vector3(t,.16,-1.47),yaw,RETAIL_COLORS[entry.ward])
			1:
				bicycle_racks(pose*Vector3(0,.16,-1.75),yaw)
				flower_box(pose*Vector3(0,.17,2.25),Vector2(3.7,1.34),yaw)
			2:
				pavilion(pose*Vector3(0,.16,-.70),yaw,entry.ward,i%6)
			3:
				column(base+Vector3.UP*.39,1.3,1.32,.52,METRO_LIGHT,12)
				column(base+Vector3.UP*.63,1.16,1.17,.064,POOL,12)
		record("Corte interna pavimentata e accessibile",&"struttura",base)
		record("Alberi, sedute e attività della corte",&"dettaglio",base)
	flush()
