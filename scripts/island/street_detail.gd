extends "res://scripts/island/region.gd"

const BRIGHT_CONCRETE := Color("#c4bcb0")
const SHOP_FRONT := Color("#33515d")
const CURB := Color("#beb8ae")
const SHOP_COLORS := [Color("#b99575"),Color("#bdac99"),Color("#a8b7b6"),Color("#cab592"),Color("#9a7062"),Color("#a5aa91")]
const BUILDING_CLEARANCE := 3.1
const CREEK_OFFSET := Vector3(1032,1.4,-282)

var reserved_lots: Array[Rect2] = []
var road_keep_clear: Array[Vector2] = []
var zone_rng := RandomNumberGenerator.new()

const RESERVATION_CELL := 44.0
var reservation_cells: Dictionary = {}
var indexed_reservations := 0

func update_reservation_index() -> void:
	# All producers append; index the tail before reading any query.
	while indexed_reservations<reserved_lots.size():
		var box:=reserved_lots[indexed_reservations]
		var first:=Vector2i((box.position/RESERVATION_CELL).floor())
		var last:=Vector2i((box.end/RESERVATION_CELL).floor())
		for x in range(first.x,last.x+1):
			for y in range(first.y,last.y+1):
				var cell:=Vector2i(x,y)
				if not reservation_cells.has(cell):
					reservation_cells[cell]=[]
				reservation_cells[cell].append(indexed_reservations)
		indexed_reservations+=1

func reservation_hits(area: Rect2) -> bool:
	update_reservation_index()
	var first:=Vector2i((area.position/RESERVATION_CELL).floor())
	var last:=Vector2i((area.end/RESERVATION_CELL).floor())
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var cell:=Vector2i(x,y)
			if not reservation_cells.has(cell): continue
			for i: int in reservation_cells[cell]:
				if area.intersects(reserved_lots[i]): return true
	return false

func reservation_has_point(point: Vector2, margin: float) -> bool:
	update_reservation_index()
	var reach:=Vector2.ONE*maxf(0.0,margin)
	var first:=Vector2i(((point-reach)/RESERVATION_CELL).floor())
	var last:=Vector2i(((point+reach)/RESERVATION_CELL).floor())
	for x in range(first.x,last.x+1):
		for y in range(first.y,last.y+1):
			var cell:=Vector2i(x,y)
			if not reservation_cells.has(cell): continue
			for i: int in reservation_cells[cell]:
				if reserved_lots[i].grow(margin).has_point(point): return true
	return false

func assemble() -> void:
	set_meta(&"dedicated_radome",true)
	await super.assemble()
	zone_rng.seed = 751402
	for shape: CollisionShape3D in solid.get_children():
		if shape.shape is BoxShape3D:
			var dimensions: Vector3 = shape.shape.size
			if minf(dimensions.x,dimensions.z)>2.0 and dimensions.y>1.0:
				reserved_lots.append(Rect2(Vector2(shape.position.x,shape.position.z)-Vector2(dimensions.x,dimensions.z)*.5,
					Vector2(dimensions.x,dimensions.z)))
	for spot in [Vector2(-1640,-910),Vector2(-1708,-940),Vector2(669,-586),
			Vector2(-472,552),Vector2(-237,-950),Vector2(1240,-366),
			Vector2(1210,-532),Vector2(310,623),Vector2(806,-598)]:
		reserved_lots.append(Rect2(spot-Vector2(35,31),Vector2(70,62)))
	for entry in get_parent().get_parent().REGION_PARKING:
		road_keep_clear.append(Vector2(entry.x,entry.z))
	civic_street()
	industrial_lane()
	terminal_forecourt()
	runway_approach()
	forest_closeup()
	beach_approach()
	await infill_routes()
	populate_open_districts()

func raw_height(p: Vector2) -> float:
	var height := super.raw_height(p)
	var center := Vector2(CREEK_OFFSET.x,CREEK_OFFSET.z)+POOL_CENTER
	var radius := ((p-center)/POOL_RADII).length()
	if radius<1.10:
		var basin := CREEK_OFFSET.y-2.1*(1.0-smoothstep(.72,1.10,radius))
		return minf(height,basin)
	var promenade := (1.0-smoothstep(29.0,66.0,absf(p.x+237.0)))*smoothstep(-952.0,-925.0,p.y)*(1.0-smoothstep(-904.0,-883.0,p.y))
	return height+promenade*1.38

func level_lot(point: Vector2, width: float, depth: float, yaw: float) -> bool:
	var margin := Vector2(width,depth)*.5
	var rect := Rect2(point,Vector2.ZERO)
	var height := ground(point)
	for corner in [Vector2(-margin.x,-margin.y),Vector2(margin.x,-margin.y),
			Vector2(-margin.x,margin.y),margin]:
		var place: Vector2 = point+corner.rotated(-yaw)
		if absf(ground(place)-height)>2.0 or not away_from_road(place,10.6):
			return false
		rect = rect.expand(place)
	if height<.85 or not away_from_road(point,12.0):
		return false
	for parking in road_keep_clear:
		if rect.grow(6.0).has_point(parking):
			return false
	# Keep the original districts, camera approaches and escape routes clear.
	if reservation_hits(rect.grow(BUILDING_CLEARANCE)):
		return false
	for route in walking_routes:
		var step := 7
		for i in range(0,route.size(),step):
			if rect.grow(5).has_point(route[i]):
				return false
	if point.y>20 and absf(point.x-canal_x(point.y))<76:
		return false
	reserved_lots.append(rect)
	return true

func infill_routes() -> void:
	for i in MAIN_ROADS.size():
		var route := MAIN_ROADS[i] as Array
		var carry := 15.0
		for j in route.size()-1:
			var a: Vector2 = route[j]
			var b: Vector2 = route[j+1]
			var vector := b-a
			var heading := vector.normalized()
			var perpendicular := heading.orthogonal()
			var span := vector.length()
			while carry<span-13:
				var p := a+heading*carry
				var kind := frontage_kind(p)
				for side in [-1,1]:
					var normal: Vector2 = perpendicular*side
					var yaw := -normal.angle_to(Vector2.UP)
					if not away_from_road(p+normal*10,8.0):
						continue
					var neighbor := p+normal*30.0
					if kind==0 or (kind==3 and zone_rng.randf()<.57):
						verge_tree(p+normal*14.5,zone_rng.randf_range(.85,1.35),kind==0)
					else:
						var width := zone_rng.randf_range(12.0,24.0)
						var depth := zone_rng.randf_range(12.0,23.0)
						if level_lot(neighbor,width+6,depth+6,yaw):
							build_front(at(neighbor),Vector2(width,depth),yaw,kind)
							lamp(at(p+normal*9.7),yaw-PI*.5)
				carry += zone_rng.randf_range(24.0,37.0)
			carry = maxf(14.0,carry-span)
			flush()

func frontage_kind(p: Vector2) -> int:
	if p.y< -750 and p.x< -1100:
		return 4
	if p.x< -630 and p.y<435:
		return 1
	if p.y< -645 or (p.x>1040 and p.y<80):
		return 0
	if p.y>560 and p.x>650:
		return 2
	return 3

func verge_tree(point: Vector2, scale_value: float, evergreen: bool) -> void:
	var p := at(point)
	if p.y<SEA_LEVEL+.7 or not away_from_road(point,8.7):
		return
	if evergreen:
		pine(p,scale_value*1.6,zone_rng.randf())
		if zone_rng.randf()<.48:
			crag(p+Vector3(.8,.33,.2),Vector3(1.6,1.2,1.7),ROCK,zone_rng.randf())
	else:
		broadleaf(p,scale_value)

func build_front(p: Vector3, footprint: Vector2, yaw: float, category: int) -> void:
	var w := footprint.x
	var d := footprint.y
	var medium := category==1 or category==2
	var industrial := category==4
	if medium and (zone_rng.randi()%14)==0:
		var style := ["large","medium","small"][zone_rng.randi_range(0,2)] as String
		pack_piece(style,p,Vector3(w,14+zone_rng.randf()*9,d),yaw,true)
		record("Isolato Downtown City MegaKit",&"edificio",p)
		record("Facciata modulare del kit",&"dettaglio",p)
		return
	var color: Color = SHOP_COLORS[zone_rng.randi_range(0,SHOP_COLORS.size()-1)]
	if category==2:
		color = PASTELS[zone_rng.randi_range(0,3)].lerp(PALE,.42)
	var pose := Transform3D(Basis(Vector3.UP,yaw),p)
	var floors := 2+zone_rng.randi_range(0,3) if medium else 1+zone_rng.randi_range(0,1)
	var height := float(floors)*3.08
	var cap := Color("#726d67") if industrial else color.darkened(.22)
	box(pose*Vector3(0,-.55,0),Vector3(w+.55,1.5,d+.75),CURB,true,yaw)
	box(pose*Vector3(0,height*.5,0),Vector3(w,height,d),color,true,yaw)
	box(pose*Vector3(0,height+.15,0),Vector3(w+.52,.30,d+.60),cap,false,yaw)
	box(pose*Vector3(0,.02,d*.5+1.5),Vector3(w+.7,.15,3.8),BRIGHT_CONCRETE,false,yaw)
	box(pose*Vector3(0,1.52,d*.5+.045),Vector3(w*.86,2.52,.11),SHOP_FRONT,false,yaw)
	for bay in 4:
		var x := w*((bay+.5)/4.0-.5)
		var pane_color: Color = Color("#67828b") if bay!=2 else cap.darkened(.21)
		box(pose*Vector3(x,1.47,d*.5+.13),Vector3(w*.185,2.22,.13),pane_color,false,yaw)
		if bay==2:
			box(pose*Vector3(x+.55,1.24,d*.5+.24),Vector3(.09,.38,.085),BRIGHT_CONCRETE,false,yaw)
	if industrial:
		box(pose*Vector3(0,2.3,d*.5+.21),Vector3(w*.63,4.55,.18),METAL,false,yaw)
		for y in range(1,11):
			box(pose*Vector3(0,y*.40,d*.5+.325),Vector3(w*.63,.065,.09),METAL.lightened(.14),false,yaw)
	else:
		box(pose*Vector3(0,3.16,d*.5+.65),Vector3(w+.1,.30,1.55),color.darkened(.27),false,yaw)
	for floor_value in range(1,floors):
		var y := 1.48+floor_value*3.08
		for side in [-1,1]:
			for bay in 3:
				var x := w*((bay+.5)/3.0-.5)*.84
				box(pose*Vector3(x,y,side*(d*.5+.06)),Vector3(w*.205,1.42,.15),GLASS.darkened(.23),false,yaw)
				box(pose*Vector3(side*(w*.5+.06),y,x/w*d),Vector3(.15,1.42,d*.19),GLASS.darkened(.29),false,yaw)
		if category==2:
			box(pose*Vector3(0,y-.73,d*.5+.61),Vector3(w*.87,.25,1.37),PALE,false,yaw)
	var unit := pose*Vector3(-w*.26,height+.42,-d*.24)
	box(unit,Vector3(2.5,.9,1.55),METAL.lightened(.25),false,yaw)
	var title: String = ["OFFICINA","EMPORIO","MERCATO","SERVIZI","STUDIO","CAFFÈ","RICAMBI"][zone_rng.randi_range(0,6)]
	if medium and (zone_rng.randi()%5)==0:
		lettering(title,pose*Vector3(0,3.61,d*.5+.16),.47,PALE,yaw)
	record("Fronte stradale "+title,&"edificio",p)
	record("Accessi e vetrine",&"dettaglio",p)

func populate_open_districts() -> void:
	var spreads := [
		[Rect2(-1350,-585,364,420),25.0,1],
		[Rect2(-988,-618,360,485),35.0,1],
		[Rect2(-1362,273,475,560),38.0,3],
		[Rect2(488,-87,540,440),31.0,3],
		[Rect2(910,609,532,474),31.0,2],
		[Rect2(-574,310,360,580),42.0,4],
		[Rect2(177,395,257,414),41.0,4],
	]
	for spread in spreads:
		var area: Rect2 = spread[0]
		var step: float = spread[1]
		var mode: int = spread[2]
		for y in range(0,int(area.size.y),int(step)):
			for x in range(0,int(area.size.x),int(step)):
				var locate := area.position+Vector2(x,y)+Vector2(zone_rng.randf_range(-4,4),zone_rng.randf_range(-4,4))
				var w := zone_rng.randf_range(12,21)
				var d := zone_rng.randf_range(11,17)
				if level_lot(locate,w+6,d+6,0.0):
					var p := at(locate)
					if (x+y)%5==0:
						little_green(p)
					else:
						build_front(p,Vector2(w,d),0.0,mode)
			flush()

func little_green(p: Vector3) -> void:
	box(p+Vector3.UP*.046,Vector3(14,.14,11),Color("#838d67"))
	for x in [-4.6,4.6]:
		broadleaf(p+Vector3(x,.08,-2),1.12)
		bench(p+Vector3(x,.12,3.5))
	shrub(p+Vector3(1,.12,-4),1.8)
	record("Giardino fra gli isolati",&"struttura",p)

func civic_street() -> void:
	var p := Vector3(-1178,1.53,-326)
	for k in 6:
		var x := -1199.0+k*8.2
		for z in [-362.0,-315.0]:
			var edge := Vector3(x,1.54,z)
			planter(edge)
			if k%2==0:
				lamp(edge+Vector3(-1.6,0,-1.7),PI*.5)
				bench(edge+Vector3(1.7,0,1.4))
	for x in [-1200.5,-1153.5]:
		for z in [-348.0,-327.0]:
			broadleaf(Vector3(x,1.53,z),1.25)
	for k in 7:
		var x := -1187.0+k*2.35
		box(Vector3(x,1.526,-375),Vector3(1.07,.012,6.8),PALE)
	for k in 4:
		banner(Vector3(-1204.3+k*13.8,1.55,-368.7))
	var lot := at(Vector2(-1198,-345))
	for i in 3:
		pack_piece("atrium",lot+Vector3(-5.4,0,i*3.1-3.1),Vector3(2.85,3.8,.24),PI*.5)
	record("Portici, fontana e facciate della piazza",&"dettaglio",p)
	flush()

func banner(p: Vector3) -> void:
	column(p+Vector3.UP*2.6,.057,.055,5.15,METAL,8)
	box(p+Vector3(.32,4.52,0),Vector3(.74,.08,.08),METAL)
	box(p+Vector3(.36,3.94,0),Vector3(.65,1.16,.038),Color("#314c80"))
	box(p+Vector3(.36,3.39,.026),Vector3(.65,.058,.022),YELLOW)

func industrial_lane() -> void:
	var lane := Vector3(-450,1.40,598)
	slab(lane+Vector3(0,0,-10),14.7,43,ASPHALT)
	var west := Vector3(-464,1.41,592)
	var east := Vector3(-431,1.41,586)
	dock_warehouse(west,15,19,BRICK,"OFFICINE",PI*.5)
	dock_warehouse(east,20,20,BRICK.darkened(.11),"02",-PI*.5)
	reserved_lots.append(Rect2(-478,575,68,31))
	for y in range(3):
		var pipe_start := west+Vector3(7.7,.50+y*.56,-7.0)
		beam(pipe_start,pipe_start+Vector3(0,0,6.1),.093,Color("#6e7c84"))
		beam(pipe_start+Vector3(0,0,6.1),pipe_start+Vector3(0,.35,6.1),.093,METAL)
	for n in 3:
		pack_piece("brick_panel",Vector3(-454.45,3.9,590.3+n*2.7),Vector3(2.2,2.4,.39),PI*.5)
		pack_piece("brick_column",Vector3(-454.42,1.51,588.9+n*2.7),Vector3(.34,5.2,.35),PI*.5)
	pack_piece("brick_wall",Vector3(-431,1.46,569.5),Vector3(8,3.1,.12),0.0)
	mural(Vector3(-454.27,3.12,597),"SALT",1.56,Color("#cd87b5"),PI*.5)
	mural(Vector3(-475,3.0,553.67),"TIDE",1.28,Color("#6bc7bc"))
	for pos in [Vector3(-456,1.45,604),Vector3(-455.8,1.45,602.4),Vector3(-442.7,1.45,580)]:
		barrel(pos,DOCK_BLUE)
		var center: Vector3 = pos
		box(center+Vector3(0,.57,1.5),Vector3(1.2,1.12,.96),Color("#626d60"),true)
		box(center+Vector3(0,1.16,1.5),Vector3(1.26,.15,1.05),METAL)
	# Former scenery van: its berth now belongs to the interactive fleet.
	register_parking("Deposito · consegne",Vector3(-445.5,1.50,590.4),.30,[12],3.05)
	for z in [574.0,596.0,612.0]:
		lamp(Vector3(-455,1.46,z),0)
		for x in [-455.45,-444.1]:
			bollard(Vector3(x,1.43,z-1.6))
	fence(Vector3(-443.0,1.45,574),Vector3(-416,1.45,574))
	fence(Vector3(-475.0,1.45,609),Vector3(-457,1.45,609))
	for n in 4:
		var p := Vector3(-494-n*16.0,ground(Vector2(-494-n*16,578)),578)
		pack_piece("factory_b" if n%2==0 else "factory_f",p,Vector3(13.5,10.5,13),0.0,true)
	record("Vicolo dei magazzini e furgone",&"dettaglio",lane)
	flush()

var parking_candidates: Array[Dictionary] = []

func register_parking(lot: String, p: Vector3, yaw: float, models: Array, width: float, curb := false) -> void:
	parking_candidates.append({"lot":lot,"position":p,"yaw":yaw,"models":models,"width":width,"curb":curb})

func terminal_forecourt() -> void:
	for lane in 3:
		for n in 10:
			var p := Vector3(-1568+lane*12.3,1.54,-980+n*6.7)
			if lane==1 and n in [2,3,7]:
				continue
			container(p,[RED,DOCK_BLUE,TEAL][(lane+n)%3],0)
			if (lane+n)%4!=0:
				container(p+Vector3.UP*2.64,[DOCK_BLUE,RED,Color("#a58a55")][(lane+2*n)%3],0,false)
			if (lane+2*n)%6==0:
				container(p+Vector3.UP*5.25,DOCK_BLUE,0,false)
			record("Pila container del terminal",&"struttura",p)
	for n in 7:
		var p := Vector3(-1607+n*14,1.57,-954)
		lamp(p,-PI*.5)
		for k in 3:
			box(p+Vector3(k*1.65,.014,4.1),Vector3(.10,.024,12),PALE)
	fence(Vector3(-1592,1.5,-997),Vector3(-1516,1.5,-997))
	box(Vector3(-1592,3.55,-954),Vector3(.18,4,0.18),METAL,true)
	box(Vector3(-1592,5.1,-949.5),Vector3(.13,.21,9.3),YELLOW)
	for x in [-1649.0,-1653.2]:
		bollard(Vector3(x,1.54,-927.4))
	var tug := Vector3(-1663,1.57,-923)
	box(tug+Vector3.UP*.43,Vector3(1.45,.84,3.0),ORANGE,true)
	box(tug+Vector3(-.25,1.15,.42),Vector3(.94,.89,1.33),METAL)
	box(tug+Vector3(-.25,1.30,1.09),Vector3(.66,.32,.08),GLASS)
	for x in [-.73,.73]:
		for z in [-.85,.85]:
			column(tug+Vector3(x,.33,z),.32,.32,.25,Color("#373d42"),10,Basis(Vector3.FORWARD,PI*.5))
	record("Trattore da piazzale",&"arredo",tug)
	for n in 5:
		var p := Vector3(-1650,1.57,-922+n*9)
		for j in 4:
			box(p+Vector3(j*.71,.018,1.7),Vector3(.40,.02,3),WHITE)
	flush()

func runway_approach() -> void:
	var height := AIRFIELD_HEIGHT
	for n in 4:
		var p := Vector3(724+n*39,height+.10,-629)
		pack_piece("factory_g" if n%2==0 else "factory_p",p,Vector3(24,12,22),0,true)
		lamp(p+Vector3(4,0,13))
		pack_piece("tank",p+Vector3(-12,0,9),Vector3(4,3.5,3),0.0)
		record("Rimessa e impianti dell’aerodromo",&"edificio",p)
	for n in 8:
		var p := Vector3(620+n*13,height+.1,-558)
		for k in 3:
			box(p+Vector3(k*1.7,.012,0),Vector3(.33,.020,6),YELLOW,false,-.47)
	var point := Vector3(675,46,-617.5)
	for x in [-4.6,4.6]:
		for z in [-4.6,4.6]:
			beam(point+Vector3(x,-10,z),point+Vector3(x*.61,8,z*.61),.38,METAL)
			beam(point+Vector3(-x,-9,z),point+Vector3(x*.61,8,z*.61),.25,METAL)
	box(point+Vector3.UP*8.1,Vector3(10.2,.46,10.2),METAL)
	var sphere := SphereMesh.new()
	sphere.radius = 5.85
	sphere.height = 11.7
	sphere.radial_segments = 12
	sphere.rings = 7
	var faceted := SurfaceTool.new()
	faceted.create_from(sphere,0)
	faceted.deindex()
	faceted.set_smooth_group(-1)
	faceted.generate_normals()
	var dome := surface(faceted.commit(),mat(Color("#deddda")))
	dome.position = point+Vector3.UP*13.4
	dome.name = "Radome"
	pack_piece("chimney",Vector3(755,height+.08,-642),Vector3(3.2,13,3.2),0)
	record("Radome sferico in quota",&"struttura",point)
	flush()

func forest_closeup() -> void:
	district_fragment(&"forest",CREEK_OFFSET)
	path([Vector2(1090,-342),Vector2(1098,-314),Vector2(1106,-293),Vector2(1111,-281)],4.2,Color("#b4956f"))
	path([Vector2(1157,-281),Vector2(1164,-299),Vector2(1167,-324),Vector2(1160,-356)],3.7,Color("#b4956f"))
	reserved_lots.append(Rect2(1100,-317,74,47))
	var p := Vector3(1180,3.5,-366)
	for n in 17:
		for sign_value in [-1,1]:
			var x := 1105.0+n*4.4
			var z: float = -366.0+sign_value*(5.6+zone_rng.randf()*7.8)
			var origin := at(Vector2(x,z))
			if origin.y<3.12:
				continue
			pack_piece("pine2" if n%2==0 else "pine4",origin,Vector3(4.3,8.5+zone_rng.randf()*7.2,4.5),zone_rng.randf()*TAU)
			pack_piece("fern",origin+Vector3(-1.5,.04,0),Vector3(1.35,1.05,1.35),zone_rng.randf()*TAU)
			for i in 3:
				grass_patch(at(Vector2(x+sin(i*2.34+n)*1.6,z+i*.65)),.85+i*.16,n+i*2.61)
			if n%3==0:
				pack_piece("rock",origin+Vector3(-.7,0,1.75),Vector3(4.4,3.0,3.9),n*.8)
				pack_piece("bush",origin+Vector3(1.1,0,1.1),Vector3(1.75,1.4,1.75),n*.33)
	for n in 22:
		var q := Vector2(1143+n*7.0,-551+sin(n*.66)*5.7)
		var origin := at(q)
		if origin.y>5:
			pack_piece("pine2" if n%2==0 else "pine4",origin,Vector3(5,12+n%3*3,5),n*.66)
			pack_piece("rock",origin+Vector3(3,0,0),Vector3(6,5,4.7),n*.71)
	path([Vector2(1135,-366),Vector2(1145,-366),Vector2(1178,-366)],4.6,Color("#b4956f"))
	signboard(p+Vector3(-30.8,-.4,-3.3),"CASCATA  →",0.0)
	flush()

func beach_approach() -> void:
	var stair := Vector2(-237,-927)
	for side in [-1,1]:
		for i in 12:
			var z: float = -927.0-i*2.7
			var x: float = stair.x+side*4.05
			var base := at(Vector2(x,z))
			box(base+Vector3.UP*.52,Vector3(.18,1.26,.17),CURB)
			if i<11:
				var next_point := at(Vector2(x,z-2.7))
				beam(base+Vector3.UP*1.14,next_point+Vector3.UP*1.14,.19,BRIGHT_CONCRETE)
		var upper := at(Vector2(stair.x+side*4.05,-927))
		box(upper+Vector3.UP*.68,Vector3(.86,1.48,.86),CURB,true)
		box(upper+Vector3.UP*1.45,Vector3(1.02,.16,1.02),PALE)
	for k in 11:
		var z := stair.y+4.0
		var point := at(Vector2(-300+k*13,z))
		if absf(point.x-stair.x)>6:
			box(point+Vector3.UP*.42,Vector3(12.9,.93,.35),CURB)
		if k%2==0 and absf(point.x-stair.x)>8:
			palm(point+Vector3(0,.1,3.6),1.55)
			bench(point+Vector3(3.2,.09,2))
	for side in [-1,1]:
		var entry := at(stair+Vector2(side*6.4,1.3))
		palm(entry,1.58)
		box(entry+Vector3.UP*.10,Vector3(4.7,.4,4.8),BRIGHT_CONCRETE)
		shrub(entry+Vector3(.75,.21,1.2),1.55)
		for i in 8:
			var p := at(stair+Vector2(side*(7.1+i*3.5),-17.8-i*1.7))
			pack_piece("rock",p,Vector3(2.8,1.5,2.3),i*.59)
	for side in [-1,1]:
		var palm_point := at(stair+Vector2(side*6.9,-12.1))
		palm(palm_point,1.56)
		shrub(palm_point+Vector3(side*.9,.05,1.9),1.25)
		for i in 8:
			var patch := stair+Vector2(side*(5.6+i*.67),-11.2-i*.94)
			grass_patch(at(patch),.73+i%3*.14,i*2.11)
	for k in 5:
		var point := at(Vector2(-255+k*12.3,-963-float(k%2)*6.7))
		umbrella(point,PASTELS[k%4],1.29)
		for j in [-1,1]:
			box(point+Vector3(1.13*j,.23,.47),Vector3(.66,.32,1.50),WOOD)
	var kiosk := at(Vector2(-257,-919))
	deco(kiosk,0)
	for i in 7:
		box(kiosk+Vector3(-11+i*3.23,3.38,-11.9),Vector3(3.21,.23,2.65),PALE if i%2==0 else PASTELS[0])
	banner(at(Vector2(-246,-925)))
	for n in 4:
		var base := at(Vector2(-291+n*36,-901))
		if n%2==0:
			build_front(base,Vector2(26,12),PI,2)
		for i in 7:
			box(base+Vector3(-9+i*3.1,3.05,-6.8),Vector3(3.10,.22,1.80),PALE if i%2==0 else PASTELS[n%4])
	flush()

const PACK_PATHS := {
	"large": "downtown/Building_Large_2.gltf",
	"medium": "downtown/Building_Medium_2_001.gltf",
	"small": "downtown/Building_Small_1.gltf",
	"atrium": "downtown/Door_2.gltf",
	"brick_panel": "downtown/Brick_Inset_Window.gltf",
	"brick_column": "downtown/Brick_Column_RedBricks.gltf",
	"brick_wall": "downtown/Brick_Plain_3.gltf",
	"pine2": "nature/Pine_2.gltf",
	"pine4": "nature/Pine_4.gltf",
	"bush": "nature/Bush_Common.gltf",
	"fern": "nature/Fern_1.gltf",
	"rock": "nature/Rock_Big_1.gltf",
	"factory_b": "industrial/building-b.glb",
	"factory_f": "industrial/building-f.glb",
	"factory_g": "industrial/building-g.glb",
	"factory_p": "industrial/building-p.glb",
	"tank": "industrial/detail-tank.glb",
	"chimney": "industrial/chimney-small.glb",
}
var pack_sources := {}
var pack_batches := {}

func resolve_pack(key: String) -> Dictionary:
	if pack_sources.has(key):
		return pack_sources[key]
	var scene: PackedScene = load("res://assets/island_packs/"+str(PACK_PATHS[key]))
	var asset := scene.instantiate() as Node3D
	var sections: Array = []
	var bounds := AABB()
	for part: MeshInstance3D in asset.find_children("*","MeshInstance3D",true,false):
		var pose := part.transform
		var node := part.get_parent_node_3d()
		while node!=null:
			pose = node.transform*pose
			node = node.get_parent_node_3d()
		bounds = pose*part.get_aabb() if sections.is_empty() else bounds.merge(pose*part.get_aabb())
		sections.append([part.mesh,pose])
	asset.free()
	var result := {"parts":sections,"bounds":bounds}
	pack_sources[key] = result
	return result

func pack_piece(key: String,p: Vector3,size_value: Vector3,yaw: float,collides := false) -> void:
	var source := resolve_pack(key)
	var bounds: AABB = source.bounds
	var dims := bounds.size.max(Vector3.ONE*.005)
	var center := bounds.get_center()
	center.y = bounds.position.y
	var facing := Basis(Vector3.UP,yaw)
	var normalized_pose := facing.scaled_local(size_value/dims)
	var base := Transform3D(normalized_pose,p-normalized_pose*center)
	for part in source.parts:
		var mesh: Mesh = part[0]
		if not pack_batches.has(mesh):
			pack_batches[mesh] = []
		pack_batches[mesh].append(base*part[1])
	if collides:
		box_collision(p+Vector3.UP*size_value.y*.5,size_value,facing)

func flush() -> void:
	super.flush()
	for mesh: Mesh in pack_batches:
		var instances: Array = pack_batches[mesh]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = mesh
		multi.instance_count = instances.size()
		for i in instances.size():
			multi.set_instance_transform(i,instances[i])
		var display := MultiMeshInstance3D.new()
		display.multimesh = multi
		if lean_rendering:
			display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(display)
	pack_batches.clear()
