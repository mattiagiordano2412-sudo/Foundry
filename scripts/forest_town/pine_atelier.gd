extends "res://scripts/graphics/district_atelier.gd"
const Trail := preload("res://scripts/forest_town/east_trail.gd")

static func attach(to: Node3D,with_lake: bool,small: bool) -> void:
	var work := new()
	to.add_child(work)
	work.begin("PineCreek_District_Atelier",small)
	work.forecourt()
	work.cabin_yards()
	if with_lake:
		work.preserve()
		work.woodland_bridge(to)
		if to.embedded_in_island:
			work.county_footway(to)
	work.finish()

func forecourt() -> void:
	# A complete service frontage: reopening one wall as a trail supply display
	# while keeping the original shop threshold and all four parking bays.
	var t := Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(16.13,0,-19.2))
	var sign_yaw := -PI*.5
	var moss := Color("#45736a")
	var hot := Color("#bf7d55")
	var grey := Color("#5d665f")
	box(t*Vector3(0,3.04,.17),Vector3(7.85,.106,.42),moss,sign_yaw)
	box(t*Vector3(0,2.88,.18),Vector3(7.82,.095,.43),CREAM,sign_yaw)
	box(t*Vector3(2.4,2.19,.67),Vector3(2.52,.17,1.42),moss,sign_yaw)
	for q in [-3.02,3.06]:
		box(t*Vector3(q,1.07,.62),Vector3(.138,2.11,.16),WOOD,sign_yaw)
		box(t*Vector3(q,.22,.62),Vector3(.25,.39,.27),STONE,sign_yaw)
	plate("Forecourt terrazzo",t*Vector3(0,.040,.89),Vector2(7.20,1.36),Color("#aaa08b"),sign_yaw)
	for i in 12:
		var j := -3.2+i*.57
		plate("Forecourt terrazzo seams",t*Vector3(j,.045,.93),Vector2(.035,1.18),Color("#8b8578"),sign_yaw)
		plate("Forecourt threshold",t*Vector3(j,.048,1.54),Vector2(.47,.087),CREAM,sign_yaw)
	for xx in [-2.78,2.69]:
		var place := t*Vector3(xx,.0,.50)
		prop("retail_crate",place,Vector3(.55,.45,.60),sign_yaw+.15)
		prop("parcel",place+Vector3(.03,.438,0),Vector3(.38,.33,.32),sign_yaw-.14)
		prop("hedge_broad",t*Vector3(xx,.0,1.89),Vector3(.48,.38,.52),.14*xx)
		box(t*Vector3(xx,1.44,.27),Vector3(1.02,.58,.087),DARK,sign_yaw)
		label("TRAIL SUPPLY" if xx<0 else "COFFEE",t*Vector3(xx,1.44,.319),.116,sign_yaw,WHITE)
	# Scale a matching sign for the far side of the road, facing arriving cars.
	var p := Vector3(4.87,0,-17.1)
	box(p+Vector3(0,1.46,0),Vector3(.13,2.91,.16),WOOD)
	box(p+Vector3(0,2.34,0),Vector3(1.56,1.31,.16),PINE)
	box(p+Vector3(0,1.75,0),Vector3(1.63,.085,.19),hot)
	box(p+Vector3(0,2.98,0),Vector3(1.65,.094,.20),CREAM)
	label("PINE FUEL",p+Vector3(0,2.67,.093),.201,0,WHITE)
	label("MART  /  LAGO",p+Vector3(0,2.30,.093),.13,0,WHITE)
	label("APERTO",p+Vector3(0,1.99,.093),.14,0,WHITE)
	prop("sorting_bin",Vector3(5.04,.018,-19.22),Vector3(.52,.61,.48),.12)
	for i in 5:
		var z := -23.73+float(i)*.68
		plate("Pump service bay",Vector3(23.05,.037,z),Vector2(2.52,.14),grey)
		plate("Pump service trim",Vector3(24.39,.041,z),Vector2(.07,.55),hot)
	authored["Pine Fuel - frontage"]=1

func cabin_yards() -> void:
	for entry in [[Vector3(-14.6,0,-17.3),.50],[Vector3(-18.1,0,-1.7),-1.42],[Vector3(-16.7,0,13.3),-1.22]]:
		var frame := Transform3D(Basis(Vector3.UP,float(entry[1])),entry[0])
		# Each cabin gains a separate side garden instead of furniture in its
		# main porch corridor.
		for sign_value in [-1,1]:
			var x := 3.8*float(sign_value)
			var p := frame*Vector3(x,.0,1.11)
			var y := float(entry[1])
			box(p+Vector3.UP*.15,Vector3(.85,.30,1.49),WOOD,y)
			box(p+Vector3.UP*.306,Vector3(.69,.021,1.32),DARK,y)
			for i in 3:
				prop(["flowering_low","flowers_gold","flowers_wild"][i],frame*Vector3(x,.31,.63+.48*i),Vector3(.46,.29+.06*i,.48),y+.68*i)
		var rear := frame*Vector3(.63,.0,-3.42)
		prop("street_seat",rear,Vector3(1.72,.94,.59),float(entry[1])+.18)
		plate("Cabin stepping stones",frame*Vector3(1.88,.034,3.4),Vector2(.85,.96),STONE,float(entry[1]))
	for i in 7:
		var z := -35.2+float(i)*10.77
		prop(["birch_01","birch_04","maple_04","maple_05"][i%4],Vector3(-33.2-.55*float(i%3),0,z),Vector3(3.43,5.75+.51*float(i%3),3.29),i*.71,true,113)
		prop(["ground_body","ground_bright","flowers_pink"][i%3],Vector3(-31.8,.009,z+.82),Vector3(1.7,.32,1.55),i*.71)
	authored["Cabin yards"]=3

func preserve() -> void:
	var trailhead := Vector3(39.15,0,-4.99)
	for side in [-1,1]:
		var post := trailhead+Vector3(0,1.69,2.13*side)
		box(post,Vector3(.24,3.39,.23),WOOD)
		box(post-Vector3.UP*1.57,Vector3(.34,.26,.34),STONE)
		solid(post,Vector3(.24,3.39,.23))
		rail(post+Vector3(0,1.27,0),trailhead+Vector3(0,3.42,1.62*side),.116,WOOD)
	box(trailhead+Vector3(0,3.24,0),Vector3(.25,.48,4.58),PINE)
	box(trailhead+Vector3(0,3.53,0),Vector3(.42,.096,4.80),WOOD)
	label("PINE LAKE  /  PRESERVE",trailhead+Vector3(-.133,3.25,0),.216,-PI*.5,WHITE)
	label("PINE LAKE",trailhead+Vector3(.139,3.25,0),.218,PI*.5,WHITE)
	new_traversable.append([Vector3(36,.16,-5.05),Vector3(43,.16,-4.9)])
	shore_walk()
	var lake := Vector2(62.1,11.75)
	var colors := [Color("#8d907d"),Color("#82998b"),Color("#b7ad88")]
	var random := RandomNumberGenerator.new()
	random.seed = 78394
	var rocks := ["ledge_rock","rounded_rock","split_rock","flat_rock","rough_boulder"]
	var plants := ["shore_leaf","shore_bloom","flowering_hedge","ground_bright","ground_body","flowers_gold","flowers_wild","flowers_pink","flowering_low","evergreen_hedge","hedge_broad"]
	for i in (38 if low_power else 60):
		var a := TAU*float(i)/float(38 if low_power else 60)
		var edge := lake+Vector2(cos(a),sin(a))*Vector2(9.9,7.36)
		if Rect2(66.3,9.1,7.9,9.88).has_point(edge) or Rect2(53.3,18.28,12.4,3.8).has_point(edge):
			continue # Existing fishing overlook and its walk-up
		var distance := INF
		for k in range(1,Trail.TRAIL.size()):
			distance = minf(distance,Geometry2D.get_closest_point_to_segment(edge,Trail.TRAIL[k-1],Trail.TRAIL[k]).distance_to(edge))
		if distance<2.1:
			continue
		var scale_value := random.randf_range(.43,1.13)
		var base := Vector3(edge.x,.018,edge.y)
		prop(rocks[i%rocks.size()],base,Vector3(1.08,.41,.76)*scale_value,a,false,72.0)
		var farther := Vector2(cos(a)*.75,sin(a)*.66)
		for j in 3:
			var p := base+Vector3(farther.x+random.randf_range(-.4,.4),-.017,farther.y+random.randf_range(-.4,.4))
			prop(plants[(i*3+j)%plants.size()],p,Vector3(.55,.39,.68)*random.randf_range(.65,1.33),a+j*.65,false,61.0)
		if i%2==0:
			plate("Lake gravel inlay",base+Vector3(0,.021,0),Vector2(.53,.43),colors[i%3],a)
	for n in 14:
		var p := Vector3(42.7+(n%7)*4.84,0,-8.70+float(n/7)*38.6)
		var kind: String = ["pine_01","pine_03","pine_05","birch_01","birch_04","maple_04","maple_05"][n%7]
		prop(kind,p,Vector3(2.45,3.94+float(n%4)*.69,2.67),n*.86,true,117.0)
	for n in 4:
		var p := Vector3(45.65+float(n)*2.12,0,21.7)
		plate("Picnic gravel",p+Vector3.UP*.027,Vector2(1.93,2.85),Color("#b1a38b").darkened((n%2)*.10),.12)
		prop("flowering_low",p+Vector3(0,0,1.39),Vector3(1.22,.48,.92),.94*n)
	prop("street_seat",Vector3(72.82,0,14.55),Vector3(1.85,.97,.60),PI*.5,true)
	prop("recycle_bin",Vector3(73.48,0,14.82),Vector3(.55,.66,.54),.18)
	# Taller wayfinding marker, aimed at the open pavilion path.
	var info := Vector3(49.6,0,22.94)
	for side in [-1,1]:
		box(info+Vector3(side*.74,1.09,0),Vector3(.124,2.17,.142),WOOD)
	box(info+Vector3(0,1.68,0),Vector3(1.63,.83,.15),GREEN)
	box(info+Vector3(0,2.12,0),Vector3(1.79,.084,.23),CREAM)
	label("SOSTA DEL LAGO",info+Vector3(0,1.83,.083),.185,0,WHITE)
	label("BAITE - SENTIERO EST",info+Vector3(0,1.50,.083),.111,0,WHITE)
	authored["Pine Preserve gateway and shore"]=2

func shore_walk() -> void:
	# A bank walk connects the picnic area to the overlook from dry land.
	# Its thin finish sits on the existing walkable terrain rather than
	# introducing an unseen raised step at either end.
	var lane := [Vector2(50.04,21.32),Vector2(55.1,20.96),Vector2(60.2,20.22),
		Vector2(65.0,20.39),Vector2(70.01,18.83)]
	var colors := [Color("#8e7763"),Color("#a18970"),Color("#9a846b"),Color("#b09a7d")]
	for segment in range(1,lane.size()):
		var first: Vector2 = lane[segment-1]
		var last: Vector2 = lane[segment]
		var along := first.direction_to(last)
		var aside := along.orthogonal()
		var angle := -along.angle()
		for tick in range(ceili(first.distance_to(last)/.43)):
			var planar := first+along*(float(tick)*.43+.19)
			plate("Bank walk slats",Vector3(planar.x,.052,planar.y),Vector2(.405,1.96),colors[(tick+segment)%4],angle)
			if tick%4==0:
				var p := planar+aside*.82
				plate("Bank walk edge",Vector3(p.x,.056,p.y),Vector2(.34,.085),STONE,angle)
		for f in [.22,.72]:
			var p := first.lerp(last,float(f))+aside*1.14
			box(Vector3(p.x,.238,p.y),Vector3(.105,.47,.116),WOOD,angle)
			box(Vector3(p.x,.458,p.y),Vector3(.146,.051,.157),CREAM,angle)
		if segment in [2,3]:
			new_traversable.append([Vector3(first.x,.09,first.y),Vector3(last.x,.09,last.y)])
	for i in 4:
		var x := 58.18+.53*i
		plate("Lookout break seating tiles",Vector3(x,.049,21.7),Vector2(.50,1.08),STONE)
	prop("street_seat",Vector3(58.98,.058,21.82),Vector3(1.70,.96,.54),PI,true)
	prop("shore_bloom",Vector3(60.20,.06,21.79),Vector3(.56,.48,.56),.21)
	box(Vector3(61.43,.95,21.53),Vector3(.125,1.86,.13),WOOD)
	box(Vector3(61.43,1.67,21.53),Vector3(1.06,.40,.115),GREEN)
	label("ANELLO LAGO",Vector3(61.43,1.68,21.458),.123,PI,WHITE)
	authored["Lake bank walk"]=1
	people_route(21,"Passeggiata sul lago",Vector3(54.55,0,20.72),Vector3(64.42,0,20.41),1.03,[0,1],[9,11,12,13],3)

func woodland_bridge(map: Node3D) -> void:
	# Turn the crossing into the visual threshold between forest and Hood.
	# Everything stays outside the main driving lane, or is a thin overlay
	# on the existing foundation. The two timber guards catch lateral drift
	# at the rail, and leave the full central approach open.
	var center := Vector3(-28.45,0,-70)
	var wide := 1.18 if map.embedded_in_island else .0
	var deck_span := 8.52+wide*2.15
	var bridge_tones := [Color("#8d9189"),Color("#817a6e"),Color("#90928a"),Color("#8a887b")]
	for i in 12:
		var x := 4.55-.78*i
		plate("Bridge deck",center+Vector3(x,.027,0),Vector2(.791,deck_span),bridge_tones[i%4])
		plate("Bridge joints",center+Vector3(x-.386,.031,0),Vector2(.019,deck_span+.02),Color("#6b6d64"))
		if i%2==0:
			plate("Bridge road stripe",center+Vector3(x,.033,0),Vector2(.75,.078),CREAM)
		for side in [-1,1]:
			var sign := float(side)
			plate("Bridge walking lip",center+Vector3(x,.050,(4.39+wide*.49)*sign),Vector2(.77,.37+wide),bridge_tones[(i+2)%4])
			plate("Bridge edge",center+Vector3(x,.054,3.98*sign),Vector2(.74,.084),Color("#baaa88"))
	for side in [-1,1]:
		var sign := float(side)
		var walkway := center+Vector3(0,0,(4.51+wide)*sign)
		solid(walkway+Vector3(0,.52,0),Vector3(9.43,1.04,.18))
		box(walkway+Vector3(0,-.17,.064*sign),Vector3(9.71,.32,.49),STONE)
		for i in 9:
			var p := walkway+Vector3(-4.52+1.13*i,0,0)
			box(p+Vector3.UP*.542,Vector3(.17,1.083,.165),WOOD)
			box(p+Vector3.UP*1.097,Vector3(.21,.081,.204),CREAM)
			if i in [0,8]:
				box(p+Vector3.UP*.202,Vector3(.32,.40,.335),STONE)
		for h in [.39,.87]:
			box(walkway+Vector3(0,h,0),Vector3(9.31,.11,.095),GREEN)
		for x in [-4.25,4.25]:
			var foot := center+Vector3(x,0,(4.97+wide)*sign)
			box(foot+Vector3.UP*.37,Vector3(.68,.75,.66),STONE)
			box(foot+Vector3.UP*.82,Vector3(.79,.135,.77),CREAM)
			box(foot+Vector3.UP*1.75,Vector3(.114,2.52,.113),DARK)
			box(foot+Vector3(0,2.99,-.48*sign),Vector3(.23,.081,.95),WOOD)
			box(foot+Vector3(0,2.92,-.90*sign),Vector3(.33,.145,.27),CREAM)
			map.day_night_lamp_points.append(foot+Vector3(0,2.82,-.90*sign))
		for i in 6:
			var p := walkway+Vector3(-3.89+float(i)*1.32,-.15,1.97*sign)
			prop(["rough_boulder","flat_rock","rounded_rock"][i%3],p,Vector3(.89,.48,.75),i*.66)
			prop(["shore_bloom","shore_leaf","flowers_gold"][i%3],p+Vector3(.57,.04,.16*sign),Vector3(.53,.43,.46),i*.48)
	# Keep the approach clear for the two driving lines. This portal is visual
	# wayfinding, with both supports well beyond the painted shoulder.
	var sign_at := center+Vector3(-7.23,0,0)
	for z in [-4.69-wide,4.69+wide]:
		var footing := sign_at+Vector3(0,0,z)
		box(footing+Vector3.UP*2.00,Vector3(.22,4.00,.24),WOOD)
		box(footing+Vector3.UP*.303,Vector3(.42,.60,.39),STONE)
		rail(footing+Vector3.UP*2.95,sign_at+Vector3(0,4.04,z*.75),.101,WOOD)
	box(sign_at+Vector3.UP*4.08,Vector3(.24,.56,9.44+wide*2.0),GREEN)
	box(sign_at+Vector3.UP*4.39,Vector3(.36,.09,9.61+wide*2.0),CREAM)
	label("HOOD   /   PONTE DEL PINO",sign_at+Vector3(.139,4.105,0),.237,PI*.5,WHITE)
	label("PINE CREEK   /   COUNTY ROAD",sign_at+Vector3(-.14,4.10,0),.230,-PI*.5,WHITE)
	authored["Ponte del Pino"]=1
	new_traversable.append([Vector3(-23.1,.092,-70),Vector3(-33.7,.092,-70)])


func county_footway(map: Node3D) -> void:
	# A walking route with a consistent width and a different material from
	# the road, from the cabins to the last bend toward the Hood.
	var raw := [
		Vector2(-4.64,4.70),Vector2(-4.58,-10.0),Vector2(-4.51,-25.1),Vector2(-4.39,-36.4),
		Vector2(-4.59,-46.0),Vector2(-4.63,-51.16),Vector2(-5.40,-55.15),Vector2(-8.04,-59.13),
		Vector2(-12.36,-62.90),Vector2(-17.05,-65.13),Vector2(-23.56,-65.37),Vector2(-33.34,-65.33),
		Vector2(-41.43,-65.34),Vector2(-49.28,-65.32),Vector2(-53.70,-65.34),
	]
	var stone: Material=map.revised_material("gravel",Color("#ccc0a7"),2.9)
	var trace: PackedVector2Array=map.cornered(raw)
	map.strip("Cammino sterrato della Strada del Pino",trace,1.66,.067,stone)
	# Track follows the same alignment across the water, but transitions to
	# transverse timber on the deck rather than painting gravel over wood.
	for i in 23:
		var x := -23.76-i*.411
		var tint := Color("#96755a").lerp(Color("#b59a79"),float((i*5)%9)*.105)
		plate("Cammino su doghe del ponte",Vector3(x,.074,-65.36),Vector2(.391,1.66),tint)
	map.map_features.append({"kind":"paths","points":trace,"width":1.66})
	map.walking_strips.append(trace)
	for i in range(1,trace.size()):
		var first:=trace[i-1]
		var last:=trace[i]
		var middle:=first.lerp(last,.5)
		var heading:=first.direction_to(last)
		var yaw:=-heading.angle()
		var lateral:=heading.orthogonal()*.83
		if is_instance_valid(map.map_detail):
			map.detail_quad(first-lateral,first+lateral,last-lateral,last+lateral,.070,0)
		if i%6==0:
			var q:=middle+heading.orthogonal()*.76
			plate("Signed walking edge",Vector3(q.x,.077,q.y),Vector2(.28,.071),CREAM,yaw)
		if i%4==0:
			new_traversable.append([Vector3(first.x,.26,first.y),Vector3(last.x,.26,last.y)])
	for site in [
		[Vector3(-5.70,0,-42.10),.05,"PONTE  /  HOOD"],
		[Vector3(-39.70,0,-65.11),-PI*.5,"PINE CREEK"],
	]:
		var place: Vector3=site[0]
		var yaw: float=site[1]
		box(place+Vector3.UP*.90,Vector3(.10,1.80,.107),WOOD,yaw)
		box(place+Vector3.UP*1.72,Vector3(1.0,.38,.085),GREEN,yaw)
		var front:=Vector3(0,0,.053).rotated(Vector3.UP,yaw)
		label(site[2],place+Vector3.UP*1.72+front,.119,yaw,WHITE)
	set_meta("county_footway_trace",trace)
	authored["Cammino della Strada del Pino"]=1
