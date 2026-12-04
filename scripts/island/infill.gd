extends "res://scripts/island/districts.gd"

const Models := preload("res://scripts/island/infill_models.gd")
const STONE := Color("#beb1a0")
const CURB := Color("#b5aea2")
const YARD := Color("#858784")
const HEDGE := Color("#637953")
const SEATING := Color("#536d75")
const PAINTS := [Color("#a28570"), Color("#a5a295"), Color("#978771"), Color("#6e8680"), Color("#a77667"), Color("#a79680")]
const AWNINGS := [Color("#a9534c"), Color("#537c7d"), Color("#c39b58"), Color("#596784"), Color("#637552")]
const CITY_KIT := [&"corner", &"brick", &"arcade"]
const INDUSTRY_KIT := [&"foundry", &"workshop", &"utility", &"sheds"]
const TREES := [&"pine", &"spruce", &"fir", &"oak", &"aspen"]
const SHOPS := ["FORNO", "FERRAMENTA", "VIVAIO", "RIVA MARKET", "BAR ATLANTE", "LIBRERIA", "CICLI", "CAFFÈ", "MERCERIA", "EDICOLA", "EMPORIO", "OFFICINA"]
const PARKED_KEEP_CLEAR := [Vector2(-104,-34),Vector2(-95,-85),Vector2(-116.9,62.2),Vector2(-68,-57.7),Vector2(-83,60),Vector2(-89,80),Vector2(-27,34),Vector2(-11,61),Vector2(-18,-114),Vector2(53,-54),Vector2(71,13),Vector2(75,114),Vector2(100,116),Vector2(-141,96)]

var models := Models.new()
var taken: Array[Rect2] = []
var landscapes: Array[Rect2] = []
var trails: Array[PackedVector2Array] = []

func assemble() -> void:
	assemble_core()
	if not detailed:
		return
	var nature_route := [Vector2(45,28),Vector2(63,15),Vector2(73,10),Vector2(79,6),Vector2(82,2),Vector2(85,1),Vector2(119,1),Vector2(126,0),Vector2(130,-7),Vector2(132,-25),Vector2(135,-37),Vector2(138,-49),Vector2(134,-63),Vector2(127,-72),Vector2(115,-78),Vector2(104,-74),Vector2(106,-62),Vector2(115,-60)]
	trails.append(smooth_route(nature_route,false))
	trails.append(PackedVector2Array([Vector2(-13,-121),Vector2(-13,-146)]))
	trails.append(PackedVector2Array([Vector2(-91,-65),Vector2(-85,-57),Vector2(-80,-53),Vector2(-69,-50),Vector2(-58,-48)]))
	trails.append(PackedVector2Array([Vector2(-117,54),Vector2(-117,67),Vector2(-119,76)]))
	collect_footprints()
	rng.seed = 961047
	urban_blocks()
	transition_parcels()
	southern_blocks()
	terminal_yards()
	airfield_blocks()
	residential_edges()
	coastal_edges()
	woodland()
	reference_landmarks()
	roadsides()
	countryside()
	models.finish(self,lean_rendering)
	flush()

func point(p: Vector2, height := 0.0) -> Vector3:
	return Vector3(p.x, ground(p) + height, p.y)

func collect_footprints() -> void:
	for collider: CollisionShape3D in solid.get_children():
		var shape := collider.shape as BoxShape3D
		if not shape or shape.size.y < .8:
			continue
		var extent: AABB = collider.transform * AABB(-shape.size * .5, shape.size)
		taken.append(Rect2(extent.position.x,extent.position.z,extent.size.x,extent.size.z))

func clear_of_trails(p: Vector2, gutter: float) -> bool:
	for route in trails:
		for i in range(1,route.size()):
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,route[i-1],route[i])) < gutter * gutter:
				return false
	return true

func clear_space(p: Vector2, dimensions: Vector2, edge := 6.0) -> bool:
	var rect := Rect2(p - dimensions * .5, dimensions)
	for footprint in taken:
		if footprint.grow(.46).intersects(rect):
			return false
	for keep in PARKED_KEEP_CLEAR:
		if rect.grow(2.7).has_point(keep):
			return false
	for corner in [rect.position,rect.end,Vector2(rect.position.x,rect.end.y),Vector2(rect.end.x,rect.position.y),p,p+Vector2(dimensions.x*.5,0),p-Vector2(dimensions.x*.5,0),p+Vector2(0,dimensions.y*.5),p-Vector2(0,dimensions.y*.5)]:
		if not away_from_road(corner,edge) or not clear_of_trails(corner,2.1):
			return false
	return true

func occupy(p: Vector2, footprint: Vector2) -> void:
	taken.append(Rect2(p - footprint * .5, footprint))

func base_lot(p: Vector2, w: float, d: float, depth: float, color: Color) -> void:
	box(point(p,-depth*.5+.054),Vector3(w,depth,d),color)

func shop_row(block: Array, seed: int) -> void:
	var p := Vector2(block[0],block[1])
	var w: float = block[2]
	var d: float = block[3]
	var h: float = block[4]
	var yaw: float = block[5]
	var footprint := Vector2(d,w) if absf(sin(yaw))>.5 else Vector2(w,d)
	if not clear_space(p,footprint) or absf(ground(p))>.85:
		return
	var pos := point(p)
	var tone: Color = PAINTS[seed % PAINTS.size()]
	base_lot(p,footprint.x + 1.0,footprint.y + 1.0,.22,CURB)
	if seed % 4 < 3:
		models.place(CITY_KIT[seed % CITY_KIT.size()],pos - Vector3.UP*.13,Vector3(w,h+.13,d),yaw,Color.WHITE,not lean_rendering or h>10)
		box_collision(pos + Vector3.UP*h*.48,Vector3(w*.93,h,d*.93),Basis(Vector3.UP,yaw))
	else:
		tower_block(pos,w,d,h,tone,Color("#56666d"),seed % 3)
	occupy(p,footprint)
	streetfront(pos,w,d,yaw,seed)

func streetfront(p: Vector3, w: float, d: float, yaw: float, seed: int) -> void:
	var front := Transform3D(Basis(Vector3.UP,yaw),p)
	var z := d*.5+.10
	var doors := maxi(2,floori(w/3.5))
	var span := w / doors
	var trim: Color = AWNINGS[seed % AWNINGS.size()]
	box(front*Vector3(0,.067,z+.63),Vector3(w+.55,.14,1.56),CURB,false,yaw)
	box(front*Vector3(0,1.43,z),Vector3(w-.17,2.85,.29),STONE,false,yaw)
	for i in doors:
		var x := -w*.5+(i+.5)*span
		var display := (i+seed)%4 != 0
		box(front*Vector3(x,1.28,z+.21),Vector3(span-.29,2.38,.22),Color("#4e5556"),false,yaw)
		box(front*Vector3(x,1.43,z+.33),Vector3(span-.57,1.87,.064),Color("#68818a") if display else Color("#66716e"),false,yaw)
		if display:
			box(front*Vector3(x,1.45,z+.38),Vector3(.073,1.97,.05),METAL,false,yaw)
			box(front*Vector3(x,.41,z+.36),Vector3(span-.52,.11,.15),trim,false,yaw)
		else:
			for band in 6:
				box(front*Vector3(x,.62+band*.28,z+.38),Vector3(span-.62,.037,.039),METAL,false,yaw)
		if (i+seed)%3 == 0:
			var visor := front.basis * Basis(Vector3.RIGHT,.16)
			piece(cube,front*Vector3(x,2.46,z+.68),Vector3(span-.19,.11,1.23),trim,visor)
			for strip in 3:
				piece(cube,front*Vector3(x+(strip-1)*span*.27,2.53,z+.68),Vector3(.17,.032,1.2),IVORY,visor)
	box(front*Vector3(0,2.76,z+.28),Vector3(w*.52,.42,.18),trim,false,yaw)
	if seed%3==0:
		lettering(SHOPS[seed % SHOPS.size()],front*Vector3(0,2.76,z+.39),.25,WHITE,yaw)
	if seed%5==1:
		bench(front*Vector3(-w*.26,.08,z+1.01),yaw)
	if seed%4==0:
		column(front*Vector3(w*.43,.7,z+1.0),.13,.14,1.26,METAL,8)

func urban_blocks() -> void:
	var blocks := [
		[-112,-107,8,7,9,PI*.5],[-117,-65,11,8,10,PI*.5],[-119,-40,13,7,12,PI*.5],[-112,-12,8,10,11,PI*.5],
		[-143,-100,10,9,9,0.0],[-143,-53,8,10,10,-PI*.5],[-143,-19,8,9,7,-PI*.5],[-143,-2,8,8,9,-PI*.5],
		[-89,-104,10,10,12,-PI*.5],[-84,-74,9,7,11,0.0],[-88,-44,7,11,8,PI],[-74,-38,11,7,10,PI],[-61,-37,10,8,11,PI],
		[-91,-18,8,8,10,-PI*.5],[-81,-10,8,8,8,0.0],[-59,-12,10,8,9,0.0],[-37,-9,10,11,10,0.0],[-25,8,12,10,10,0.0],
		[-25,-102,11,12,13,PI],[-25,-50,10,11,11,PI*.5],[-26,-18,9,11,8,0.0],[-31,-93,9,8,10,0.0],
		[-10,-104,13,12,12,PI], [6,-105,13,13,10,PI],[20,-100,11,13,11,PI*.5],
		[-10,-84,14,13,16,0.0],[6,-85,12,12,11,0.0],[20,-78,12,13,12,PI*.5],
		[-12,-64,12,12,15,0.0],[5,-67,13,10,12,PI],[20,-59,11,12,10,PI*.5],
		[-8,-46,16,11,13,PI],[12,-44,14,10,11,0.0],[22,-33,10,12,8,PI*.5],
		[-11,-25,14,10,11,PI],[6,-22,13,11,9,PI],[10,-5,13,10,11,0.0],[23,1,10,9,9,PI*.5],
		[-10,9,15,10,11,0.0],[5,11,11,8,8,0.0],[26,13,9,9,7,0.0],
	]
	for i in blocks.size():
		shop_row(blocks[i],i)
	for connections in [[Vector2(26,-97),Vector2(26,-64)],[Vector2(26,-50),Vector2(26,-17)],[Vector2(-17,15),Vector2(18,16)],
		[Vector2(-87,-96),Vector2(-87,-90)],[Vector2(-141,-41),Vector2(-141,-27)],[Vector2(-119,13),Vector2(-108,13)]]:
		verge_walk(connections[0],connections[1],1.7)
	for p in [Vector2(-11,-95),Vector2(7,-95),Vector2(-10,-73),Vector2(5,-57),Vector2(19,-17),Vector2(-13,-7),Vector2(-23,-58),Vector2(-43,-58),Vector2(-112,-18),Vector2(-142,-43),Vector2(-83,-64),Vector2(-68,-64),Vector2(-82,-45)]:
		if clear_space(p,Vector2(1.3,1.3),4.3):
			box(point(p,.16),Vector3(1.25,.32,1.25),CURB)
			models.place(&"oak",point(p,.28),Vector3(2.75,4.7,2.9),p.x,Color.WHITE,not lean_rendering)
			lamp(point(p+Vector2(1.9,0)),PI*.5)
	for entry in [[Vector2(-36,10),8.0,5.5],[Vector2(17,14),7.0,4.3],[Vector2(-12,-34),8.0,4.5],[Vector2(-24,-75),8.5,4.3]]:
		parking_bay(entry[0],entry[1],entry[2])
	# The original square keeps its open central promenade; give its approach a lived-in ground floor.
	streetfront(Vector3(-84.5,.084,-72.6),13.1,10.5,0.0,9)
	streetfront(Vector3(-77,.08,-25),13.5,19.0,PI,6)
	for x in [-88.1,-83.3,-78.6]:
		models.place(&"arch",Vector3(x,3.83,-67.16),Vector3(2.24,2.1,.20),0.0)
	for i in 3:
		var p := Vector2(-73.6+i*2.7,-53.6)
		if clear_space(p,Vector2(.6,.6),4.4):
			box(point(p,.31),Vector3(.51,.62,.49),SEATING)
	parked_prop(&"parked_sedan",Vector2(-56.7,-61.2),Vector3(1.81,1.42,4.15),PI*.5,.13)
	parked_prop(&"parked_compact",Vector2(-10,-35.1),Vector3(1.70,1.46,3.47),PI*.5)
	parked_prop(&"parked_sedan",Vector2(12.4,-12.1),Vector3(1.81,1.42,4.15),PI*.5)
	landscapes.append(Rect2(-20,-111,48,127))

func verge_walk(a: Vector2,b: Vector2,w: float) -> void:
	var route := PackedVector2Array()
	var samples := maxi(2,ceili(a.distance_to(b)/2.0))
	for i in range(samples+1):
		route.append(a.lerp(b,float(i)/samples))
	ribbon(route,w,.052,CURB)

func parked_prop(key: StringName,p: Vector2,dims: Vector3,yaw: float,height := .02) -> void:
	var footprint := Vector2(dims.z,dims.x) if absf(sin(yaw))>.5 else Vector2(dims.x,dims.z)
	if not clear_space(p,footprint,4.7):
		return
	if models.place(key,point(p,height),dims,yaw):
		box_collision(point(p,height+dims.y*.35),Vector3(dims.x*.93,dims.y*.68,dims.z*.94),Basis(Vector3.UP,yaw))
		occupy(p,footprint)

func parking_bay(p: Vector2,w: float,d: float) -> void:
	if not clear_space(p,Vector2(w,d),4.8):
		return
	base_lot(p,w,d,.19,ASPHALT)
	for i in range(1,maxi(2,int(w/1.95))):
		box(point(p+Vector2(-w*.5+i*1.95,0),.064),Vector3(.07,.013,d-.45),IVORY)
	box(point(p+Vector2(0,d*.5-.2),.12),Vector3(w,.20,.23),CURB)
	occupy(p,Vector2(w,d))

func workshop(block: Array, seed: int) -> void:
	var p := Vector2(block[0],block[1])
	var width: float = block[2]
	var depth: float = block[3]
	var height: float = block[4]
	var yaw: float = block[5]
	var footprint := Vector2(depth,width) if absf(sin(yaw))>.5 else Vector2(width,depth)
	if not clear_space(p,footprint + Vector2.ONE) or absf(ground(p))>.82:
		return
	var t := Transform3D(Basis(Vector3.UP,yaw),point(p))
	base_lot(p,footprint.x+1.6,footprint.y+1.5,.20,YARD)
	models.place(INDUSTRY_KIT[seed % INDUSTRY_KIT.size()],t.origin-Vector3.UP*.11,Vector3(width,height,depth),yaw,Color.WHITE)
	box_collision(t.origin+Vector3.UP*height*.43,Vector3(width*.90,height*.87,depth*.90),t.basis)
	var roller := depth*.487
	if seed % 4 != 2:
		box(t*Vector3(0,1.56,roller),Vector3(width*.45,3.12,.36),METAL,false,yaw)
		box(t*Vector3(0,1.49,roller+.197),Vector3(width*.40,2.77,.052),Color("#83898a"),false,yaw)
		for i in 8:
			box(t*Vector3(0,.27+i*.34,roller+.234),Vector3(width*.40,.041,.045),METAL,false,yaw)
		box(t*Vector3(0,3.19,roller+.19),Vector3(width*.48,.18,.32),ORANGE.darkened(.24),false,yaw)
		for x in [-width*.28,width*.28]:
			column(t*Vector3(x,.41,roller+.51),.087,.087,.76,YELLOW,8)
	if seed%3==0:
		lettering(["SERVIZI", "OFFICINA", "LOGISTICA", "H-03", "MANUTENZIONE"][seed%5],t*Vector3(0,3.65,roller+.20),.31,WHITE,yaw)
	occupy(p,footprint)

func southern_blocks() -> void:
	var blocks := [
		[-88,36,13,10,7,0.0],[-71,36,12,10,8,0.0],[-55,35,12,9,7,0.0],[-42,40,9,9,7,-PI*.5],
		[-87,49,10,9,7,-PI*.5],[-71,49,12,10,7,0.0],[-53,53,14,11,8,PI],[-42,59,11,9,8,-PI*.5],
		[-65,79,11,10,7,0.0],[-54,73,9,10,8,PI],[-33,71,11,7,6,0.0],[-16,72,10,8,6,0.0],
		[-84,104,10,7,7,PI],[-68,103,10,8,6,PI],[-51,100,10,7,6,PI],[-39,44,8,10,6,PI*.5],
	]
	for i in blocks.size():
		if i in [0,1,2,4,8,12,13]:
			shop_row(blocks[i],i+41)
		else:
			workshop(blocks[i],i)
	for b in [[Vector2(-79,39),7.2,5.6],[Vector2(-62,56),6.8,5.8],[Vector2(-76,83),8.5,4.2],[Vector2(-33,54),7.6,5.2],[Vector2(-53,97),7.5,4.6]]:
		parking_bay(b[0],b[1],b[2])
	verge_walk(Vector2(-92,34),Vector2(-92,55),1.6)
	verge_walk(Vector2(-91,73),Vector2(-91,89),1.6)
	verge_walk(Vector2(-72,78),Vector2(-65,89),1.5)
	for p in [Vector2(-127,57),Vector2(-126,62),Vector2(-128.4,78),Vector2(-112,79.8),Vector2(-125.4,73.4),Vector2(-65,58),Vector2(-54,63),Vector2(-32,53.0)]:
		if clear_space(p,Vector2(1.7,1.6),4.4):
			service_bins(point(p,.09),p.x*.37)
	for option in [[Vector3(-133,0,52.29),0.0],[Vector3(-139,0,71.67),0.0],[Vector3(-121.98,.09,73.55),PI*.5],[Vector3(-124,0,77.4),PI]]:
		service_wall(option[0],option[1])
	for p in [Vector3(-86,.10,76.94),Vector3(-76,.10,76.94)]:
		bench(p,PI)
	for a in [[Vector2(-90,76.8),Vector2(-90,64.4)],[Vector2(-90,77),Vector2(-85,77)],[Vector2(-77,77),Vector2(-72.3,77)]]:
		fence(point(a[0]),point(a[1]))
	for i in 5:
		var p := Vector2(-71+i*4.4,58.4)
		if clear_space(p,Vector2(.6,.6),5.0):
			lamp(point(p),PI*.5)
	parked_prop(&"parked_pickup",Vector2(-66.5,58.0),Vector3(1.80,1.60,4.28),PI*.5)
	parked_prop(&"parked_compact",Vector2(-76.5,83.0),Vector3(1.70,1.46,3.47),PI)
	workshop([-115,39,12,10,8,PI],4)
	landscapes.append(Rect2(-93,30,61,64))
	landscapes.append(Rect2(-72,98,70,19))

func transition_parcels() -> void:
	for entry in [[-139,-66,10,8,7.2,-PI*.5],[-145,-29,9,7,8,-PI*.5],[-133,-46,8,7,8,0.0],[-132,-68,9,7,9,0.0],
		[-109,-68,8,6,9,PI*.5],[-119,-15,8,7,9,0.0],[-130,11,9,6,8,0.0],[-116,4,10,9,9,PI*.5],
		[-86,-96,9,7,11,0.0],[-60,-87,9,7,9,PI],[-34,-57,8,8,10,0.0],[-38,-15,8,8,9,0.0]]:
		shop_row(entry,absi(entry[0]+entry[1]))
	for entry in [[-136,-108,10,6,6,PI],[-165,-124,9,8,6,PI*.5],[-155,-122,7,8,6,0.0],
		[99,-94,12,8,7,PI],[93,-86,10,8,6,PI*.5],[110,-99,9,8,7,PI],[114,-85,8,7,6,PI*.5],
		[22,57,9,8,5.5,PI],[28,65,11,8,5.6,PI],[35,63,8,6,5.6,0.0],[30,78,11,7,6,PI],[35,87,9,8,6,PI]]:
		workshop(entry,absi(entry[0]+entry[1]))
	for a in [Vector2(-151,-46),Vector2(-151,-35),Vector2(-152,-12),Vector2(-145,10),Vector2(103,-93),Vector2(28,51),Vector2(26,73),Vector2(51,78)]:
		if clear_space(a,Vector2(1.70,1.70),5.2):
			plant_tree(a,3 if a.x<0 else 1,rng.randf_range(3.9,5.7))
	landscapes.append(Rect2(-151,-65,33,83))
	landscapes.append(Rect2(-93,-111,48,41))
	landscapes.append(Rect2(85,-102,39,22))
	landscapes.append(Rect2(22,51,28,47))
	landscapes.append(Rect2(-162,36,14,57))

func service_wall(p: Vector3,yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	models.place(&"service_door",t*Vector3(0,0,.086),Vector3(1.15,2.20,.12),yaw)
	beam(t*Vector3(.91,.18,.16),t*Vector3(.91,2.53,.16),.081,METAL)
	beam(t*Vector3(.91,2.53,.16),t*Vector3(2.04,2.53,.145),.081,METAL)
	box(t*Vector3(.79,1.22,.16),Vector3(.27,.44,.17),Color("#747a72"),false,yaw)
	box(t*Vector3(0,2.36,.157),Vector3(.54,.17,.19),METAL,false,yaw)
	box(t*Vector3(0,2.31,.25),Vector3(.43,.069,.15),WHITE,false,yaw)

func service_bins(p: Vector3,yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	for side in [-1,1]:
		var pos := t*Vector3(side*.44,0,0)
		var tone := Color("#556f60") if side<0 else Color("#405867")
		box(pos+Vector3.UP*.42,Vector3(.74,.80,.69),tone,false,yaw)
		box(pos+Vector3.UP*.85,Vector3(.77,.10,.75),tone.lightened(.10),false,yaw)
		box(pos+Vector3.UP*.64,Vector3(.29,.084,.743),METAL,false,yaw)
	box_collision(p+Vector3.UP*.39,Vector3(1.57,.79,.69),t.basis)
	occupy(Vector2(p.x,p.z),Vector2(1.65,1.55))

func terminal_yards() -> void:
	# Keep the landing, turning apron and parallel marked drivable lane clear.
	var storage := [Vector3(-195.4,.19,-69.4),Vector3(-192.3,.19,-69.4),Vector3(-189.2,.19,-69.4),
		Vector3(-185.8,.19,-69.4),Vector3(-195.4,.19,-79.2)]
	for i in storage.size():
		var pos: Vector3 = storage[i]
		var color: Color = [Color("#947448"),Color("#5e7880"),Color("#a7644f"),Color("#5c7972")][i%4]
		container(pos,color)
		if i in [0,2,4]:
			container(pos+Vector3.UP*2.60,color.darkened(.12),0.0,false)
	for x in [-181.5,-169.15]:
		var p := Vector3(x,.28,-115.7 if x < -175 else -86.3)
		if models.place(&"forklift",p,Vector3(1.36,2.18,2.55),PI*.5,Color.WHITE):
			box_collision(p+Vector3.UP*.55,Vector3(2.21,1.1,1.26))
	for p in [Vector3(-185,.23,-106.5),Vector3(-183,.24,-72.6),Vector3(-168.94,.25,-78.3)]:
		pallet(p)
	for z in [-118.8,-73.7]:
		var p := Vector3(-183.2,.22,z)
		column(p+Vector3.UP*4.6,.15,.105,9.2,METAL,10)
		beam(p+Vector3.UP*9.10,p+Vector3(-1.1,9.55,0),.13,METAL)
		box(p+Vector3(-1.08,9.47,0),Vector3(.72,.18,.52),IVORY)
	fence(Vector3(-169.0,.15,-74),Vector3(-169.0,.15,-67))
	fence(Vector3(-169.0,.15,-67),Vector3(-173.6,.15,-67))
	for i in 7:
		box(Vector3(-185.1,.264,-110.3+i*5.2),Vector3(.11,.022,2.23),YELLOW)
	for i in 4:
		var p := Vector2(-132+i*13,-109.4)
		if clear_space(p,Vector2(1.6,1.6),5.1):
			lamp(point(p))
	landscapes.append(Rect2(-167,-138,58,27))

func airfield_blocks() -> void:
	for entry in [[19,-98,13,12,7,PI*.5],[18,-74,15,12,7,PI*.5],[18,-56,13,12,6,PI*.5],[61,-33,15,10,7,PI],[80,-34,11,10,7,PI],
		[51,-14,14,10,7,PI*.5],[64,-14,9,11,6,0.0],[50,3,11,9,6,PI*.5],[15,38,10,8,6,PI],[44,56,11,13,7,0.0],[53,44,10,9,6,PI]]:
		workshop(entry,absi(entry[0]+entry[1])%12)
	for b in [[Vector2(65,-100),7.0,4.6],[Vector2(48,-33),9.2,6.9],[Vector2(23,-66),7.0,5.0],[Vector2(60,-4),8.0,5.0],[Vector2(49,62),10.0,6.0]]:
		parking_bay(b[0],b[1],b[2])
	for option in [[&"checkpoint",Vector2(61,-44),Vector3(3.1,2.7,2.6),PI],[&"guard",Vector2(78,-97),Vector3(4.5,8,4.5),-PI*.5],[&"checkpoint",Vector2(37,34),Vector3(3.4,2.9,3.1),0.0]]:
		var p: Vector2 = option[1]
		var dim: Vector3 = option[2]
		if clear_space(p,Vector2(dim.x,dim.z),4.9) and models.place(option[0],point(p),dim,option[3]):
			box_collision(point(p,1.1),Vector3(dim.x*.82,2.2,dim.z*.82))
			occupy(p,Vector2(dim.x,dim.z))
	for option in [[Vector2(51,-96),Vector2(59,-96)],[Vector2(69,-96),Vector2(80,-96)],[Vector2(83,-95),Vector2(83,-66)],[Vector2(71,-41),Vector2(81,-41)]]:
		fence(point(option[0],.02),point(option[1],.02))
	for p in [Vector2(76,-88),Vector2(72,-30),Vector2(17,48),Vector2(22,39),Vector2(-39,69)]:
		if clear_space(p,Vector2(3.0,3.0),5.2):
			models.place(&"tank",point(p),Vector3(2.9,3.35,2.9))
			box_collision(point(p,1.61),Vector3(2.8,3.22,2.8))
			occupy(p,Vector2(2.9,2.9))
	landscapes.append(Rect2(40,-39,43,62))
	landscapes.append(Rect2(7,32,63,41))

func residential_edges() -> void:
	for entry in [[54,81,8,7,4.8,PI],[46,93,7,7,4.4,PI],[41,104,8,8,4.5,PI],[31,103,9.3,7,4.6,0.0],
		[41,115,8,7,4.1,PI],[53,121,7,7,4.2,PI],[56,130,7,6,3.7,PI],[38,131,8,6,3.9,PI],
		[107,125,6,6,4.1,PI],[93,126,6,6,3.9,PI],[119,87,7,7,4.5,-PI*.5],[130,119,7,7,4.4,PI*.5],
		[101,47,9,8,4.6,PI],[91,53,8,7,4.8,0.0],[115,53,9,8,4.4,0.0],[126,47,8,8,4.0,PI],[130,37,8,7,4.0,PI],
		[-14,86,8,7,4.3,0.0],[-6,90,7,7,4.1,0.0],[-27,119,7,6,4,PI],[-46,118,8,8,4.3,PI],[-64,117,7,7,3.9,PI],[-102,143,8,7,4.5,PI]]:
		var p := Vector2(entry[0],entry[1])
		var footprint := Vector2(entry[2],entry[3])
		if not clear_space(p,footprint+Vector2.ONE) or coastal_distance(p)<10.5 or absf(ground(p))>.68:
			continue
		var tone: Color = PAINTS[(absi(entry[0])+entry[1])%PAINTS.size()]
		base_lot(p,footprint.x+1.1,footprint.y+1.1,.19,CURB)
		house(point(p),entry[2],entry[3],entry[4],tone,entry[5])
		occupy(p,footprint+Vector2.ONE)
		var fore := Vector2(sin(entry[5]),cos(entry[5]))
		var front: Vector2 = p+fore*(entry[3]*.5+.77)
		if clear_space(front+fore*1.6,Vector2.ONE,4.8):
			verge_walk(front,front+fore*3.0,1.0)
		for side in [-1,1]:
			var hedge: Vector2 = front+fore.orthogonal()*side*(entry[2]*.38)
			models.place(&"bush",point(hedge),Vector3(1.45,.64,1.22),rng.randf()*TAU,Color.WHITE,false)
	for p in [Vector2(30,89),Vector2(32,115),Vector2(58,113),Vector2(103,56),Vector2(124,56),Vector2(-54,117),Vector2(-15,112)]:
		if clear_space(p,Vector2(1.9,1.9),4.6):
			plant_tree(p,3+rng.randi_range(0,1),rng.randf_range(3.5,5.8),true)
	parked_prop(&"parked_compact",Vector2(106,45),Vector3(1.70,1.46,3.47),PI)
	landscapes.append(Rect2(18,77,47,62))
	landscapes.append(Rect2(82,31,57,38))
	landscapes.append(Rect2(-39,79,51,43))

func coastal_edges() -> void:
	for entry in [[-49,-129],[-44,-132],[-37,-133],[-22,-134],[-19.8,-137],[0,-132],[9,-134],[17,-135],[29,-133],[36,-129]]:
		var p := Vector2(entry[0],entry[1])
		if coastal_distance(p)<7.0 or not clear_of_trails(p,3.5):
			continue
		models.place(&"rock",point(p,-.31),Vector3(2.6,1.5,1.95),rng.randf()*TAU,Color.WHITE,not lean_rendering)
		models.place(&"bush",point(p+Vector2(1.9,.45),-.10),Vector3(1.62,.73,1.65),rng.randf()*TAU,Color.WHITE,false)
		models.place(&"fern",point(p+Vector2(-.76,1.19)),Vector3(.83,.59,.78),rng.randf()*TAU,Color.WHITE,false)
	for a in [Vector2(-65,-129),Vector2(18,-130)]:
		var b: Vector2 = a + Vector2(17,0)
		verge_walk(a,b,1.7)
		for i in 6:
			var p: Vector2 = a+Vector2(i*3.25,.78)
			if away_from_road(p,4.4):
				box(point(p,.30),Vector3(.17,.61,.18),WOOD)
	for zone in [Rect2(-127,-145,63,24),Rect2(34,-149,57,30),Rect2(112,-157,51,43),Rect2(-176,-47,14,55),Rect2(144,-37,24,49),Rect2(107,137,40,12)]:
		landscapes.append(zone)

func plant_tree(p: Vector2, style: int, height: float, collides := false) -> void:
	var width := height*(.49 if style<3 else .74)
	var tint := Color("#e9eee4").lerp(Color.WHITE,rng.randf())
	models.place(TREES[style],point(p,-.09),Vector3(width,height,width*.93),rng.randf()*TAU,tint,not lean_rendering or height>5.6)
	if collides:
		box_collision(point(p,1.0),Vector3(.39,2.0,.39))
	occupy(p,Vector2.ONE*(1.15 if height>4 else .8))

func woodland() -> void:
	for area in [Rect2(55,-2,23,23),Rect2(71,-28,13,30),Rect2(77,-58,55,22),Rect2(123,-34,15,45),Rect2(83,7,45,11),Rect2(89,-102,28,21),Rect2(53,-113,36,12),Rect2(48,-69,35,29)]:
		for z in range(int(area.position.y),int(area.end.y),5):
			for x in range(int(area.position.x),int(area.end.x),5):
				var p := Vector2(x,z)+Vector2(rng.randf_range(-1.55,1.55),rng.randf_range(-1.55,1.55))
				if ((p-POOL_CENTER)/POOL_RADII).length()<1.25 or not clear_space(p,Vector2(1.55,1.55),5.7):
					continue
				var field := Rect2(40,-92,43,46)
				if field.has_point(p):
					continue
				plant_tree(p,rng.randi_range(0,4),rng.randf_range(3.9,8.35),true)
				var edge := p+Vector2(1.6,-.84)
				if clear_of_trails(edge,2.05) and rng.randf()<.7:
					models.place(&"fern",point(edge),Vector3(1.34,.73,1.38),rng.randf()*TAU,Color.WHITE,false)
	for x in range(79,127,3):
		var edge := Vector2(x,6.4+cos(x*.63)*1.5)
		if clear_of_trails(edge,2.5):
			models.place(&"rock",point(edge,-.30),Vector3(1.6,1.12,1.3),x,Color.WHITE,not lean_rendering)
			models.place(&"fern",point(edge+Vector2(.85,.58)),Vector3(1.25,.70,1.35),x,Color.WHITE,false)
		var hill := Vector2(x,-33.5+cos(x*.59)*3.0)
		if (hill-POOL_CENTER).length()>22.5:
			models.place(&"pine",point(hill),Vector3(2.8,6.8,2.9),x,Color.WHITE,not lean_rendering)

func reference_landmarks() -> void:
	# Dockside anchors stay outside the crosswalk and the turning bay.
	for z in [-115.6,-112.2,-108.8,-84.2,-78.2]:
		bollard(Vector3(-199.27,.20,z))
	for p in [Vector3(-170.83,.24,-115.10),Vector3(-190.89,.23,-83.66)]:
		barrel(p,RED)
		barrel(p+Vector3(.58,0,-.52),DOCK_BLUE)
	lamp(Vector3(-170.49,.22,-111.5),0.0)
	for i in 7:
		var z := -60.5 + i*2.85
		var p := Vector3(-173.0+i*1.14,3.8,z)
		crag(p,Vector3(6.7,8.5,6.7),ROCK.darkened(.05),i*.79)
		crag(p+Vector3.UP*4.4,Vector3(7.5,1.7,6.7),HEDGE,i*.74)
		pine(p+Vector3.UP*5.11,.82+i%3*.17,i%3*.3)

	# The square has a planted pedestrian edge beside the cyan basin.
	box(Vector3(-85.6,.067,-54.94),Vector3(13.4,.15,1.35),CURB)
	bench(Vector3(-91.0,.085,-54.40),0.0)
	for p in [Vector3(-91.0,.097,-55.53),Vector3(-86.9,.095,-55.52),Vector3(-75.9,.10,-50.67)]:
		box(p+Vector3.UP*.20,Vector3(.93,.39,.88),IVORY)
		models.place(&"bush",p+Vector3.UP*.29,Vector3(.83,.56,.79),p.x,Color.WHITE,false)
	for p in [Vector3(-91.0,.10,-56.0),Vector3(-71.8,.10,-55.98)]:
		lamp(p,PI*.5)
		civic_flag(p,PI*.5)
	blimp(Vector3(-42,29,-67))

	# A wooded rock cut closes the view behind the brick service yard.
	for i in 8:
		var p := Vector3(-147.5+i*4.95,4.35+sin(i*.67)*1.25,34.5+cos(i*.47)*.98)
		crag(p,Vector3(7.3,9.3,6.6),ROCK,i*.64)
		crag(p+Vector3.UP*4.45,Vector3(7.3,2.4,6.4),HEDGE,i*.99)
		pine(p+Vector3(-1.5,5.2,.30),.81+i%3*.15,.35+i%3*.18)
		pine(p+Vector3(1.3,5.22,-1.69),.69+i%4*.13,.55)
	box(Vector3(-120.95,.100,75.2),Vector3(1.59,.18,12.9),CURB)
	for p in [Vector3(-121.06,.105,77.78),Vector3(-122.01,.102,72.7)]:
		pallet(p)
	service_wall(Vector3(-121.99,.09,76.4),PI*.5)

	# Layer the wooded escarpment behind the hangars and under the radar truss.
	for i in 9:
		var p := Vector3(49.8+i*4.75,4.15+sin(i*.34)*1.26,-95.0+cos(i*.57)*1.52)
		crag(p,Vector3(7.85,10.95,7.0),ROCK,i*.80)
		crag(p+Vector3.UP*5.0,Vector3(7.95,2.3,7.1),HEDGE,i*.94)
		if i not in [3,4]:
			pine(p+Vector3(-1.48,6.03,.12),.8+i%4*.135,i%3*.23)
			pine(p+Vector3(1.55,5.97,-1.59),.74+i%3*.16,.39)
	box(Vector3(65.0,10.88,-94.5),Vector3(6.0,.40,6.0),YARD)
	for x in [46.0,80.8]:
		var p := Vector3(x,.10,-57.8)
		beam(p,p+Vector3.UP*7.5,.15,METAL)
		for lane in [-.47,.47]:
			box(p+Vector3(lane,7.42,.06),Vector3(.63,.42,.27),METAL)
			box(p+Vector3(lane,7.37,.22),Vector3(.48,.28,.05),WHITE)
	blimp(Vector3(84,32,-114))

	# Foam and irregular rocks connect the moving cascade to its basin.
	for i in 12:
		var pos := Vector3(110+(i-5.5)*.57,-1.12,-22.3+sin(i*.85)*.95)
		blob(pos,Vector3(.95,.47+(i%3)*.10,.81),Color("#e1f3ea"),i)
	for p in [Vector2(83,-2.8),Vector2(86,-3.1),Vector2(117,4.3),Vector2(121,-3.1),Vector2(85.83,6.55)]:
		models.place(&"rock",point(p,-.47),Vector3(2.1,1.55,1.96),p.x,Color.WHITE)
		models.place(&"fern",point(p+Vector2(.95,.58),.08),Vector3(.91,.67,.91),p.y,Color.WHITE,false)

	# Give the landing two planted edges and keep the open view toward the lighthouse.
	for side in [-1,1]:
		var p := Vector3(-13+side*3.96,-.13,-129.3)
		box(p+Vector3.UP*.39,Vector3(1.86,.80,1.69),IVORY)
		palm(p+Vector3.UP*.77,1.20)
		models.place(&"bush",p+Vector3(side*.30,.77,.50),Vector3(1.57,.79,1.35),side,Color.WHITE,false)
	bench(Vector3(-20.1,.08,-128.25),PI*.5)
	for z in [-132.0,-144.7,-155.8]:
		var p := Vector3(-22.7,.105,z)
		beam(p+Vector3.UP*2.98,p+Vector3(.65,2.98,0),.052,METAL)
		box(p+Vector3(.36,2.44,0),Vector3(.64,1.03,.053),Color("#408da8"))
		lettering("≈",p+Vector3(.35,2.42,.04),.41,WHITE)

func roadsides() -> void:
	# Fill undeveloped parcels in small groves and planted courts. Keep openings for access.
	for area in landscapes:
		for z in range(int(area.position.y),int(area.end.y),6):
			for x in range(int(area.position.x),int(area.end.x),6):
				var p := Vector2(x,z)+Vector2(rng.randf_range(-1.9,1.9),rng.randf_range(-1.9,1.9))
				if coastal_distance(p)<8.7 or not clear_space(p,Vector2(1.8,1.8),6.15):
					continue
				var style := rng.randf()
				var urban := p.x<29 and p.y<19 and p.y>-113
				if style<.55:
					plant_tree(p,rng.randi_range(3,4) if urban else rng.randi_range(0,4),rng.randf_range(3.1,6.25))
				elif style<.87:
					models.place(&"bush",point(p,-.1),Vector3(2.25,1.15,1.83),rng.randf()*TAU,Color.WHITE,false)
					models.place(&"fern",point(p+Vector2(.95,.12)),Vector3(.91,.59,.93),rng.randf()*TAU,Color.WHITE,false)
				else:
					models.place(&"rock",point(p,-.42),Vector3(2.95,1.48,2.42),rng.randf()*TAU,Color.WHITE,false)
	for a in [Vector2(-135,16),Vector2(-63,14),Vector2(-21,14),Vector2(56,32),Vector2(91,33),Vector2(121,33),Vector2(-61,-114),Vector2(42,-105),Vector2(138,-69),Vector2(-151,83)]:
		for offset in [-5.0,3.8]:
			var p: Vector2 = a+Vector2(offset,0)
			if clear_space(p,Vector2(.7,.7),5.6) and coastal_distance(p)>10.0:
				lamp(point(p),PI*.5)

func radar_dome(base: Vector3) -> void:
	if not models.place(&"radar",base-Vector3.UP*2.75,Vector3(6.6,5.5,6.6)):
		super.radar_dome(base)

func crane(p: Vector3) -> void:
	if not detailed or not models.place(&"crane",p-Vector3(5.06,0,0),Vector3(30.0,24.5,12.96),PI):
		super.crane(p)
		return
	for x in [-4.28,4.28]:
		for z in [-5.0,5.0]:
			box_collision(p+Vector3(x,.41,z),Vector3(1.47,.82,2.77))
			box_collision(p+Vector3(x,8.35,z),Vector3(.93,16.0,1.19))

func keep_countryside(p: Vector2) -> bool:
	for footprint in taken:
		if footprint.grow(1.60).has_point(p):
			return false
	return clear_of_trails(p,2.3)
