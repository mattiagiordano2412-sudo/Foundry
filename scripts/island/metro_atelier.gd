extends "res://scripts/graphics/district_atelier.gd"

const Catalog := preload("res://scripts/civilians/catalog.gd")
const BOARDWALK := [Vector2(1088,1097),Vector2(1165,1098),Vector2(1241,1091),Vector2(1358,1045),Vector2(1429,1022)]
const INDIGO := Color("#50627c")
const LINEN := Color("#ddc5a1")
const CORAL := Color("#b97761")
var region: Node3D
var has_lots := false
var heights := {}
var corridor_zones: Array[Dictionary]
var public_links: Array[PackedVector2Array] = []

static func attach(to: Node3D,small: bool) -> void:
	var work := new()
	to.add_child(work)
	work.region = to
	work.has_lots = to.has_method("city_lot")
	work.begin("Metropoli_District_Atelier",small)
	if work.has_lots:
		work.corridor_zones = Catalog.zones(&"metro",true)
		work.promenade()
		work.tide_garden()
		work.covered_market()
		work.civic_landmarks()
		work.valley_transit()
		work.set_meta("marina_links",work.public_links)
	else:
		work.harbor_legacy()
	work.finish()

func height(p: Vector2) -> float:
	var id := Vector2i(roundi(p.x*5),roundi(p.y*5))
	if not heights.has(id):
		heights[id] = region.ground(p) if region.has_method("ground") else .05
	return float(heights[id])

func p3(p: Vector2,offset := .0) -> Vector3:
	return Vector3(p.x,height(p)+offset,p.y)

func road(p: Vector2,space := .0) -> bool:
	return bool(region.is_road_lane(p,space)) if region.has_method("is_road_lane") else false

func reserve_near(start: Vector2,dimensions: Vector2,yaw: float) -> Vector2:
	# Leave the NPC corridors and road safety buffers intact; city_lot also
	# rejects all existing registered parcels and parking.
	for distance in [0.0,12.0,22.0,36.0,51.0,66.0]:
		for i in (1 if distance==0.0 else 8):
			var p := start+Vector2.from_angle(float(i)*TAU/8.0+.56)*float(distance)
			var near_pedestrians := false
			for zone in corridor_zones:
				var endpoints: PackedVector2Array = zone.route
				var distance_to_zone := Geometry2D.get_closest_point_to_segment(p,endpoints[0],endpoints[1]).distance_to(p)
				if distance_to_zone < float(zone.width)+maxf(dimensions.x,dimensions.y)*.65+2.6:
					near_pedestrians = true
					break
			if not near_pedestrians and region.city_lot(p,dimensions.x,dimensions.y,yaw):
				return p
	return Vector2.INF

func near_walk(start: Vector2) -> PackedVector2Array:
	var candidates: Array[Vector2] = []
	for original in region.walking_routes:
		var route: PackedVector2Array = original
		for i in range(1,route.size(),2):
			var q := Geometry2D.get_closest_point_to_segment(start,route[i-1],route[i])
			if q.distance_squared_to(start)<11900.0 and q.distance_squared_to(start)>81.0:
				candidates.append(q)
	for point in BOARDWALK:
		if point.distance_squared_to(start)<11900.0:
			candidates.append(point)
	candidates.sort_custom(func(a: Vector2,b: Vector2) -> bool: return a.distance_squared_to(start)<b.distance_squared_to(start))
	for i in mini(candidates.size(),29):
		var destination := candidates[i]
		var side := start.direction_to(destination).orthogonal()
		for offset in [0.0,12.5,-12.5,23.0,-23.0]:
			var middle := start.lerp(destination,.54)+side*float(offset)
			var path := PackedVector2Array([start,middle,destination])
			if safe_walk_polyline(path):
				return path
	return PackedVector2Array()

func safe_walk_polyline(path_value: PackedVector2Array) -> bool:
	for i in range(1,path_value.size()):
		var first := path_value[i-1]
		var last := path_value[i]
		var side := first.direction_to(last).orthogonal()*1.14
		var distance := first.distance_to(last)
		var prev := height(first)
		for j in range(1,ceili(distance/2.1)+1):
			var p := first.lerp(last,clampf(j*2.1/distance,0,1))
			var floor := height(p)
			if floor<.75 or absf(floor-prev)>.48 or road(p+side,1.1) or road(p-side,1.1):
				return false
			prev = floor
	return true

func link_terrace(center: Vector2,venue: String) -> void:
	var link := near_walk(center)
	if link.is_empty():
		return
	# Start near the terrace apron, not through its posts or counters.
	var trace := PackedVector2Array()
	for i in range(1,link.size()):
		var a := link[i-1]
		var b := link[i]
		var length_value := a.distance_to(b)
		var direction := a.direction_to(b)
		var yaw := -direction.angle()
		var begin := 4.65 if i==1 else 0.06
		for tick in range(floori(begin/.97),ceili(length_value/.97)):
			var offset := float(tick)*.97+.39
			if offset>=length_value:
				continue
			var p := a+direction*offset
			trace.append(p)
			plate("Marina new connector paving",p3(p,.067),Vector2(.992,2.38),LINEN.darkened(.12+.025*float(tick%4)),yaw)
			for side_sign in [-1,1]:
				var side := direction.orthogonal()*float(side_sign)
				plate("Marina connector edging",p3(p+side*1.14,.073),Vector2(.94,.076),SEA.lightened(.13),yaw)
				if tick%8==4 and not road(p+side*1.76,1.4):
					prop(["ground_body","flowers_gold","shore_leaf","flowers_pink"][(tick+i+side_sign)%4],
						p3(p+side*1.67,.04),Vector3(.58,.47,.77),float(tick)*.33,false,75.0)
	if trace.size()>5:
		new_traversable.append([p3(trace[0],.22),p3(trace[min(5,trace.size()-1)],.22)])
		var physical_path := PackedVector2Array(trace)
		public_links.append(physical_path)
		if venue=="MARINA CLUB" and trace.size()>10:
			people_route(2,"Terrace Marina Club",p3(trace[1]),p3(trace[10]),1.20,[1],[5,7,8,9],4)
		# Later decoration parcels cannot overlap the new footpaths.
		region.walking_routes.append(physical_path)
		authored[venue+" - pedestrian link"]=1

func facade_commercial(point: Vector3,dims: Vector3,yaw: float,index: int) -> void:
	var palette := [Color("#ac816e"),Color("#769198"),Color("#978492"),Color("#668380")]
	var glass := [Color("#517382"),Color("#486773"),Color("#567b87"),Color("#536d7c")]
	var soot := Color("#4e5e66")
	for face in 4:
		var facing := yaw+float(face)*PI*.5
		var primary := face%2==0
		var depth := dims.z if primary else dims.x
		var width := dims.x if primary else dims.z
		var out_vector := Vector3(0,0,depth*.5-.25).rotated(Vector3.UP,facing)
		var t := Transform3D(Basis(Vector3.UP,facing),point+out_vector)
		var color: Color = palette[(index+face)%4]
		var glass_color: Color = glass[(index+face)%4]
		# A solid panel guarantees the casements are mounted, not hanging in
		# space, even where an art pack's back wall is left blank.
		box(t*Vector3(0,1.57,.14),Vector3(width*.98,3.04,.51),color.darkened(.09),facing,true,190.0)
		box(t*Vector3(0,3.16,.19),Vector3(width*1.012,.21,.53),LINEN,facing,true,190.0)
		var stories := mini(6,floori((dims.y-4.1)/2.69))
		for storey in stories:
			var y := 4.12+float(storey)*2.59
			box(t*Vector3(0,y,-.07),Vector3(width*.91,1.63,.526),color.lerp(CREAM,.14),facing,true,214.0)
			box(t*Vector3(0,y-.82,.20),Vector3(width*.97,.16,.321),LINEN,facing,false,190.0)
			for column in range(-2,3):
				var x := float(column)*width*.165
				if (column+storey+index+face)%5==0:
					continue
				box(t*Vector3(x,y,.23),Vector3(width*.124,1.20,.096),soot,facing,false,190.0)
				box(t*Vector3(x,y+.01,.29),Vector3(width*.106,1.01,.060),glass_color.lightened(.045*float((column+storey)%3)),facing,false,173.0)
				box(t*Vector3(x,y-.05,.331),Vector3(width*.112,.048,.045),LINEN,facing,false,155.0)
		for column in [-2,-1,1,2]:
			var x := float(column)*width*.165
			box(t*Vector3(x,1.43,.44),Vector3(width*.121,1.94,.087),soot,facing,false,165.0)
			box(t*Vector3(x,1.47,.498),Vector3(width*.103,1.66,.054),glass_color,facing,false,161.0)
		if face in [0,2]:
			box(t*Vector3(0,1.23,.458),Vector3(1.40,2.32,.11),soot,facing,true,164.0)
			box(t*Vector3(0,2.82,.57),Vector3(width*.44,.47,.15),color.darkened(.24),facing,false,165.0)
			label(["LOFT COSTIERI","HOTEL MAREA","ATELIER DEL PORTO","GALLERIA MARINA"][index],
				t*Vector3(0,2.82,.65),.23,facing,WHITE)

func promenade() -> void:
	var colors := [Color("#73908d"),Color("#c0a888"),Color("#6f8796"),Color("#b77c6d")]
	for segment in range(1,BOARDWALK.size()):
		var start: Vector2 = BOARDWALK[segment-1]
		var finish_at: Vector2 = BOARDWALK[segment]
		var forward := start.direction_to(finish_at)
		var side := forward.orthogonal()
		var yaw := -forward.angle()
		for j in range(1,ceili(start.distance_to(finish_at)/3.12)):
			var point := start+forward*3.12*j
			if road(point,1.0):
				continue
			plate("Marina patterned border",p3(point,.179),Vector2(2.89,.32),colors[(segment+j)%4],yaw)
			if not road(point+side*2.52,1.2):
				plate("Marina edge slate",p3(point+side*2.52,.184),Vector2(2.83,.16),CREAM,yaw)
			if j%4==0:
				for side_sign in [-1,1]:
					var anchor := point+side*float(side_sign)*3.11
					if not road(anchor,1.0):
						plate("Marina inlay",p3(anchor,.182),Vector2(.58,.65),colors[(j+side_sign)%4],yaw)
			if j%7==2:
				var patch := point+side*4.76
				if road(patch,1.25):
					continue
				var here := p3(patch,.168)
				box(here+Vector3.UP*.15,Vector3(2.57,.30,1.19),LINEN,yaw)
				box(here+Vector3.UP*.31,Vector3(2.41,.045,1.01),DARK,yaw)
				for k in 3:
					var v := here+Vector3(forward.x,0,forward.y)*(-.70+float(k)*.71)+Vector3.UP*.32
					prop(["shore_leaf","flowers_pink","flowering_low"][(k+j)%3],v,Vector3(.60,.54+.12*float(k),.61),.38*k)
			if j%13==3 and segment%2==0:
				var view := point-side*5.21
				if not road(view,1.3):
					var low := p3(view,.171)
					prop("street_seat",low,Vector3(1.86,.94,.58),yaw+PI*.5,true)
					prop("recycle_bin",low+Vector3(forward.x,0,forward.y)*1.58,Vector3(.52,.77,.53),yaw)
	var sites := [
		[Vector2(1157,1150),Vector2(19,15),.62,"CAFFE DEL MOLO","VISTA  /  TERRAZZA",CORAL],
		[Vector2(1246,1114),Vector2(17,15),.48,"MARINA CLUB","IMBARCO  /  INFORMAZIONI",SEA],
		[Vector2(1353,1077),Vector2(19,14),.25,"NOLEGGIO TAVOLE","PASSEGGIATA  /  MARINA",INDIGO],
	]
	for site: Array in sites:
		var result := reserve_near(site[0],site[1],site[2])
		if not result.is_finite():
			continue
		promenade_stop(p3(result,.06),float(site[2]),site[3],site[4],site[5])
		link_terrace(result,site[3])
		region.record(site[3],&"struttura",p3(result))
		authored[site[3]]=1
	# Three complementary, smaller commercial blocks in vacant parcels farther
	# from the protected public route. The packed models give roof shapes that
	# don't repeat the existing high-rise tower architecture.
	var addresses := [
		[Vector2(1138,1185),"block_c",Vector3(13.8,14.4,11.8),.29],
		[Vector2(1227,1193),"block_e",Vector3(13.5,17.1,13.8),.46],
		[Vector2(1361,1133),"block_g",Vector3(14.5,22.2,12.2),.62],
		[Vector2(1406,1066),"block_a",Vector3(13.0,15.2,11.2),.20],
	]
	for i in addresses.size():
		var address: Array = addresses[i]
		var dims: Vector3 = address[2]
		var q := reserve_near(address[0],Vector2(dims.x+2.8,dims.z+2.8),address[3])
		if q.is_finite():
			var base := p3(q,.06)
			prop(address[1],base,dims,address[3],true,212.0)
			facade_commercial(base,dims,float(address[3]),i)
			solid(base+Vector3.UP*dims.y*.48,Vector3(dims.x*.85,dims.y*.96,dims.z*.85),address[3])
			box(base+Vector3(0,.01,0),Vector3(dims.x+.8,.20,dims.z+.6),LINEN,address[3])
			authored["Commercial Marina"] = int(authored.get("Commercial Marina",0))+1
	# Let the beach have more than evenly-spaced palms.
	for j in 17:
		var point := Vector2(1085+float(j)*18.7,1122-float(j)*4.3)
		var skirt := Vector2(0,7.4+float(j%3)*1.65)
		if road(point+skirt,3.8) or height(point+skirt)<1:
			continue
		var p := p3(point+skirt,.04)
		prop(["palmetto_01","palmetto_02","palmetto_04"][j%3],p,Vector3(3.43,4.7+float(j%4)*.64,3.47),float(j)*.81,true,150)
		for k in range(3 if low_power else 5):
			var a := TAU*float(k)/5.0
			prop(["shore_leaf","ground_body","shore_bloom","rounded_rock","flat_rock"][k],p+Vector3(cos(a)*1.04,-.015,sin(a)*.95),Vector3(.51,.42,.71),a,false,85)

func tide_garden() -> void:
	# A landscaped pocket at a real branch off the waterfront, not scattered
	# props over the travel lane. Use the same mobile/desktop parcel check.
	for route_index in [1,2,0]:
		if route_index>=public_links.size():
			continue
		var track := public_links[route_index]
		var midpoint := track[track.size()/2]
		var edge := track[0].direction_to(track[-1]).orthogonal()
		for direction_sign in [-1,1]:
			for distance in [12.0,17.0,23.0,29.0,36.0]:
				for back in [0,-5,5,-11,11]:
					var center := midpoint+edge*float(direction_sign)*float(distance)+edge.orthogonal()*float(back)
					var axis := center.direction_to(midpoint)
					var yaw := Vector2.DOWN.angle()-axis.angle()
					if not safe_walk_polyline(PackedVector2Array([center,midpoint])):
						continue
					if not region.city_lot(center,14.0,12.0,yaw):
						continue
					tide_garden_strip(center,midpoint,yaw)
					return

func tide_garden_strip(center: Vector2,connection: Vector2,yaw: float) -> void:
	var axis := center.direction_to(connection)
	var walk: PackedVector2Array = []
	for n in range(ceili(center.distance_to(connection)/.81)+1):
		var blend := minf(1.0,float(n)*.81/center.distance_to(connection))
		var p := center.lerp(connection,blend)
		walk.append(p)
		plate("Marina garden walk",p3(p,.076),Vector2(.86,2.52),LINEN.lerp(SEA,.045*float(n%4)), -axis.angle())
		for side in [-1,1]:
			plate("Marina garden side edge",p3(p+axis.orthogonal()*float(side)*1.23,.081),Vector2(.83,.095),SEA,-axis.angle())
	region.walking_routes.append(walk)
	new_traversable.append([p3(walk[0],.22),p3(walk[-1],.22)])
	set_meta("tide_garden_link",walk)
	var frame := Transform3D(Basis(Vector3.UP,yaw),p3(center,.05))
	for x in [-1,1]:
		var sign_value := float(x)
		for index in 9:
			var z := -5.15+1.23*float(index)
			var lateral := 3.32+sin(float(index)*.67)*.51
			var tile := frame*Vector3(sign_value*lateral,.0,z)
			var at := p3(Vector2(tile.x,tile.z),.067)
			var bank := Color("#a49d83").lerp(LINEN,.31+.13*float(index%3))
			plate("Tide garden dry bank",at,Vector2(2.17,1.31),bank,yaw)
			if index in [1,3,4,7,8]:
				var key: String = ["hedge_broad","shore_bloom","flat_rock","flowering_low","shore_leaf","flowers_gold"][(index+x+7)%6]
				prop(key,at+Vector3.UP*.033,Vector3(1.05,.48+.12*float(index%3),.79),yaw+index*.91,false,92)
			if index in [0,6]:
				prop("palmetto_02" if x<0 else "palmetto_04",at+Vector3.UP*.044,
					Vector3(3.21,4.14+index*.23,3.34),yaw+.38*index,true,142)
			if index in [2,5]:
				prop("street_seat",frame*Vector3(sign_value*2.15,.077,z),Vector3(1.65,.85,.58),
					yaw+sign_value*PI*.5,true,112)
		var post := frame*Vector3(sign_value*2.02,.08,4.45)
		box(post+Vector3.UP*.59,Vector3(.128,1.17,.16),DARK,yaw)
		box(post+Vector3.UP*1.21,Vector3(.25,.22,.24),LINEN,yaw)
		region.day_night_lamp_points.append(post+Vector3.UP*1.27)
	# Nautical wayfinding compass made of shallow relief, clear at foot height.
	for i in 12:
		var a := TAU*float(i)/12.0
		var b := TAU*float(i+1)/12.0
		rail(frame*Vector3(cos(a)*1.18,.065,sin(a)*1.18),
			frame*Vector3(cos(b)*1.18,.065,sin(b)*1.18),.055,SEA)
	plate("Tide garden compass horizontal",frame*Vector3(0,.067,0),Vector2(1.74,.083),SEA,yaw)
	plate("Tide garden compass heading",frame*Vector3(0,.067,0),Vector2(.083,1.76),CORAL,yaw)
	var marker := frame*Vector3(-3.90,1.69,4.20)
	box(marker-Vector3.UP*.66,Vector3(.18,1.95,.16),DARK,yaw)
	box(marker,Vector3(2.86,.39,.14),SEA,yaw)
	label("GIARDINI DELLA MAREA",marker+frame.basis*Vector3(0,0,.083),.161,yaw,WHITE)
	region.record("GIARDINI DELLA MAREA",&"giardino",p3(center))
	authored["Giardini della Marea"]=1

func promenade_stop(point: Vector3,yaw: float,title: String,subheading: String,color: Color) -> void:
	var frame := Transform3D(Basis(Vector3.UP,yaw),point)
	for i in 12:
		var x := -6.83+1.23*i
		plate("Marina terrace surfacing",frame*Vector3(x,.073,0),Vector2(1.16,9.42),LINEN.lerp(color,.11*float(i%3)),yaw)
		plate("Marina terrace trim",frame*Vector3(x,.076,4.42),Vector2(1.05,.17),color,yaw)
	for x in [-5.0,5.0]:
		for z in [-2.7,2.7]:
			box(frame*Vector3(x,1.78,z),Vector3(.25,3.54,.25),DARK,yaw)
			box(frame*Vector3(x,.19,z),Vector3(.45,.31,.45),LINEN,yaw)
			solid(frame*Vector3(x,1.70,z),Vector3(.24,3.40,.24),yaw)
	for i in 14:
		var x := -5.31+float(i)*.823
		box(frame*Vector3(x,3.6,.02),Vector3(.81,.106,6.17),color if i%3==0 else LINEN,yaw)
	for z in [-2.83,2.83]:
		box(frame*Vector3(0,3.49,z),Vector3(11.02,.16,.34),DARK,yaw)
		box(frame*Vector3(0,3.65,z),Vector3(11.14,.073,.45),LINEN,yaw)
	box(frame*Vector3(0,3.34,2.93),Vector3(5.42,.51,.22),color,yaw)
	label(title,frame*Vector3(0,3.35,3.062),.313,yaw,WHITE)
	label(subheading,frame*Vector3(0,3.09,3.068),.125,yaw,WHITE)
	for x in [-3.34,3.33]:
		var desk := frame*Vector3(x,.065,.30)
		barrel(desk+Vector3.UP*.38,Vector3(.16,.76,.16),DARK)
		barrel(desk+Vector3.UP*.80,Vector3(1.20,.12,1.20),LINEN)
		prop("street_seat",frame*Vector3(x,.06,-1.47),Vector3(1.67,.88,.57),yaw)
		prop("parcel",frame*Vector3(x,.851,.31),Vector3(.23,.18,.21),yaw)
		region.day_night_lamp_points.append(frame*Vector3(x,3.40,.02))
	# A staffed-looking concession along one side instead of an empty roof.
	var concession := -3.60
	box(frame*Vector3(concession,.54,-2.36),Vector3(2.72,1.06,.62),color,yaw)
	box(frame*Vector3(concession,1.12,-2.36),Vector3(2.80,.112,.73),LINEN,yaw)
	box(frame*Vector3(concession,1.89,-2.70),Vector3(2.79,1.43,.16),DARK,yaw)
	box(frame*Vector3(concession,2.67,-2.62),Vector3(2.93,.138,.37),color,yaw)
	for x in [-4.56,-3.91,-3.26,-2.60]:
		box(frame*Vector3(x,1.84,-2.60),Vector3(.47,.37,.11),LINEN,yaw,false)
		box(frame*Vector3(x,1.24,-2.29),Vector3(.25,.16,.20),color.lightened(.20),yaw,false)
	label("APERTURA  /  08–20",frame*Vector3(concession,2.39,-2.59),.139,yaw,WHITE)
	prop("recycle_bin",frame*Vector3(-5.84,.086,-2.30),Vector3(.57,.74,.57),yaw)
	for x in [-6.0,6.0]:
		var p := frame*Vector3(x,.08,3.57)
		box(p+Vector3.UP*.19,Vector3(1.18,.37,1.02),color,yaw)
		prop("flowering_hedge",p+Vector3.UP*.382,Vector3(1.03,.82,.86),yaw)
	new_traversable.append([frame*Vector3(0,.20,4.8),frame*Vector3(0,.20,-4.8)])

func covered_market() -> void:
	var place := Vector3(-1403,1.54,-260)
	var frame := Transform3D(Basis(Vector3.UP,-.29),place)
	for j in 13:
		var z := -15.24+float(j)*2.46
		for side in [-1,1]:
			var x := float(side)*7.97
			plate("Market paved accent",frame*Vector3(x,.019,z),Vector2(.34,2.15),RUST.darkened(.16),-.29)
			plate("Market paving stones",frame*Vector3(x+.48*side,.021,z),Vector2(.39,.66),CREAM,-.29)
	for side in [-1,1]:
		var x := float(side)*8.22
		for j in 3:
			var z := -11.48+float(j)*10.92
			var planter := frame*Vector3(x,.045,z)
			box(planter+Vector3.UP*.20,Vector3(1.12,.40,1.05),RUST,-.29)
			prop("flowering_hedge",planter+Vector3.UP*.40,Vector3(.98,.75,.93),z)
		for z in [-9.2,9.2]:
			var p := frame*Vector3(float(side)*5.45,3.19,z)
			box(p,Vector3(1.64,.52,.11),SEA,-.29)
			label("ORTO" if z<0 else "BOTTEGHE",p+frame.basis*Vector3(0,0,.065),.22,-.29,WHITE)
	authored["Market halls/paved aisle"]=1

func civic_landmarks() -> void:
	var origins := [Vector2(-1189,-327),Vector2(-1204,-332),Vector2(-1160,-326),Vector2(-1168,-351)]
	for i in origins.size():
		var here: Vector2 = origins[i]
		var off := Vector2(0,3.31)
		if road(here,2.3):
			continue
		var p := p3(here,.143)
		var tint: Color = [INDIGO,SEA,CORAL,STONE][i]
		for k in 7:
			plate("Civic fan paving",p+Vector3(cos(float(k)*TAU/7)*1.85,.004,sin(float(k)*TAU/7)*1.53),Vector2(.59,.87),tint,float(k)*TAU/7)
		box(p+Vector3.UP*.16,Vector3(2.56,.31,.77),tint)
		box(p+Vector3.UP*.331,Vector3(2.43,.040,.66),DARK)
		for k in 5:
			prop(["flowering_low","flowers_gold","flowers_pink","ground_body","shore_leaf"][k],p+Vector3(-.86+.44*k,.355,0),Vector3(.41,.44,.55),.83*k)
		if not road(here+off,1.0):
			prop("street_seat",p3(here+off,.11),Vector3(1.77,.91,.58),PI)
	authored["Civic planters"]=origins.size()

func valley_transit() -> void:
	# Two clear destinations for the south drive, distinct from resort Marina.
	var union := p3(Vector2(-360,725),.145)
	var slate := Color("#405767")
	var blue := Color("#507c8e")
	var orange := Color("#ad7650")
	var floor_colors := [Color("#8b9c9b"),Color("#98a5a1"),Color("#a3aeaa"),Color("#78908f")]
	for row in 11:
		var z := 15.28+float(row)*2.22
		for col in 13:
			var x := -14.9+float(col)*2.49
			var finish_color: Color = floor_colors[(row*7+col*13)%4]
			plate("Canal Union plaza",union+Vector3(x,.026,z),Vector2(2.46,2.184),finish_color)
			if col in [4,8]:
				plate("Canal tactile guide",union+Vector3(x,.034,z),Vector2(.16,2.18),LINEN)
		if row%2==0:
			for dx in [-17.2,17.2]:
				prop(["flowering_hedge","shore_leaf","flowers_pink"][row%3],
					union+Vector3(dx,.022,z),Vector3(.92,.56,.81),float(row)*.33)
	for side in [-1,1]:
		var station := union+Vector3(11.25*side,0,26.50)
		for x in [-3.23,3.23]:
			for z in [-1.25,1.25]:
				var foot := station+Vector3(x,0,z)
				box(foot+Vector3.UP*1.63,Vector3(.18,3.27,.20),slate)
				box(foot+Vector3.UP*.13,Vector3(.27,.26,.29),LINEN)
				solid(foot+Vector3.UP*1.60,Vector3(.19,3.21,.19))
		for z in [-1.47,1.47]:
			box(station+Vector3(0,3.38,z),Vector3(7.10,.23,.17),slate)
		for x in [-3.17,-2.14,-1.08,0,1.08,2.15,3.19]:
			box(station+Vector3(x,3.54,0),Vector3(1.034,.137,3.25),blue if absf(x)>1.3 else LINEN)
		box(station+Vector3(0,1.24,-1.23),Vector3(6.76,1.99,.115),GLASS)
		for x in [-2.27,0.0,2.24]:
			box(station+Vector3(x,1.24,-1.18),Vector3(.064,1.95,.105),slate)
		for x in [-1.71,1.71]:
			prop("street_seat",station+Vector3(x,.058,-.58),Vector3(1.70,.96,.58),0,true)
			region.day_night_lamp_points.append(station+Vector3(x,3.20,.12))
		box(station+Vector3(0,3.22,1.577),Vector3(4.32,.37,.138),orange if side<0 else blue)
		label("CANAL UNION  /  A" if side<0 else "CANAL UNION  /  B",station+Vector3(0,3.23,1.656),.25,0,WHITE)
		var pin := station+Vector3(-3.85*float(side),0,1.58)
		box(pin+Vector3.UP*1.17,Vector3(.11,2.34,.10),slate)
		box(pin+Vector3.UP*1.80,Vector3(.94,1.11,.105),blue)
		label("STAZIONE",pin+Vector3(0,2.08,.063),.12,0,WHITE)
		label("VALLE",pin+Vector3(0,1.83,.064),.17,0,WHITE)
		label("STUDI / PORTO",pin+Vector3(0,1.51,.063),.10,0,WHITE)
		prop("sorting_bin",station+Vector3(3.90,.03,-.52),Vector3(.53,.71,.52),0)
	var clock := union+Vector3(0,0,33.52)
	box(clock+Vector3.UP*1.61,Vector3(.14,3.22,.13),slate)
	box(clock+Vector3.UP*3.14,Vector3(1.18,1.17,.23),slate)
	box(clock+Vector3(0,3.14,.128),Vector3(1.01,1.0,.046),LINEN)
	rail(clock+Vector3(0,3.144,.157),clock+Vector3(.21,3.143,.158),.039,slate)
	rail(clock+Vector3(0,3.144,.159),clock+Vector3(0,3.475,.160),.026,slate)
	for i in 12:
		var a := TAU*float(i)/12
		box(clock+Vector3(cos(a)*.37,3.144+sin(a)*.37,.157),Vector3(.028,.034,.027),slate,0,false)
	authored["Canal Union - piazzale"] = 1
	people_route(7,"Piazzale Canal Union",union+Vector3(-7.3,0,22.0),union+Vector3(7.5,0,22.0),
		1.85,[0,1],[1,2,3,16],3)
	region.record("Piazza Canal Union",&"struttura",union+Vector3(0,0,23.5))
	new_traversable.append([union+Vector3(0,.11,26.8),union+Vector3(0,.11,19.5)])
	for lateral in [-1,1]:
		var point := Vector2(96+float(lateral)*5.45,684)
		if not road(point,2.0):
			var base := p3(point,.12)
			box(base+Vector3(0,2,0),Vector3(.21,4.0,.25),slate)
			box(base+Vector3(0,.40,0),Vector3(.47,.80,.41),LINEN)
			prop("road_signal_a" if lateral<0 else "road_signal_b",base+Vector3(1.28*lateral,0,-1.20),Vector3(.76,3.12,.66),0,true,145)
			prop("parcel",base+Vector3(2.3*lateral,0,1.68),Vector3(.72,.58,.67),.39)
	if not road(Vector2(96,684),1.0):
		var banner := p3(Vector2(96,684),.13)
		box(banner+Vector3.UP*4.05,Vector3(11.31,.53,.27),orange)
		box(banner+Vector3.UP*4.36,Vector3(11.61,.083,.46),LINEN)
		label("VALLE  /  INGRESSO STUDI",banner+Vector3(0,4.07,.15),.263,0,WHITE)
		for side in [-1,1]:
			box(banner+Vector3(3.61*side,3.72,0),Vector3(1.31,.065,.30),slate)
		authored["Valle - ingresso studi"]=1
		region.record("Ingresso studi della Valle",&"struttura",banner)

func harbor_legacy() -> void:
	for i in 7:
		var p := Vector3(-120.+float(i)*8.31,.10,-62.4)
		plate("Compact town plaza trim",p,Vector2(1.48,.21),LINEN)
		if i<4:
			prop(["palmetto_01","evergreen_hedge","flowering_hedge","recycle_bin"][i],p+Vector3(0,0,-1.15),Vector3(.7,.82,.71),.37*i)
	authored["Compact plaza edge"]=1
