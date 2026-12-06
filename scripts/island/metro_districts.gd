extends "res://scripts/island/metro_region.gd"

const HILL_STREETS := [
	[District.HILLS,9.8,[Vector2(-1450,220),Vector2(-1502,312),Vector2(-1450,465),Vector2(-1340,420)]],
	[District.HILLS,9.1,[Vector2(-1340,420),Vector2(-1292,471),Vector2(-1242,531),Vector2(-1160,533),Vector2(-1105,479),Vector2(-1084,402)]],
	[District.HILLS,8.5,[Vector2(-1450,465),Vector2(-1432,542),Vector2(-1367,619),Vector2(-1281,646),Vector2(-1184,622),Vector2(-1150,660)]],
	[District.HILLS,8.4,[Vector2(-1292,471),Vector2(-1339,548),Vector2(-1331,665),Vector2(-1317,756),Vector2(-1252,845)]],
	[District.HILLS,8.0,[Vector2(-1242,531),Vector2(-1243,596),Vector2(-1212,680),Vector2(-1257,756),Vector2(-1252,845)]],
	[District.HILLS,9.8,[Vector2(-1150,660),Vector2(-1089,616),Vector2(-1018,587),Vector2(-964,608),Vector2(-905,662),Vector2(-920,795)]],
	[District.HILLS,8.8,[Vector2(-1084,402),Vector2(-1008,382),Vector2(-957,422),Vector2(-970,502),Vector2(-1018,587)]],
	[District.HILLS,9.2,[Vector2(-920,795),Vector2(-1009,828),Vector2(-1131,867),Vector2(-1252,845),Vector2(-1318,805),Vector2(-1397,744),Vector2(-1432,670),Vector2(-1367,619)]],
	[District.HILLS,8.6,[Vector2(-1089,616),Vector2(-1042,682),Vector2(-1032,740),Vector2(-1009,828)]],
	[District.HILLS,7.5,[Vector2(-1331,665),Vector2(-1301,697),Vector2(-1260,710),Vector2(-1212,680)]],
	[District.HILLS,7.6,[Vector2(-1367,619),Vector2(-1411,581),Vector2(-1455,615),Vector2(-1432,670)]],
	[District.HILLS,8.9,[Vector2(-905,662),Vector2(-849,677),Vector2(-813,737),Vector2(-828,805),Vector2(-749,846),Vector2(-590,860)]],
	[District.HILLS,7.4,[Vector2(-1009,828),Vector2(-959,889),Vector2(-898,909),Vector2(-860,887),Vector2(-828,805)]]
]
const BOROUGH_STREETS := [
	[District.LIDO,9.0,[Vector2(500,-100),Vector2(586,-70),Vector2(672,-81),Vector2(747,-49),Vector2(852,-34),Vector2(1000,-140)]],
	[District.LIDO,9.8,[Vector2(480,315),Vector2(532,246),Vector2(606,204),Vector2(688,169),Vector2(758,184),Vector2(827,248),Vector2(790,300)]],
	[District.LIDO,7.4,[Vector2(586,-70),Vector2(609,21),Vector2(590,78),Vector2(547,142),Vector2(532,246)]],
	[District.LIDO,8.4,[Vector2(672,-81),Vector2(718,-3),Vector2(705,67),Vector2(667,104),Vector2(688,169)]],
	[District.LIDO,8.6,[Vector2(747,-49),Vector2(783,17),Vector2(797,64),Vector2(853,80),Vector2(850,85)]],
	[District.LIDO,8.3,[Vector2(852,-34),Vector2(909,24),Vector2(944,61),Vector2(940,106),Vector2(905,132),Vector2(853,80)]],
	[District.LIDO,9.6,[Vector2(850,85),Vector2(811,123),Vector2(758,184)]],
	[District.LIDO,7.8,[Vector2(590,78),Vector2(630,116),Vector2(667,104),Vector2(749,113),Vector2(811,123)]],
	[District.LIDO,7.4,[Vector2(606,204),Vector2(637,252),Vector2(657,310),Vector2(790,300)]],
	[District.LIDO,8.4,[Vector2(827,248),Vector2(887,271),Vector2(950,294),Vector2(1011,332),Vector2(1100,375)]],
	[District.LIDO,8.6,[Vector2(887,271),Vector2(899,223),Vector2(886,165),Vector2(905,132)]],
	[District.LIDO,7.7,[Vector2(905,132),Vector2(977,117),Vector2(1012,145),Vector2(1031,202),Vector2(1000,256),Vector2(950,294)]],
]
const VALLEY_STREETS := [
	[District.SERVICE,10.2,[Vector2(-320,345),Vector2(-385,393),Vector2(-444,431),Vector2(-495,502),Vector2(-550,511),Vector2(-561,533),Vector2(-561,559),Vector2(-560,594),Vector2(-511,629),Vector2(-418,656),Vector2(-330,682),Vector2(-324,747),Vector2(-315,855)]],
	[District.SERVICE,9.5,[Vector2(-518,193),Vector2(-605,241),Vector2(-648,313),Vector2(-617,401),Vector2(-541,466),Vector2(-495,502)]],
	[District.SERVICE,9.5,[Vector2(-617,401),Vector2(-638,490),Vector2(-651,525),Vector2(-651,568),Vector2(-602,600),Vector2(-546,676),Vector2(-491,724),Vector2(-432,759),Vector2(-315,855)]],
	[District.SERVICE,10.3,[Vector2(170,345),Vector2(256,416),Vector2(366,458),Vector2(451,542),Vector2(457,681),Vector2(475,830)]],
	[District.SERVICE,8.7,[Vector2(451,542),Vector2(542,565),Vector2(653,628),Vector2(687,723),Vector2(820,800)]],
	[District.SERVICE,8.2,[Vector2(475,830),Vector2(424,944),Vector2(433,1026),Vector2(540,1120)]],
	[District.SERVICE,8.9,[Vector2(135,855),Vector2(223,950),Vector2(320,963),Vector2(424,944)]],
	[District.SERVICE,8.6,[Vector2(-315,855),Vector2(-419,886),Vector2(-486,965),Vector2(-463,1068),Vector2(-320,1110)]],
]
const HILL_PLAZA := [
	Vector2(-1334,635),Vector2(-1288,633),Vector2(-1266,671),Vector2(-1280,701),Vector2(-1324,690)
]
const BOROUGH_PLAZA := [
	Vector2(698,169),Vector2(737,166),Vector2(749,188),Vector2(720,218),Vector2(686,201)
]
const STUDIO_SQUARE := [
	Vector2(254,702),Vector2(367,701),Vector2(384,747),Vector2(340,774),Vector2(250,752)
]
const LIDO_BOULEVARD := [
	Vector2(-305,-780),Vector2(-321,-813),Vector2(-317,-846),Vector2(-293,-871),
	Vector2(-253,-879),Vector2(-206,-879),Vector2(-160,-875),Vector2(-113,-879),Vector2(-60,-875),
]
# A distinct line of hotels behind the dunes. Keep the low shore-facing
# fronts in front of this, rather than replacing them with tall walls.
const LIDO_SKYLINE := [
	[Vector2(-288,-846),Vector2(22,22),33.0,.07,0],
	[Vector2(-260,-846),Vector2(23,25),48.0,-.18,2],
	[Vector2(-228,-842),Vector2(26,21),29.0,.21,4],
	[Vector2(-197,-856),Vector2(20,22),44.0,-.10,1],
	[Vector2(-169,-850),Vector2(23,24),57.0,.07,5],
	[Vector2(-137,-846),Vector2(26,20),37.0,.27,3],
	[Vector2(-109,-852),Vector2(19,22),46.0,-.18,4],
	[Vector2(-81,-848),Vector2(23,18),31.0,.14,0],
	[Vector2(-126,-801),Vector2(22,24),39.0,.09,1],
	[Vector2(35,-831),Vector2(24,22),37.0,.20,3],
	[Vector2(70,-825),Vector2(24,21),49.0,-.22,5],
	[Vector2(104,-813),Vector2(21,24),34.0,.25,2],
	[Vector2(137,-804),Vector2(23,21),44.0,-.12,3],
	[Vector2(170,-795),Vector2(21,20),30.0,.20,0],
	[Vector2(210,-785),Vector2(20,21),40.0,.24,1],
]
const LIDO_FRONTAGE := [
	Vector2(-322,-896),Vector2(-259,-908),Vector2(-220,-906),Vector2(-194,-903),
	Vector2(-137,-898),Vector2(-102,-901),Vector2(-75,-910),Vector2(-41,-903),
	Vector2(-8,-904),Vector2(24,-913),Vector2(53,-919),Vector2(88,-926),
	Vector2(121,-934),Vector2(152,-939),Vector2(182,-951),Vector2(219,-960),
	Vector2(-313,-918),Vector2(-279,-926),Vector2(-211,-918),Vector2(-148,-913),
	Vector2(-52,-917),Vector2(-16,-928),Vector2(39,-942),Vector2(70,-948),Vector2(108,-954),Vector2(146,-971),
]
const PROMENADE_STOPS := [
	[Vector2(-502,-882),Vector2(-540,-948),-.59],
	[Vector2(-391,-871),Vector2(-404,-952),-.29],
	[Vector2(-316,-881),Vector2(-308,-950),.15],
	[Vector2(-121,-900),Vector2(-117,-954),2.98],
	[Vector2(-57,-893),Vector2(-51,-960),-.43],
	[Vector2(45,-908),Vector2(52,-988),-.29],
	[Vector2(137,-948),Vector2(137,-1003),-.67],
	[Vector2(206,-980),Vector2(222,-1050),-.54],
]

var lido_boulevard_path: PackedVector2Array

func layout_district_streets() -> void:
	super.layout_district_streets()
	for entry in HILL_STREETS+BOROUGH_STREETS+VALLEY_STREETS:
		register_city_street(entry[2],entry[1],entry[0])
		flush()


func hillside() -> void:
	hillside_amenities()
	public_market(Vector2(-1306,665),.22,HILL_PLAZA,District.HILLS)
	place_open_shopfronts([
		[Vector2(-1322,712),-.41,District.HILLS,0],
		[Vector2(-1223,704),2.88,District.HILLS,2],
		[Vector2(-1121,604),1.61,District.HILLS,3],
		[Vector2(-1279,595),.12,District.HILLS,4],
		[Vector2(-1066,799),.48,District.HILLS,5],
	])
	for street in street_groups:
		if street.district!=District.HILLS:
			continue
		terrace_houses(street)
	for i in 6:
		var x := -1424.0+i*18.7
		var point := Vector2(x,741.0+sin(i*.67)*15.9)
		var p := at(point)
		var yaw := .22+i*.034
		var edge := p+Vector3(0,-.55,0)
		if away_from_road(point,12):
			retaining_strip(edge,13.2,2.1,yaw)
			bench(p+Vector3(1.7,.14,2.2),yaw)
			broadleaf(p+Vector3(-3.2,.03,3.8),1.04)
	flush()

func terrace_houses(street: Dictionary) -> void:
	var route: PackedVector2Array = street.path
	var width: float = street.width
	var i := 6
	var placed := 0
	while i<route.size()-4:
		var p := route[i]
		var line := route[i-2].direction_to(route[i+2])
		var across := line.orthogonal()
		for side in [-1,1]:
			var normal: Vector2 = across*side
			var turn := atan2(-normal.x,-normal.y)+metro_rng.randf_range(-.25,.25)
			var dimensions := Vector2(metro_rng.randf_range(9.2,18.1),metro_rng.randf_range(10.0,15.2))
			var origin := p+normal*(width*.5+dimensions.y*.5+metro_rng.randf_range(3.8,7.8))
			if city_lot(origin,dimensions.x,dimensions.y,turn):
				terrace_house(at(origin),dimensions,turn,placed+10)
				frontage_apron(p+normal*(width*.5+1.68),origin,line,dimensions.x*.70)
				placed += 1
		i += metro_rng.randi_range(5,9)
		if placed%13==0:
			flush()
	pavements_for_city(route,width,District.HILLS)
	flush()

func terrace_house(p: Vector3,dims: Vector2,yaw: float,style: int) -> void:
	var frame := Basis(Vector3.UP,yaw)
	var t := Transform3D(frame,p)
	var warm := [Color("#cab294"),Color("#c79d83"),Color("#ddc5a0"),Color("#bbac93"),Color("#b2b7a5")] as Array
	var color: Color = warm[style%warm.size()]
	var h := 3.4+float(style%5)*.81
	var w := dims.x
	var d := dims.y
	var min_ground := p.y
	for x in [-.5,.5]:
		for z in [-.5,.5]:
			var corner := planar(t*Vector3(w*x,0,d*z))
			min_ground=minf(min_ground,ground(corner))
	var depth := clampf(p.y-min_ground+.22,.31,3.8)
	box(t*Vector3(0,-depth*.5,0),Vector3(w+.46,depth+.07,d+.44),color.darkened(.24),false,yaw)
	box(t*Vector3(0,h*.5,0),Vector3(w,h,d),color,true,yaw)
	if style%3==0:
		gabled_roof(t,h,w,d,clampf(w*.10,.91,1.52),Color("#8e6e5c"),style%2==0)
	elif style%3==1:
		box(t*Vector3(0,h+.075,0),Vector3(w+.31,.22,d+.35),METRO_LIGHT,false,yaw)
		box(t*Vector3(-w*.1,h+.49,-d*.13),Vector3(w*.67,.91,d*.72),color.lightened(.10),false,yaw)
		box(t*Vector3(-w*.1,h+.93,-d*.13),Vector3(w*.69,.21,d*.74),Color("#606e74"),false,yaw)
	else:
		box(t*Vector3(0,h+.13,0),Vector3(w+.65,.32,d+.63),METRO_LIGHT,false,yaw)
		box(t*Vector3(-w*.18,h+.37,-d*.18),Vector3(w*.46,.26,d*.48),Color("#687e72"),false,yaw)
	home_entry(t,w,d,style,color)
	if h>4.6:
		for side in [-1,1]:
			architect_window(t,Vector3(w*.24*side,h-1.10,d*.5),w*.26,1.13,color)
		if style%2==0:
			terrace_guard(t,Vector3(0,h-1.73,d*.5+.44),w*.77,0.0,color)
	for k in [-1,1]:
		var edge := t*Vector3(w*.235*k,1.58,-d*.5-.045)
		box(edge,Vector3(w*.24,1.35,.107),METRO_DEEP,false,yaw)
		box(edge-t.basis.z*.071,Vector3(w*.213,1.17,.063),METRO_GLASS.darkened(.14),false,yaw)
		var side := t*Vector3(w*.5*k,1.8,-d*.19)
		box(side+t.basis.x*k*.058,Vector3(.13,1.3,1.85),METRO_DEEP,false,yaw)
		box(side+t.basis.x*k*.127,Vector3(.04,1.09,1.61),METRO_GLASS,false,yaw)
	var step := t*Vector3(0,.177,d*.5+1.05)
	var approach_xz := planar(t*Vector3(0,0,d*.5+4.0))
	var approach := at(approach_xz)+Vector3.UP*.135
	if not is_road_lane(approach_xz,1.22):
		residential_walk(step,approach,color.lerp(METRO_PAVERS,.67))
	for k in [-1,1]:
		var retaining := at(planar(t*Vector3(k*w*.31,0,d*.5+2.35)))
		retaining_strip(retaining-Vector3.UP*.19,w*.265,.62,yaw)
	var side := 1 if style%3==1 else -1
	var pot := at(planar(t*Vector3(w*.33*side,0,d*.5+2.82)))+Vector3.UP*.08
	flower_box(pot,Vector2(2.42,1.70),yaw)
	if style%4==0:
		palm(at(planar(t*Vector3(w*.63,0,-d*.33))),1.11)
	elif style%4==1:
		broadleaf(at(planar(t*Vector3(-w*.63,0,-d*.38))),1.0)
	record("Casa terrazzata della collina",&"edificio",p)
	record("Veranda, giardino e contenimento",&"dettaglio",p)

func retaining_strip(p: Vector3,width: float,height: float,yaw: float) -> void:
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	box(p+Vector3.UP*height*.43,Vector3(width,height,.36),METRO_PAVERS,false,yaw)
	box(p+Vector3.UP*(height+.08),Vector3(width+.22,.15,.57),METRO_LIGHT,false,yaw)
	if lean_rendering:
		return
	for i in range(-floori(width/3.2), floori(width/3.2)+1):
		box(t*Vector3(i*1.52,height*.48,.187),Vector3(.059,height*.77,.035),METRO_PAVERS.darkened(.17),false,yaw)

func suburb() -> void:
	suburb_amenities()
	public_market(Vector2(718,185),-.36,BOROUGH_PLAZA,District.LIDO)
	place_open_shopfronts([
		[Vector2(691,209),.36,District.LIDO,4],
		[Vector2(738,216),-.28,District.LIDO,0],
		[Vector2(729,139),1.36,District.LIDO,2],
		[Vector2(864,128),2.64,District.LIDO,3],
		[Vector2(604,123),.57,District.LIDO,1],
		[Vector2(915,252),-.13,District.LIDO,5],
	])
	fill_street_group(District.LIDO,false)
	borough_orchards()
	flush()

func borough_orchards() -> void:
	for area in [[Vector2(607,28),53.0,.48],[Vector2(848,156),46.0,-.48],[Vector2(1027,85),42.0,.56]]:
		var center: Vector2 = area[0]
		var span: float = area[1]
		var angle: float = area[2]
		var a := Vector2.from_angle(angle)
		var b := a.orthogonal()
		for row in 5:
			for n in 7:
				var p := center+a*((n-3)*span/7.0)+b*((row-2)*span/5.0)+Vector2(metro_rng.randf_range(-1,1),metro_rng.randf_range(-1,1))
				if point_reserved(p,1.3) or not away_from_road(p,10.4):
					continue
				var origin := at(p)
				broadleaf(origin,.73+float(n%4)*.11)
				if n%3==0:
					shrub(origin+Vector3(.84,.06,1.83),.73)
		record("Frutteto tra le case del borgo",&"paesaggio",at(center))
		flush()

func valley() -> void:
	super.valley()
	reserve_court(STUDIO_SQUARE)
	metro_paving_polygon(STUDIO_SQUARE,.132,METRO_PAVERS)
	public_market(Vector2(-270,751),1.0,CANAL_MARKET,District.CANAL)
	place_open_shopfronts([
		[Vector2(-306,723),.53,District.CANAL,1],
		[Vector2(-243,731),-.49,District.CANAL,2],
		[Vector2(-335,793),.45,District.CANAL,4],
		[Vector2(257,722),-.59,District.CANAL,0],
		[Vector2(292,754),2.18,District.CANAL,3],
		[Vector2(366,714),.35,District.CANAL,5],
		[Vector2(82,750),.35,District.SERVICE,2],
		[Vector2(-426,491),.27,District.SERVICE,1],
	])
	fill_street_group(District.SERVICE,false)
	for i in 7:
		var origin := at(Vector2(260+i*16.5,737+sin(i*.39)*5))
		if i%2==0:
			pavilion(origin,i*.16,District.CANAL,i)
		else:
			cafe_chairs(origin,i*.18,3,RETAIL_COLORS[(i+3)%RETAIL_COLORS.size()])
		lamp(origin+Vector3(-3.8,.05,4))
	footbridge_at_canal(698.0)
	footbridge_at_canal(1002.0)
	flush()

func footbridge_at_canal(z: float) -> void:
	var x := canal_x(z)
	var a := at(Vector2(x-74,z))+Vector3.UP*.015
	var left_top := Vector3(x-46,3.12,z)
	var right_top := Vector3(x+44,3.12,z)
	var b := at(Vector2(x+74,z))+Vector3.UP*.015
	port_ramp_section(a,left_top,METRO_PAVERS)
	port_ramp_section(right_top,b,METRO_PAVERS)
	box((left_top+right_top)*.5-Vector3.UP*.13,Vector3(90,.25,6.6),METRO_ROOF,true)
	for side in [-1,1]:
		var offset := Vector3(0,1.0,side*3.23)
		beam(a+offset,left_top+offset,.115,METRO_DEEP)
		beam(left_top+offset,right_top+offset,.115,METRO_DEEP)
		beam(right_top+offset,b+offset,.115,METRO_DEEP)
		for i in 16:
			var p := left_top.lerp(right_top,float(i)/15)+Vector3(0,.52,side*3.23)
			box(p,Vector3(.116,1.08,.114),METRO_DEEP)
	for i in 6:
		var pillar := left_top.lerp(right_top,(i+.5)/6.0)+Vector3.DOWN*2.7
		column(pillar,.54,.41,5.25,METRO_PAVERS,10)
	for side in [-1,1]:
		var p := Vector2(canal_x(z)+side*80.3,z)
		path([p+Vector2(side*6,11),p,p+Vector2(-side*6.2,0)],3.7,METRO_PAVERS)
	record("Passerella del parco del canale",&"struttura",(left_top+right_top)*.5)

func lido() -> void:
	super.lido()
	for j in PROMENADE_STOPS.size():
		var pair: Array = PROMENADE_STOPS[j]
		var origin: Vector2 = pair[0]
		var shore: Vector2 = pair[1]
		var yaw: float = pair[2]
		var accepted := find_parcel(origin,Vector2(13.5,9.6),yaw,13,j)
		if accepted.is_finite():
			open_store(at(accepted)+Vector3.UP*.02,yaw,District.LIDO,j,13.5,9.6)
		var before := origin.lerp(shore,.17)
		var middle := origin.lerp(shore,.54)+Vector2(3.2,1.9)
		path([before,middle],3.15,Color("#a49b89"))
		beach_link(middle,shore,j+5)
		var terrace := at(middle)
		if terrace.y>SEA_LEVEL+.4:
			cafe_chairs(terrace+Vector3(6.7,.03,1.5),yaw,3,PASTELS[j%4])
			bicycle_racks(terrace+Vector3(-2.2,.03,2.1),yaw)
		var p := at(shore)
		if p.y>SEA_LEVEL+.25:
			for k in 3:
				umbrella(p+Vector3((k-1)*3.9,.04,-3.3),PASTELS[(j+k)%4],1.22)
	flush()

func lido_cityfront() -> void:
	# Add this neighborhood after the other districts' layouts are fixed.
	# Inserting a road in their older shared placement order moved fallback
	# rest stops even outside Lido. Their prior roads and lots are retained.
	register_city_street(LIDO_BOULEVARD,9.3,District.LIDO)
	lido_boulevard_path=metro_roads[-1]
	for record_row: Dictionary in inventory:
		if record_row.name=="Fronte Art déco" and record_row.position.z<-870.0:
			var q: Vector2 = planar(record_row.position)
			reserved_lots.append(Rect2(q-Vector2(13.55,11.10),Vector2(27.1,22.2)))
	var made := 0
	var facades := 0
	var actual: Array[Vector3] = []
	for row in LIDO_SKYLINE:
		if made>=8:
			break
		var probe: Vector2=row[0]
		var dim: Vector2=row[1]
		var turn: float=row[3]
		var slot: int=row[4]
		var accepted := find_parcel(probe,dim,turn,20.0,made+slot*7)
		# Western road and terrace reservations can change the relative phase
		# of fallback lots. Keep the two-layer composition with a bounded
		# second search and no overlap with roads, buildings or paths.
		if not accepted.is_finite():
			for step in [23.0,30.0,37.0,44.0,52.0]:
				for i in 16:
					var attempt := probe+Vector2.from_angle(i*TAU/16.0+slot*.41)*float(step)
					if attempt.y>probe.y+41.0 or attempt.y<probe.y-11.0:
						continue
					if city_lot(attempt,dim.x,dim.y,turn):
						accepted=attempt
						break
				if accepted.is_finite():
					break
		if not accepted.is_finite():
			continue
		var point := at(accepted)
		tower_profile(point,dim,float(row[2]),turn,District.LIDO,slot)
		actual.append(point)
		made+=1
		record("Ospitalità alta dietro il lungomare",&"edificio",point)
		if made%4==0:
			flush()
	var curated_lido:Array[Dictionary]=[]
	for i in LIDO_FRONTAGE.size():
		var probe: Vector2=LIDO_FRONTAGE[i]
		var turn:=PI+.12*sin(i*.88)
		var dim:=Vector2(17.0+(i%4)*1.58,11.8+(i%3)*1.58)
		var accepted:=find_lido_low_lot(probe,dim,turn,17+i*3)
		if not accepted.is_finite():
			continue
		var point:=at(accepted)
		if has_meta(&"unified_outskirts"):
			curated_lido.append({"position":point,"size":dim,"yaw":turn,"floors":2+i%3,"seed":i})
		else:
			street_building(point,dim,2+i%3,turn,District.LIDO,17+i*3,2 if i%3<=1 else 0)
		facades+=1
		record("Fronte basso del quartiere balneare",&"edificio",point)
		if facades%6==0:
			flush()
	set_meta("lido_rebuild_sites81",curated_lido)
	var road: PackedVector2Array=lido_boulevard_path
	pavements_for_city(road,9.3,District.LIDO)
	set_meta("lido_cityfront",{"towers":made,"low_fronts":facades,"homes":actual,"boulevard":road})
	flush()
	flush_metro_sectors()

func find_lido_low_lot(probe: Vector2,dim: Vector2,turn: float,seed_value: int) -> Vector2:
	# Quiet shore-front lots can be below the main island's +0.82m
	# minimum. Still reject water, traffic, neighbors and walking paths.
	for i in 16:
		var step := 0.0 if i==0 else 4.0+float(i/4)*3.2
		var candidate := probe+Vector2.from_angle(i*2.400+seed_value*.113)*step
		var bounds := Rect2(candidate,Vector2.ZERO)
		var center_h := ground(candidate)
		if center_h<-.18 or (candidate.y>-884 and candidate.x<-169):
			continue
		var fits:=true
		for x in [-.5,0,.5]:
			for z in [-.5,0,.5]:
				var q:=candidate+Vector2(dim.x*x,dim.y*z).rotated(-turn)
				bounds=bounds.expand(q)
				var h:=ground(q)
				if h<-.43 or absf(h-center_h)>.85 or is_road_lane(q,3.8):
					fits=false
		if not fits:
			continue
		for r in reserved_lots:
			if r.grow(1.40).intersects(bounds):
				fits=false
				break
		if not fits:
			continue
		for walk in walking_routes:
			for n in range(1,walk.size()):
				for f in [0.0,.33,.67]:
					if bounds.grow(3.1).has_point(walk[n-1].lerp(walk[n],f)):
						fits=false
						break
				if not fits:
					break
			if not fits:
				break
		if fits:
			reserved_lots.append(bounds)
			return candidate
	return Vector2.INF

func in_metro(p: Vector2) -> bool:
	return super.in_metro(p) or ((p-Vector2(-1206,626))/Vector2(315,258)).length_squared()<1.0 or (
			(p-Vector2(762,154))/Vector2(261,243)).length_squared()<1.0
