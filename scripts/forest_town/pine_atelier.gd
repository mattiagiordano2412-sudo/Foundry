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
