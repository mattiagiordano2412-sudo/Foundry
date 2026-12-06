extends "res://scripts/island/street_detail.gd"

# Each route follows a local landform and meets at least one existing road.
# The district number selects the architecture and public-space palette.
const LOCAL_STREETS := [
	[1,[Vector2(-1240,-645),Vector2(-1170,-580),Vector2(-1070,-570),Vector2(-985,-478),Vector2(-909,-318)]],
	[1,[Vector2(-1000,-455),Vector2(-921,-476),Vector2(-832,-506),Vector2(-721,-485),Vector2(-653,-553),Vector2(-580,-638)]],
	[1,[Vector2(-1280,-215),Vector2(-1210,-135),Vector2(-1092,-138),Vector2(-1000,-215)]],
	[1,[Vector2(-1320,-320),Vector2(-1450,-292),Vector2(-1495,-195),Vector2(-1450,-91),Vector2(-1390,-20)]],
	[1,[Vector2(-1160,65),Vector2(-1070,141),Vector2(-919,199),Vector2(-812,172),Vector2(-820,120)]],
	[3,[Vector2(-812,172),Vector2(-818,291),Vector2(-896,359),Vector2(-988,373),Vector2(-1040,415)]],
	[3,[Vector2(-518,193),Vector2(-636,201),Vector2(-699,292),Vector2(-741,369),Vector2(-873,416),Vector2(-990,621)]],
	[3,[Vector2(-1150,660),Vector2(-1201,784),Vector2(-1125,888),Vector2(-1015,859),Vector2(-920,795)]],
	[3,[Vector2(-920,795),Vector2(-827,924),Vector2(-690,994),Vector2(-547,981),Vector2(-448,930),Vector2(-315,855)]],
	[4,[Vector2(-320,345),Vector2(-432,397),Vector2(-518,439),Vector2(-645,421),Vector2(-731,507),Vector2(-723,646),Vector2(-590,860)]],
	[4,[Vector2(170,345),Vector2(261,403),Vector2(365,443),Vector2(433,507),Vector2(475,830)]],
	[3,[Vector2(480,-382),Vector2(377,-335),Vector2(283,-265),Vector2(242,-151),Vector2(301,-57),Vector2(382,-35),Vector2(500,-100)]],
	[3,[Vector2(480,315),Vector2(373,221),Vector2(325,110),Vector2(244,43),Vector2(138,-34),Vector2(162,-193),Vector2(242,-151)]],
	[2,[Vector2(475,830),Vector2(550,712),Vector2(644,653),Vector2(764,672),Vector2(820,800)]],
	[2,[Vector2(820,800),Vector2(880,924),Vector2(936,971),Vector2(940,1065),Vector2(1080,1150)]],
	[2,[Vector2(1100,375),Vector2(1183,333),Vector2(1317,365),Vector2(1411,421),Vector2(1440,500)]],
	[2,[Vector2(1000,620),Vector2(1011,550),Vector2(1111,511),Vector2(1210,524),Vector2(1282,563),Vector2(1330,620)]],
	[4,[Vector2(-1450,-735),Vector2(-1409,-853),Vector2(-1359,-946),Vector2(-1251,-980),Vector2(-1173,-913),Vector2(-1240,-645)]],
	[2,[Vector2(-580,-638),Vector2(-620,-732),Vector2(-552,-819),Vector2(-451,-852),Vector2(-305,-780)]],
	[2,[Vector2(-60,-875),Vector2(15,-777),Vector2(129,-748),Vector2(249,-722),Vector2(355,-746),Vector2(480,-630)]],
	[3,[Vector2(-518,193),Vector2(-479,28),Vector2(-358,-106),Vector2(-309,-232),Vector2(-322,-366),Vector2(-398,-480),Vector2(-580,-638)]],
	[3,[Vector2(-305,-780),Vector2(-272,-644),Vector2(-212,-525),Vector2(-129,-460),Vector2(-33,-370),Vector2(53,-361),Vector2(162,-193)]],
	[2,[Vector2(15,-777),Vector2(-56,-610),Vector2(53,-505),Vector2(159,-490),Vector2(280,-415),Vector2(377,-335)]],
	[3,[Vector2(-812,172),Vector2(-772,64),Vector2(-693,-38),Vector2(-691,-159),Vector2(-764,-233),Vector2(-909,-318)]],
	[4,[Vector2(-590,860),Vector2(-635,752),Vector2(-636,625),Vector2(-550,579),Vector2(-405,586)]],
	[2,[Vector2(540,1120),Vector2(586,1004),Vector2(685,982),Vector2(772,937),Vector2(820,800)]],
	[3,[Vector2(420,286),Vector2(372,366),Vector2(322,403),Vector2(261,403)]],

]

const WOODLANDS := [
	[Vector2(1115,-936),Vector2(685,455),.05,750],
	[Vector2(1508,-423),Vector2(270,580),.22,420],
	[Vector2(1185,-197),Vector2(378,293),.15,410],
	[Vector2(-986,-1125),Vector2(443,177),.24,285],
	[Vector2(-622,-439),Vector2(315,190),.63,235],
	[Vector2(-1325,520),Vector2(328,484),.66,340],
	[Vector2(-930,1130),Vector2(423,259),.65,285],
	[Vector2(232,-581),Vector2(322,198),.62,245],
	[Vector2(-18,-283),Vector2(305,233),.75,255],
	[Vector2(-606,-14),Vector2(342,166),.65,234],
	[Vector2(252,1034),Vector2(329,216),.90,225],
	[Vector2(650,1217),Vector2(285,128),.81,164],
	[Vector2(-461,1142),Vector2(246,219),.87,177],
	[Vector2(993,119),Vector2(142,247),.68,171],
]

const COURTYARD_DISTRICTS := [
	[Vector2(-1125,-105),Vector2(94,71),.37,1],
	[Vector2(-1011,-488),Vector2(82,63),-.19,1],
	[Vector2(-787,-346),Vector2(103,74),.33,1],
	[Vector2(-691,-551),Vector2(70,54),-.52,1],
	[Vector2(-940,82),Vector2(83,70),.26,1],
	[Vector2(-1210,189),Vector2(71,75),-.43,3],
	[Vector2(-1142,349),Vector2(101,58),.37,3],
	[Vector2(-1020,501),Vector2(81,63),.19,3],
	[Vector2(-895,672),Vector2(89,52),.41,3],
	[Vector2(-750,744),Vector2(91,63),.28,3],
	[Vector2(-490,476),Vector2(85,62),-.52,4],
	[Vector2(-584,630),Vector2(78,55),-.29,4],
	[Vector2(-226,662),Vector2(48,94),-.05,4],
	[Vector2(311,533),Vector2(70,64),.33,4],
	[Vector2(640,214),Vector2(73,50),-.35,3],
	[Vector2(867,173),Vector2(68,58),.33,3],
	[Vector2(382,-160),Vector2(88,63),.48,3],
	[Vector2(530,113),Vector2(81,75),.18,3],
	[Vector2(708,593),Vector2(92,75),-.40,2],
	[Vector2(950,463),Vector2(69,73),.19,2],
	[Vector2(1283,486),Vector2(86,53),-.52,2],
	[Vector2(1157,590),Vector2(86,51),.21,2],
	[Vector2(912,727),Vector2(68,79),-.31,2],
	[Vector2(800,1008),Vector2(93,56),.22,2],
	[Vector2(688,1130),Vector2(73,53),.36,2],
	[Vector2(-472,-740),Vector2(105,60),.32,2],
	[Vector2(50,-775),Vector2(101,75),-.57,2],
	[Vector2(282,-899),Vector2(99,64),-.78,2],
	[Vector2(-1356,-837),Vector2(81,57),.47,4],
	[Vector2(-1208,-799),Vector2(109,63),-.30,4],
	[Vector2(-412,-208),Vector2(83,61),.65,3],
	[Vector2(-244,-382),Vector2(79,57),.54,3],
	[Vector2(-164,-550),Vector2(84,51),.21,3],
	[Vector2(75,-455),Vector2(76,62),-.42,3],
	[Vector2(306,-497),Vector2(70,53),-.52,3],
	[Vector2(-520,-484),Vector2(77,54),-.36,3],
	[Vector2(-797,-120),Vector2(79,73),.52,1],
	[Vector2(-697,86),Vector2(80,61),.53,1],
	[Vector2(-721,-267),Vector2(97,52),.47,1],
	[Vector2(-838,300),Vector2(67,50),.45,3],
	[Vector2(-620,704),Vector2(72,52),-.33,4],
	[Vector2(651,1051),Vector2(72,56),.54,2],

]

const HEADLANDS := [
	[Vector2(-1685,-605),Vector2(135,62),.13],
	[Vector2(-1735,-185),Vector2(141,84),.31],
	[Vector2(-1715,405),Vector2(127,75),-.43],
	[Vector2(-1577,697),Vector2(133,75),.30],
	[Vector2(-1376,1068),Vector2(137,53),-.52],
	[Vector2(-977,1330),Vector2(124,59),.28],
	[Vector2(1567,756),Vector2(88,147),.28],
	[Vector2(1577,325),Vector2(77,154),-.23],
	[Vector2(1653,-146),Vector2(51,120),.25],
	[Vector2(1672,-523),Vector2(65,118),-.35],
]

const PLAZA_TILES := Color("#d0c3b4")
const HANDRAIL := Color("#ede2d2")
const CANOPY := [
	Color("#3b6239"),Color("#48693c"),Color("#587448"),Color("#6b8046"),Color("#82874d"),
]
const RIDGE_ROCK := Color("#908f91")
const HEDGE := Color("#49613b")

var patch_batches := {}
var crown_mesh: ArrayMesh
var built_fronts := 0
var added_streets: Array[PackedVector2Array] = []
var road_bounds_for_walks: Array[Rect2] = []
var district_lights: int = 0

func outer_neighborhoods() -> void:
	# Leave the approach to each of these parks open to the next district.
	for point in [Vector2(-710,-220),Vector2(-700,612),Vector2(326,123),Vector2(660,940),Vector2(1000,566)]:
		var origin := at(point)
		reserved_lots.append(Rect2(point-Vector2(26,20),Vector2(52,40)))
		pocket_park(origin)
	for i in 12:
		var origin := at(Vector2(1430-i*14.0,1100+i*5.2))
		if origin.y>-.6:
			palm(origin,1.25)
			bench(origin+Vector3(3,.03,4),-.34)
	flush()

func lettering(text: String, p: Vector3, height: float, color := WHITE, yaw := 0.0) -> void:
	super.lettering(text,p,height,color,yaw)
	if lean_rendering:
		var label: Label3D = get_child(-1)
		label.visibility_range_end = 96.0
		label.visibility_range_end_margin = 12.0

func terrain_color(p: Vector2, height: float, incline: float) -> Color:
	var original := super.terrain_color(p,height,incline)
	if height<.15 or height>135 or incline>.43:
		return original
	var fetch := contours.get_noise_2dv(p*.26)
	var flecks := contours.get_noise_2dv(p*1.72)
	var dryness := smoothstep(-.30,.64,fetch+flecks*.22)
	var canyon := smoothstep(19.0,64.0,height)
	var tint := Color("#537344").lerp(Color("#9b985f"),dryness)
	tint = tint.lerp(Color("#9c845b"),canyon*dryness*.69)
	return original.lerp(tint,.50)

func infill_routes() -> void:
	zone_rng.seed = 187351
	for route in walking_routes:
		var bounds := Rect2(route[0],Vector2.ZERO)
		for point in route:
			bounds = bounds.expand(point)
		road_bounds_for_walks.append(bounds.grow(18))
	for entry in LOCAL_STREETS:
		await world_slice()
		layout_local_street(entry[1],entry[0])
	# Give the major links a proper margin, even where they meet open land.
	for i in MAIN_ROADS.size():
		await world_slice()
		var route := road_segments[i]
		var mode := frontage_kind(route[route.size()/2])
		layout_fronts(route,mode,12.2, false)
		flush()

func populate_open_districts() -> void:
	for area in COURTYARD_DISTRICTS:
		enclosed_block(area[0],area[1],area[2],area[3])
	add_woodlands()
	rocky_headlands()
	civic_composition()
	alley_composition()
	port_composition()
	airfield_composition()
	creek_composition()
	lido_composition()
	join_paths()
	print("Urban detail: ",built_fronts," road-oriented buildings, ",added_streets.size()," connected local streets.")

func layout_local_street(points: Array, mode: int) -> void:
	var route := smooth_route(points,false)
	var accepted := PackedVector2Array()
	const CLEARANCE := 5.2
	for p in route:
		if ground(p)<.88 or point_reserved(p,CLEARANCE):
			break
		accepted.append(p)
	if accepted.size()<13:
		return
	if accepted.size()!=route.size():
		# Give truncated lanes a turning head and a clearly finished end.
		var goal := accepted[-1]
		var rounding := at(goal)
		column(rounding+Vector3.UP*.068,5.1,5.1,.10,ASPHALT,18)
		bench(rounding+Vector3(0,.15,5.8))
	var width := 8.6 if mode==1 or mode==4 else 6.7
	add_regional_road(accepted,width)
	added_streets.append(accepted)
	layout_fronts(accepted,mode,width,true)
	for side in [-1,1]:
		var shoulder := PackedVector2Array()
		for i in range(1,accepted.size()-1,2):
			var line := accepted[i-1].direction_to(accepted[i+1])
			var p: Vector2 = accepted[i]+line.orthogonal()*side*(width*.5+1.6)
			if not point_reserved(p,1.3) and ground(p)>.65:
				shoulder.append(p)
			else:
				flush_sidewalk(shoulder)
				shoulder.clear()
		flush_sidewalk(shoulder)
	flush()

func layout_fronts(route: PackedVector2Array, mode: int,width: float,local: bool) -> void:
	var station := 0.0
	var last_clip := 0
	var side_index := 0
	var along := 0.0
	for i in range(1,route.size()-1):
		along += route[i].distance_to(route[i-1])
		if along<station:
			continue
		var point := route[i]
		var tangent := route[i-1].direction_to(route[i+1])
		var normal := tangent.orthogonal()
		for side in [-1,1]:
			var district := mode if local else frontage_kind(point)
			var offset: Vector2 = normal*side
			var turn := atan2(-offset.x,-offset.y)+zone_rng.randf_range(-.12,.12)
			var w := zone_rng.randf_range(12.0,25.0)
			var d := zone_rng.randf_range(12.5,23.5)
			var curb := point+offset*(width*.5+2.35)
			var setback := zone_rng.randf_range(.8,2.7)+(4.0 if district==3 else 0.0)
			var pos := point+offset*(width*.5+d*.5+4.3+setback)+tangent*zone_rng.randf_range(-2.2,2.2)
			if not local and (district==0 or side_index%5==1):
				green_edge(curb+offset*2.7,district in [0,3],.3+zone_rng.randf()*.7)
			elif city_lot(pos,w,d,turn):
				subdivision_front(at(pos),Vector2(w,d),turn,district,side_index)
				if local or side_index%3!=0:
					frontage_apron(curb, pos, tangent, w*.78)
				if side_index%3==0:
					street_furniture(curb+offset*1.4,turn,district)
			elif side_index%3==1:
				green_edge(curb+offset*2.7,district in [0,3],zone_rng.randf())
			side_index += 1
		station = along+zone_rng.randf_range(14.5,23.5) if local else along+zone_rng.randf_range(23.0,39.0)
		if along-last_clip>111:
			last_clip = int(along)
			flush()

func point_reserved(p: Vector2,margin: float) -> bool:
	if reservation_has_point(p,margin):
		return true
	for car in road_keep_clear:
		if p.distance_squared_to(car)<81:
			return true
	return false

var placement_walk_bounds: Array[Rect2] = []

func extend_walk_bounds() -> void:
	while placement_walk_bounds.size()<walking_routes.size():
		var route:=walking_routes[placement_walk_bounds.size()]
		var bounds:=Rect2()
		if not route.is_empty():
			bounds=Rect2(route[0],Vector2.ZERO)
			for point in route: bounds=bounds.expand(point)
		placement_walk_bounds.append(bounds.grow(18.0))

func city_lot(p: Vector2,w: float,d: float,yaw: float) -> bool:
	var required := Rect2(p,Vector2.ZERO)
	var height := ground(p)
	if height<.82 or (p.y>12 and absf(p.x-canal_x(p.y))<68):
		return false
	for x in [-1,0,1]:
		for z in [-1,0,1]:
			var corner := p+Vector2(w*.5*x,d*.5*z).rotated(-yaw)
			if absf(ground(corner)-height)>2.0 or not away_from_road(corner,7.3):
				return false
			required = required.expand(corner)
	if reservation_hits(required.grow(2.4)):
		return false
	extend_walk_bounds()
	var protected_walk:=required.grow(4.0)
	for i in walking_routes.size():
		if not placement_walk_bounds[i].intersects(protected_walk):
			continue
		var route := walking_routes[i]
		for k in range(0,route.size(),4):
			if protected_walk.has_point(route[k]):
				return false
	for spot in road_keep_clear:
		if required.grow(7.0).has_point(spot):
			return false
	reserved_lots.append(required)
	return true

func subdivision_front(p: Vector3,dims: Vector2,yaw: float,mode: int,index: int) -> void:
	var style := index%7
	var w := dims.x
	var d := dims.y
	var tr := Transform3D(Basis(Vector3.UP,yaw),p)
	var color: Color = SHOP_COLORS[zone_rng.randi_range(0,SHOP_COLORS.size()-1)]
	var h := 3.35+zone_rng.randf_range(.15,3.8)
	if mode==1:
		h += zone_rng.randf_range(4.3,16)
	elif mode==2:
		color = PASTELS[style%4].lerp(PALE,.23)
		h += zone_rng.randf_range(1.5,9.0)
	if mode==4:
		foundry_unit(p,dims,yaw,index)
		built_fronts += 1
		return
	if mode in [1,2] and style==4 and not lean_rendering:
		pack_piece("medium" if h>14.2 else "small",p,Vector3(w,h,d),yaw,true)
		record("Fronti modulaires Quaternius",&"edificio",p)
		built_fronts += 1
		return
	var extra := (2.9 if mode==3 else 4.7) if style in [0,2,6] else 0.0
	var setback := .2 if style==3 else .65
	var ground_story := minf(h,3.35)
	box(tr*Vector3(0,-.6,0),Vector3(w,1.43,d),color.darkened(.16),false,yaw)
	box(tr*Vector3(0,h*.5,0),Vector3(w,h,d),color,true,yaw)
	box(tr*Vector3(0,h+.25,0),Vector3(w+.55,.48,d+.65),color.lightened(.20),false,yaw)
	if extra>0.0:
		box(tr*Vector3(w*.11,h+extra*.47,-d*.13),Vector3(w*.59,extra,d*.62),color.darkened(.10),false,yaw)
		box(tr*Vector3(w*.11,h+extra+.16,-d*.13),Vector3(w*.64,.27,d*.68),PALE,false,yaw)
	var plinth := color.lightened(.31)
	box(tr*Vector3(0,ground_story,d*.5+.15),Vector3(w+.35,.29,.45),plinth,false,yaw)
	var bays := 3 if mode==3 else (4 if w<20 else 5)
	var module := w/float(bays)
	for bay in bays:
		var x := (bay+.5)*module-w*.5
		var door := bay==bays/2
		box(tr*Vector3(x,1.61,d*.5+.035),Vector3(module*.81,2.75,.12),SHOP_FRONT,false,yaw)
		box(tr*Vector3(x,1.72,d*.5+.12),Vector3(module*.69,2.24,.08),
			BRASS if door and mode==1 else Color("#72909a"),false,yaw)
		if mode in [1,2] and not door:
			awning(tr*Vector3(x,2.97,d*.5+.86),module-.13,yaw,color.darkened(.20),style%3==1)
		elif door:
			box(tr*Vector3(x,3.03,d*.5+.65),Vector3(module+.02,.22,1.44),plinth,false,yaw)
	if h>5.0:
		for floor_index in range(1,ceili(h/3.2)):
			var y := 1.65+floor_index*3.1
			if y+.85>=h:
				break
			for side in [-1,1]:
				for bay in bays:
					var x := (bay+.5)*module-w*.5
					box(tr*Vector3(x,y,side*(d*.5+.04)),Vector3(module*.59,1.50,.095),GLASS.darkened(.22),false,yaw)
					if not lean_rendering:
						box(tr*Vector3(x,y-.82,side*(d*.5+.19)),Vector3(module*.69,.14,.33),plinth,false,yaw)
			if mode==2:
				box(tr*Vector3(0,y-.82,d*.5+setback),Vector3(w*.90,.24,setback*2.0+.45),plinth,false,yaw)
		box(tr*Vector3(w*.31,h+.67,-d*.25),Vector3(2.5,1.3,2.04),color.darkened(.22),false,yaw)
	# Roof silhouettes also change across a street, visible from hills and other buildings.
	if h>8.5 and style in [0,2,4,6]:
		var mechanical := tr*Vector3(w*.23,h+.57,d*.21)
		box(mechanical,Vector3(3.55,1.25,2.38),trim_roof(color),false,yaw)
		if style in [0,6] and not lean_rendering:
			for n in 3:
				column(mechanical+tr.basis*Vector3(-1.04+n*.99,.69,-.32),.34,.34,.11,METAL,8)
	elif style==3:
		box(tr*Vector3(-w*.26,h+.25,-d*.20),Vector3(w*.29,.45,d*.40),HEDGE,false,yaw)
		box(tr*Vector3(-w*.26,h+.58,-d*.20),Vector3(w*.16,.23,d*.23),POOL,false,yaw)
	var trim := color.darkened(.24)
	for side in [-1,1]:
		var wall: float = side*(w*.5+.054)
		for z in [-d*.29,d*.32]:
			box(tr*Vector3(wall,h*.49,z),Vector3(.11,h*.88,.29),trim,false,yaw)
		if mode in [1,2] and not lean_rendering:
			for floor_index in range(1,ceili(h/3.2)):
				var y := 1.65+floor_index*3.1
				if y+.85>=h:
					break
				box(tr*Vector3(wall,y,-d*.14),Vector3(.16,1.39,d*.39),GLASS.darkened(.28),false,yaw)
	if index%3==0:
		box(tr*Vector3(w*.29,1.15,-d*.5-.07),Vector3(1.70,2.29,.19),METAL,false,yaw)
		var rear := tr*Vector3(-w*.26,.08,-d*.5-.84)
		box(rear+Vector3.UP*.54,Vector3(1.55,1.08,.91),Color("#677363"),false,yaw)
		box(rear+Vector3.UP*1.10,Vector3(1.63,.18,.98),Color("#394a46"),false,yaw)
	if mode==3:
		box(tr*Vector3(w*.19,.28,d*.5+1.05),Vector3(3.55,.56,2.05),plinth,false,yaw)
		var hedge_color := HEDGE.lightened(zone_rng.randf()*.10)
		blob(tr*Vector3(-w*.30,.40,d*.5+.95),Vector3(w*.32,1.1,1.43),hedge_color,yaw)
		patio_screen(tr*Vector3(-w*.49,0,d*.5+3.45),w*.47,yaw)
	elif index%3==0:
		var sign_text: String = ["MERCATO","STUDIO","CAFFÈ","FARMACIA","LIBRERIA","RICAMBI","EMPORIO"][style]
		lettering(sign_text,tr*Vector3(0,3.57,d*.5+.39),.57,PALE,yaw)
	record("Fronte locale con lotto e ingresso",&"edificio",p)
	record("Soglie, vetrine e facciate laterali",&"dettaglio",p)
	built_fronts += 1

func trim_roof(color: Color) -> Color:
	return color.lerp(METAL,.46)

const BRASS := Color("#ab8850")
func awning(p: Vector3,width: float,yaw: float,color: Color,striped: bool) -> void:
	var frame := Basis(Vector3.UP,yaw)
	if not striped or lean_rendering:
		piece(cube,p,Vector3(width,.17,1.56),color,frame.rotated(frame.x,.13))
	else:
		for i in 6:
			piece(cube,p+frame*Vector3((i-2.5)*width/6.0,0,0),Vector3(width/6.0+.012,.17,1.56),
				color if i%2==0 else PALE,frame.rotated(frame.x,.13))

func patio_screen(p: Vector3,w: float,yaw: float) -> void:
	var orientation := Basis(Vector3.UP,yaw)
	box(p+orientation*Vector3(w*.5,.34,0),Vector3(w,.67,.13),PALE,false,yaw)
	for x in [0,w*.5,w]:
		box(p+orientation*Vector3(x,.41,0),Vector3(.34,.83,.31),CONCRETE,false,yaw)

func frontage_apron(curb: Vector2,bldg: Vector2,heading: Vector2,width: float) -> void:
	var join := curb.lerp(bldg,.76)
	var lateral := heading*width*.5
	if is_road_lane(curb):
		return
	# Match the segment length to the heightfield rather than projecting a
	# single long quad over a bank. Keep the existing underlying collision.
	var sections := clampi(ceili(curb.distance_to(join)/2.2),1,9)
	for strip in sections:
		var a := curb.lerp(join,float(strip)/sections)
		var b := curb.lerp(join,float(strip+1)/sections)
		# Two edge bays are independently checked at oblique corners.
		for bay in 2:
			var start := lateral*float(bay-1)
			var end := lateral*float(bay)
			var points := PackedVector2Array([a+start,a+end,b+end,b+start])
			var clear := true
			for q in points:
				if is_road_lane(q,.13) or absf(ground(q)-ground(a))>1.3:
					clear = false
					break
			if clear:
				ground_patch(points,.125,PLAZA_TILES)

func foundry_unit(p: Vector3,dims: Vector2,yaw: float,index: int) -> void:
	var length := dims.y
	var width := dims.x
	var frame := Transform3D(Basis(Vector3.UP,yaw),p)
	var tone := BRICK.lerp(CONCRETE,.08+.14*(index%3))
	if index%3==0:
		pack_piece("factory_b" if index%2==0 else "factory_p",p,Vector3(width,6.8,length),yaw,true)
	else:
		box(frame*Vector3(0,3.4,0),Vector3(width,6.8,length),tone,true,yaw)
		box(frame*Vector3(0,6.90,0),Vector3(width+.32,.42,length+.41),METAL,false,yaw)
		box(frame*Vector3(0,1.69,length*.5+.03),Vector3(width*.54,3.23,.12),METAL,false,yaw)
		for i in 3:
			box(frame*Vector3((i-1)*width*.24,4.93,length*.5+.08),Vector3(width*.19,.91,.17),SHOP_FRONT,false,yaw)
	for side in [-1,1]:
		bollard(frame*Vector3(side*width*.30,.14,length*.5+.63))
		if not lean_rendering:
			barrel(frame*Vector3(side*width*.43,.08,length*.5+1.07),Color("#6d7f78"))
	record("Capannone con corte carrabile",&"edificio",p)
	record("Portone, dissuasori e finestre alte",&"dettaglio",p)

var roadside_planter_foundations: Array[Dictionary] = []

func street_furniture(p: Vector2,yaw: float,mode: int) -> void:
	if point_reserved(p,.6) or not away_from_road(p,7.3) or ground(p)<.1:
		return
	var origin := at(p)
	lamp(origin,yaw+PI*.5)
	district_lights += 1
	if mode in [1,2]:
		palm(at(p+Vector2(1.9,1.1))-Vector3.UP*.04,1.11)
		if district_lights%2==0:
			bench(origin+Vector3(.9,.06,-1.7),yaw)
	elif district_lights%3==0:
		broadleaf(at(p+Vector2(1.3,.8))-Vector3.UP*.04,.93)
	if district_lights%5==1:
		var frame := Basis(Vector3.UP,yaw)
		var spot := origin+frame*Vector3(2.94,.06,-1.7)
		var ground_point := Vector2(spot.x,spot.z)
		if away_from_road(ground_point,9.0) and not point_reserved(ground_point,2.1):
			box(spot-Vector3.UP*.021,Vector3(3.0,.07,6.8),ASPHALT,false,yaw+PI*.5)
			box(spot+frame*Vector3(1.24,.006,0),Vector3(.080,.019,4.2),PALE,false,yaw+PI*.5)
			if mode!=0:
				grounded_roadside_planter(origin+frame*Vector3(-1.9,.05,-.3),Vector2(1.79,1.27),yaw)
	if not lean_rendering and district_lights%9==2 and mode in [1,2,3]:
		var frame := Basis(Vector3.UP,yaw)
		var shade := origin+frame*Vector3(-3.3,0,.2)
		for x in [-1.4,1.4]:
			box(shade+frame*Vector3(x,1.16,-.54),Vector3(.09,2.33,.11),METAL,false,yaw)
		box(shade+frame*Vector3(0,2.38,-.22),Vector3(3.2,.19,1.39),METAL,false,yaw)
		box(shade+frame*Vector3(0,1.39,-.56),Vector3(2.86,1.80,.045),SHOP_FRONT.lightened(.42),false,yaw)
		bench(shade+frame*Vector3(0,.1,-.28),yaw)


func green_edge(p: Vector2,trees: bool,scale_value: float) -> void:
	if not away_from_road(p,8.0) or point_reserved(p,1.0) or ground(p)<.5:
		return
	var origin := at(p)
	if trees:
		if scale_value>.62:
			broadleaf(origin,1.14)
		else:
			pine(origin,1.7,scale_value)
	else:
		shrub(origin,1.64)
	if scale_value>.71:
		crag(origin+Vector3(1.3,.24,-1.12),Vector3(1.43,.88,1.18),RIDGE_ROCK,scale_value)

func ground_patch(points: PackedVector2Array,lift: float,color: Color) -> void:
	var indices := Geometry2D.triangulate_polygon(points)
	if indices.is_empty():
		return
	if not patch_batches.has(color):
		var draw := SurfaceTool.new()
		draw.begin(Mesh.PRIMITIVE_TRIANGLES)
		patch_batches[color] = draw
	if is_instance_valid(detail_dressing) and points.size()==4 and color==PLAZA_TILES:
		detail_dressing.record_quad(at(points[0])+Vector3.UP*lift,at(points[1])+Vector3.UP*lift,
			at(points[3])+Vector3.UP*lift,at(points[2])+Vector3.UP*lift,1)
	var batch: SurfaceTool = patch_batches[color]
	for triangle_index in indices:
		var p := points[triangle_index]
		batch.set_normal(Vector3.UP)
		batch.add_vertex(Vector3(p.x,ground(p)+lift,p.y))

func flush() -> void:
	super.flush()
	for color: Color in patch_batches:
		var draw: SurfaceTool = patch_batches[color]
		var material := mat(color)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		surface(draw.commit(),detail_paving(color,false,true) if color==PLAZA_TILES and is_instance_valid(detail_dressing) else material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch_batches.clear()

func add_woodlands() -> void:
	var model := CylinderMesh.new()
	model.top_radius = .14
	model.bottom_radius = .61
	model.height = 1.0
	model.radial_segments = 6
	var surface_tool := SurfaceTool.new()
	for i in 3:
		surface_tool.append_from(model,0,Transform3D(Basis.IDENTITY.scaled(Vector3(1-.21*i,.56,.98-.21*i)),Vector3(0,.15+i*.24,0)))
	crown_mesh = surface_tool.commit()
	for wood in WOODLANDS:
		var middle: Vector2 = wood[0]
		var radii: Vector2 = wood[1]
		var wetness: float = wood[2]
		var count: int = wood[3]
		for i in count:
			var ray := Vector2.from_angle(zone_rng.randf()*TAU)
			var point: Vector2 = middle+ray*radii*sqrt(zone_rng.randf())
			if not away_from_road(point,16) or point_reserved(point,5.6) or forestry_path(point):
				continue
			var height := ground(point)
			if height<.85 or height>164:
				continue
			var p := Vector3(point.x,height,point.y)
			var strength := zone_rng.randf_range(.66,1.34)
			var color: Color = CANOPY[(i/8+int(wetness*2))%CANOPY.size()]
			if lake_inundates(point,.18):
				# Consume the original random choices without spawning in water;
				# keep surrounding forest, quest and connector placements stable.
				if wetness<.4 or i%4!=0:
					zone_rng.randf()
				if i%47==0:
					zone_rng.randf()
				continue
			if wetness<.4:
				var yaw := zone_rng.randf()*TAU
				if not has_meta(&"dawn_canopy_slot") or not Rect2(989,-346,29,25).has_point(point):
					piece(crown_mesh,p+Vector3.UP*(strength*5.2),Vector3(9.8,11.3,9.8)*strength,color,
						Basis(Vector3.UP,yaw))
					# The lower crown starts at (5.2 - .13 * 11.3) * strength,
					# not at the top of the original 2.4m short stem.
					column(p+Vector3.UP*(strength*3.00),.34*strength,.07*strength,6.20*strength,WOOD,7)
			elif i%4==0:
				broadleaf(p,1.6*strength)
			else:
				blob(p+Vector3.UP*(1.72*strength),Vector3(10.3,6.65,10.5)*strength,color,zone_rng.randf()*TAU)
			if i%3==0 and height<107.0:
				woodland_floor(point,i,wetness)
			if i%13==0:
				shrub(at(point+Vector2(.9,2))+Vector3.UP*.05,1.25)
				for k in range(2 if lean_rendering else 4):
					var footprint := point+Vector2.from_angle(k*2.38+i)*(.75+k*.46)
					if not lake_inundates(footprint,.08):
						grass_patch(at(footprint),.64+k*.16,k*2.04+i)
				record("Boschetto integrato nel paesaggio",&"paesaggio",p)
			if i%47==0:
				crag(p+Vector3(-4,.65,0),Vector3(5,2.3,4.6),RIDGE_ROCK,zone_rng.randf())
			if i%124==0:
				flush()
		flush()

func woodland_floor(point: Vector2,seed_value: int,wetness: float) -> void:
	# Break the flat lawn effect with irregular clusters under actual trees.
	# Each piece samples terrain independently, not the trunk's elevation.
	for k in range(3 if lean_rendering else 5):
		var q := point+Vector2.from_angle(seed_value*1.341+k*2.399)*(.72+k*.57)
		var h := ground(q)
		if h<1.6 or lake_inundates(q,.16) or is_road_lane(q,.65) or forestry_path(q):
			continue
		var steep := absf(ground(q+Vector2(1.0,.0))-h)+absf(ground(q+Vector2(.0,1.0))-h)
		if steep>.48 or absf(h-ground(point))>1.8:
			continue
		var base := at(q)
		var density := .44+.25*sin(seed_value+k*.81)
		if (seed_value+k)%5==0:
			shrub(base,density*1.65)
		elif k%2==0:
			crag(base+Vector3.UP*.115,Vector3(.43,.29,.34)*(1.0+density),RIDGE_ROCK,seed_value*.23)
		else:
			grass_patch(base,.51+density,seed_value*.43+k*2.1)
		if wetness<.4 and seed_value%9==0 and k==1:
			var end := q+Vector2.from_angle(seed_value*.71)*1.8
			if not forestry_path(end) and not is_road_lane(end,.55):
				beam(base+Vector3.UP*.15,at(end)+Vector3.UP*.15,.22,WOOD,.19)

func forestry_path(point: Vector2) -> bool:
	for i in mini(road_bounds_for_walks.size(),walking_routes.size()):
		if not road_bounds_for_walks[i].has_point(point):
			continue
		var route := walking_routes[i]
		for k in range(0,route.size(),4):
			if point.distance_squared_to(route[k])<79.0:
				return true
	return false

func join_paths() -> void:
	# Continue curbs, lamps, footpaths and ground cover beyond the capture points.
	for i in MAIN_ROADS.size():
		var route := road_segments[i]
		var skip := 5 if i!=0 else 6
		for side in [-1,1]:
			var verge := PackedVector2Array()
			for k in range(1,route.size()-1,skip):
				var center := route[k]
				var outward: Vector2 = route[k-1].direction_to(route[k+1]).orthogonal()*side
				var next_point: Vector2 = center+outward*8.9
				var zone := frontage_kind(center)
				var terrain := ground(next_point)
				var grade := absf(terrain-ground(center))
				var canal_cut := center.y>120 and absf(center.x-canal_x(center.y))<89
				if terrain<.2 or grade>2.65 or canal_cut or zone==0:
					flush_sidewalk(verge)
					verge.clear()
					if terrain>.5 and not canal_cut:
						green_edge(next_point+outward*3.1,true,.62)
					continue
				verge.append(next_point)
				if k%(skip*5)==1:
					street_furniture(next_point+outward*1.6,-center.angle_to(route[k-1]),zone)
			flush_sidewalk(verge)
			flush()
	for entry in [[Vector2(-1240,-645),"PORTO"],[Vector2(-580,-638),"LIDO"],[Vector2(480,-630),"AERODROMO"],
			[Vector2(790,300),"BORGO"],[Vector2(820,800),"MARINA"],[Vector2(-320,345),"VALLE"],
			[Vector2(-1340,420),"COLLINA"],[Vector2(910,-380),"CASCATA"]]:
		var p: Vector2 = entry[0]
		var side := Vector2(9.7,11.8)
		for n in 3:
			var spot := p+side.rotated(n*PI*.58)
			if not away_from_road(spot,8.0) or point_reserved(spot,2):
				continue
			var here := at(spot)
			signboard(here,entry[1],0)
			grounded_roadside_planter(here+Vector3(3.1,.035,1),Vector2(2.1,1.28),0)
			bench(here+Vector3(-2,.08,1.25))
			break
	flush()
	for i in walking_routes.size():
		var route := walking_routes[i]
		for k in range(5,route.size()-4,13):
			var p := route[k]
			var offset := route[k-2].direction_to(route[k+2]).orthogonal()*(3.1 if k%2==0 else -3.1)
			var edge := p+offset
			if point_reserved(edge,.7) or not away_from_road(edge,8.1) or ground(edge)<-.8:
				continue
			var pos := at(edge)
			shrub(pos,.91+zone_rng.randf()*.51)
			if k%3==0:
				crag(pos+Vector3(offset.x*.42,.29,offset.y*.42),Vector3(1.7,1.1,1.5),RIDGE_ROCK,zone_rng.randf()*TAU)
			if k%5==0:
				bench(pos+Vector3(offset.x*.38,.09,offset.y*.38),PI*.5)
		flush()

func flush_sidewalk(route: PackedVector2Array) -> void:
	if route.size()<2:
		return
	regional_strip(route,3.8,.115,PLAZA_TILES,false)
	for i in range(1,route.size()-1):
		var center := route[i]
		var direction := route[i-1].direction_to(route[i+1])
		var position := at(center)+Vector3.UP*.125
		box(position,Vector3(3.74,.013,.047),Color("#a1988e"),false,atan2(direction.x,direction.y))
		if i%4==0:
			var side := direction.orthogonal()
			var curb := center+side*1.72
			if away_from_road(curb,6.3) and not point_reserved(curb,.6):
				var origin := at(curb)
				box(origin+Vector3.UP*.14,Vector3(.21,.13,1.36),Color("#b2a693"),false,atan2(direction.x,direction.y))


func civic_composition() -> void:
	var square := Vector3(-1178,1.58,-327)
	for x in [-1200.5,-1150.0]:
		for z in [-360.7,-313.5]:
			var origin := Vector3(x,1.57,z)
			flower_box(origin,Vector2(3.9,1.7),0)
	for i in 7:
		var origin := Vector3(-1203.5+i*7.9,1.54,-357.1)
		lamp(origin)
		if i%2==0:
			crown_banner(origin+Vector3(.38,0,1.9))
	for z in [-311.6,-352.8]:
		ground_patch(PackedVector2Array([Vector2(-1206,z),Vector2(-1148,z),Vector2(-1148,z+1.4),Vector2(-1206,z+1.4)]),.137,Color("#b09e8c"))
	for k in 6:
		box(Vector3(-1195+k*1.32,1.524,-375),Vector3(.61,.018,8.1),WHITE)
	for n in 3:
		var p := Vector3(-1144,1.53,-354.5+n*10.0)
		bollard(p)
		box(p+Vector3(1.55,1.1,0),Vector3(.48,2.1,1.23),METAL)
	record("Facciata civica, arredi e stendardi",&"dettaglio",square)
	flush()

func grounded_roadside_planter(p: Vector3,dims: Vector2,yaw: float) -> Vector3:
	# Plant boxes are level objects, not a tilted decal. Sample their entire
	# footprint, set the rim at the high end, and bed a retaining footing
	# into the low end so there is no daylight under the box on a hill.
	var q := Vector2(p.x,p.z)
	var along:=Vector2(cos(yaw),-sin(yaw))
	var across:=Vector2(sin(yaw),cos(yaw))
	var corners:=PackedVector2Array()
	var hi:=ground(q)
	var lo:=hi
	for v:Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1),
			Vector2(-1,0),Vector2(1,0),Vector2(0,-1),Vector2(0,1)]:
		var corner:=q+along*(v.x*dims.x*.475)+across*(v.y*dims.y*.475)
		corners.append(corner)
		var h:=ground(corner)
		hi=maxf(hi,h)
		lo=minf(lo,h)
	# Support under flat boxes is recessed; steep ones read as a single
	# concrete planter on the uphill side and a retaining structure downhill.
	var rim:=hi+.020
	var foot:=lo-.155
	var thickness:=rim-foot
	var footing:=Vector3(q.x,foot+thickness*.5,q.y)
	box(footing,Vector3(dims.x*.965,thickness,dims.y*.965),PLAZA_TILES.darkened(.11),false,yaw)
	flower_box(Vector3(q.x,rim,q.y),dims,yaw)
	if hi-lo>.14:
		roadside_planter_foundations.append({"corners":corners,"bottom":foot,"top":rim,"location":q})
	return Vector3(q.x,rim+.427,q.y)

func flower_box(p: Vector3,dims: Vector2,yaw: float) -> void:
	box(p+Vector3.UP*.18,Vector3(dims.x,.36,dims.y),PLAZA_TILES,false,yaw)
	box(p+Vector3.UP*.36,Vector3(dims.x-.26,.17,dims.y-.23),HEDGE,false,yaw)
	for j in 8:
		var position := Vector3((j%4-1.5)*dims.x*.22,.54,((j/4)-.5)*dims.y*.39).rotated(Vector3.UP,yaw)
		blob(p+position,Vector3(.48,.37,.45),Color("#c46b89").lightened((j%3)*.10),.3*j)

func crown_banner(p: Vector3) -> void:
	banner(p)
	var yellow := Color("#e6bc53")
	box(p+Vector3(.36,3.76,.021),Vector3(.30,.078,.026),yellow)
	for i in 3:
		var x := p.x+.36+(i-1)*.098
		beam(Vector3(x,3.77,p.z+.024),Vector3(x+(i-1)*.029,3.99-absf(i-1)*.052,p.z+.026),.077,yellow)

func alley_composition() -> void:
	var wall := Vector3(-454.2,3.01,597.7)
	paint_decal(wall,preload("res://assets/island/onda.svg"),Vector2(5.5,2.47),PI*.5)
	paint_decal(Vector3(-441.01,4.19,580.67),preload("res://assets/island/riva.svg"),Vector2(4.34,2.39),-PI*.5)
	for i in 9:
		var z := 605.5-i*3.2
		box(Vector3(-449.75,1.501,z),Vector3(.12,.012,1.12),PALE)
	for z in [594.5,600.8,604.0]:
		var origin := Vector3(-453.8,1.50,z)
		pallet(origin)
		barrel(origin+Vector3(.26,0,.92),TEAL)
	for z in [583.8,593.8,600.5]:
		var p := Vector3(-441.1,4.95,z)
		beam(p-Vector3(.95,.1,0),p,.081,METAL)
		column(p-Vector3(.96,.18,0),.32,.24,.21,METAL,8)
		column(p-Vector3(.96,.31,0),.22,.22,.038,Color("#ffe6ad"),8)
	fence(Vector3(-475,1.5,611),Vector3(-456.3,1.5,611))
	fence(Vector3(-440.0,1.52,610.6),Vector3(-425,1.52,608.7))
	for n in 6:
		var q := Vector3(-432,2.4,607+n*1.8)
		box(q,Vector3(.18,.16,.53),PALE)
	water_tower(Vector3(-467,1.39,531),1.42)
	flush()

func port_composition() -> void:
	for i in 17:
		var p := Vector3(-1666.6,1.55,-932.6+i*4.85)
		bollard(p)
		box(p+Vector3(-1.9,-.83,0),Vector3(.15,1.78,1.32),METAL)
	for side in [-1,1]:
		var p := Vector3(-1657.3+side*7.9,1.58,-915)
		pallet(p)
		barrel(p+Vector3(.1,0,1.9),Color("#bb4a43"))
	for i in 5:
		var p := Vector3(-1610+i*13,1.5,-850)
		pack_piece("tank",p,Vector3(6.8,12.4+(i%2)*2.1,6.8),i*.25)
		record("Silo visibile dal terminal",&"struttura",p)
	for z in [-924.8,-912.4,-899.0,-891.2]:
		lamp(Vector3(-1649.6,1.6,z),PI)
	fence(Vector3(-1625,1.5,-852),Vector3(-1602,1.5,-850))
	flush()

func airfield_composition() -> void:
	for i in 7:
		var p := Vector3(625+i*16.5,AIRFIELD_HEIGHT+.08,-550.4)
		lamp(p,PI*.5)
	for i in 6:
		var p := Vector3(634+i*17,AIRFIELD_HEIGHT+.09,-571.6)
		if i%2==0:
			pallet(p)
		else:
			barrel(p,HEDGE)
		bollard(p+Vector3(1.25,0,-.8))
	var kiosk := Vector3(649.5,AIRFIELD_HEIGHT,-561.1)
	box(kiosk+Vector3.UP*1.68,Vector3(6.4,3.36,5.1),Color("#aeaaa3"),true)
	box(kiosk+Vector3.UP*3.52,Vector3(6.9,.45,5.62),METAL)
	box(kiosk+Vector3(3.23,2.21,0),Vector3(.08,1.35,4.08),SHOP_FRONT)
	box(kiosk+Vector3(3.28,1.48,0),Vector3(.21,.17,4.48),HANDRAIL)
	for t in [-1.35,0,1.35]:
		box(kiosk+Vector3(3.29,2.17,t),Vector3(.14,1.19,.079),HANDRAIL)
	for i in 18:
		var p := Vector2(649+i*8.8,-650+sin(i*.67)*9)
		var origin := at(p)
		pine(origin,1.5+zone_rng.randf()*.76,zone_rng.randf())
		if i%3==0:
			crag(origin+Vector3(3,.63,2),Vector3(6.7,4.36,6.21),RIDGE_ROCK,i*.44)
	flush()

func creek_composition() -> void:
	var shoulder := Vector2(CREEK_OFFSET.x,CREEK_OFFSET.z)
	for i in 42:
		var phase := i*.22
		var p := shoulder+Vector2(67+i*2.7,-32.1-9.2*sin(phase)-zone_rng.randf()*16)
		var origin := at(p)
		if origin.y<1.6 or not away_from_road(p,10):
			continue
		pine(origin,1.10+zone_rng.randf()*.84,zone_rng.randf())
		if i%3==0:
			crag(origin+Vector3(2,.33,-.74),Vector3(3.4,2.2,3.4),RIDGE_ROCK,i*.72)
			pack_piece("fern",origin+Vector3(-2,.04,1.2),Vector3(1.37,.93,1.32),i*.61)
	for i in 10:
		var p := at(shoulder+Vector2(75.8+i*1.29,12.5+sin(i)*3))
		shrub(p,.92+zone_rng.randf()*.5)
		crag(p+Vector3(1.2,.26,1.8),Vector3(1.8,1.0,1.6),RIDGE_ROCK,i*.36)
	flush()

func lido_composition() -> void:
	for i in 23:
		var x := -378+i*16.1
		var z := -910.4-(x+216)*.035+1.9*sin(i*.88)
		var pos := at(Vector2(x,z))
		if absf(x+237)>10:
			lamp(pos,PI*.5)
			if i%2==0:
				bench(pos+Vector3(-2.2,.04,-1.21),PI)
				flower_box(pos+Vector3(2.42,.09,-.58),Vector2(2.7,1.72),0)
		if i%3!=0:
			palm(pos+Vector3(2.7,.06,4.1),1.28+zone_rng.randf()*.3)
		if i%6==0:
			crown_banner(pos+Vector3(2,0,1.1))
	for side in [-1,1]:
		var q := Vector2(-237.0+side*4.0,-928.0)
		for i in range(1,21):
			var place := q+Vector2(0,-i*1.49)
			var pos := at(place)
			box(pos+Vector3.UP*.61,Vector3(.104,1.08,.111),HANDRAIL)
		var a := at(q)
		var b := at(q+Vector2(0,-15.0))
		var c := at(q+Vector2(0,-30.0))
		beam(a+Vector3.UP*1.21,b+Vector3.UP*1.21,.21,HANDRAIL)
		beam(b+Vector3.UP*1.21,c+Vector3.UP*1.21,.21,HANDRAIL)
	for i in range(1,13):
		var origin := at(Vector2(-236.8,-926.5-i*2.87))
		box(origin+Vector3.UP*.045,Vector3(7.28,.074,.115),Color("#a8a39c"))
	var ridge := Vector2(126,-1106)
	for i in 15:
		var pos := at(ridge+Vector2(i*8.1,-i*2.5+4*sin(i)))
		crag(pos+Vector3(0,2.0,0),Vector3(8.1,11.1+zone_rng.randf()*4,7.2),RIDGE_ROCK,i*.42)
		if i%2==0:
			pine(pos+Vector3(.61,5.1,-1.91),1.03,i*.1)
	flush()

func enclosed_block(center: Vector2, axis: Vector2, yaw: float, mode: int) -> void:
	var a := Vector2.from_angle(yaw)
	var b := a.orthogonal()
	if ground(center)<.9 or point_reserved(center,7.8):
		return
	var accepted := 0
	# Irregular enclosures with buildings facing a shared court and broad corners
	# opening toward the closest established street.
	for side in 4:
		var tangent := a if side%2==0 else b
		var outward := tangent.orthogonal()*(1 if side<2 else -1)
		var span := axis.x if side%2==0 else axis.y
		var depth := axis.y if side%2==0 else axis.x
		var count := maxi(2,floori(span/16))
		var turn := atan2(-outward.x,-outward.y)
		for j in count:
			if j==0 and side%2==0:
				continue
			var w := span/count*zone_rng.randf_range(.73,1.10)
			var d := zone_rng.randf_range(11.9,25.9)
			var p := center+outward*(depth*.5+zone_rng.randf_range(-6.0,6.5))+tangent*((j+.5)*span/count-span*.5)
			if not city_lot(p,w,d,turn):
				continue
			subdivision_front(at(p),Vector2(w,d),turn,mode,built_fronts)
			var entry := p-outward*(d*.5+2.6)
			if not point_reserved(entry,.8):
				if j%2==0:
					street_furniture(entry,turn,mode)
				elif mode!=4:
					green_edge(entry,false,.75)
			accepted += 1
	if accepted<2:
		flush()
		return
	var left := a*axis.x*.30
	var right := b*axis.y*.31
	if not point_reserved(center,3):
		ground_patch(PackedVector2Array([center-left-right,center+left-right,center+left+right,center-left+right]),.102,
			Color("#978e82") if mode==4 else Color("#bcaa95"))
		for i in 4:
			var p := center+a*(i-1.5)*axis.x*.13+b*axis.y*.19
			if point_reserved(p,1.4) or not away_from_road(p,8.7):
				continue
			var spot := at(p)
			if mode==4:
				pallet(spot)
			else:
				flower_box(spot,Vector2(2.48,1.75),yaw)
				if i%2==0:
					broadleaf(spot+Vector3(2.5,0,.7),1.12)
				else:
					bench(spot+Vector3(.34,.04,1.65),yaw)
		record("Corte interna con fronti sfalsati",&"struttura",at(center))
	flush()

func rocky_headlands() -> void:
	for cluster in HEADLANDS:
		var center: Vector2 = cluster[0]
		var span: Vector2 = cluster[1]
		var inclination: float = cluster[2]
		for i in 34:
			var a := zone_rng.randf_range(-1,1)
			var b := zone_rng.randf_range(-1,1)
			var point := center+Vector2(a*span.x,b*span.y).rotated(inclination)
			var origin := at(point)
			if not away_from_road(point,23) or forestry_path(point) or origin.y<SEA_LEVEL-.7 or point_reserved(point,6):
				continue
			var size_value := zone_rng.randf_range(.66,1.30)
			var color := RIDGE_ROCK.lightened((i%5-2)*.036)
			if coastal_distance(point)<81:
				crag(origin+Vector3.UP*(2.2*size_value),Vector3(8.9,5.7,8.2)*size_value,color,inclination+i*.37)
			elif i%3==0:
				crag(origin+Vector3.UP*(1.9*size_value),Vector3(11.3,6.02,9.4)*size_value,color,inclination+i*.37)
			else:
				pine(origin,1.42+size_value*.68,zone_rng.randf())
		flush()
