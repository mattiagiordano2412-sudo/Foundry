extends "res://scripts/island/metro_surfaces.gd"
# Small scenes attached to real sidewalks, not decoration scattered across the
# entire map. The through-walk from the curb remains at least two metres wide.

const TYPES := ["Quotidiani e bacheca","Sosta davanti all'emporio","Cassette del mercato",
		"Armadio ferroviario","Ingresso di vicinato","Indicazioni della costa",
		"Materiale da banchina","Manutenzione del canale","Panchina con fontanella","Area di consegna"]
const COLORS := [Color("#8b777d"),Color("#727b88"),Color("#8b654c"),Color("#78675b"),
		Color("#787a62"),Color("#597f83"),Color("#608587"),Color("#697a68"),Color("#668d86"),Color("#7e7861")]
var ordinary_sites: Array[Dictionary] = []
var pocket_cells := {}
var landscape_stops: Array[Dictionary] = []

func complete_blocks() -> void:
	await super.complete_blocks()
	for ward in TYPES.size():
		var count := 0
		for street in street_groups:
			if int(street.district)!=ward:
				continue
			count+=dress_ordinary_street(street,ward,12-count)
			if count>=12:
				break
		flush()
	dress_studio_margin()
	dress_lake_spots()
	flush()

func dress_studio_margin() -> void:
	# Two working sides of the production campus, away from the public
	# forecourt and leaving room for a service vehicle to make the turn.
	for point in [Vector2(224,690),Vector2(244,688),Vector2(397,718),Vector2(376,766),Vector2(221,731),Vector2(85,716),Vector2(111,705)]:
		if ground(point)<1.02 or is_road_lane(point,4.0) or point_reserved(point,3.8):
			continue
		var p := at(point)
		var t := Transform3D(Basis.IDENTITY,p)
		var frame := Color("#52616a")
		var carpet := Color("#a89b84")
		ground_patch(oriented_lot(point,Vector2(8.7,4.2),0),.139,carpet)
		for x in [-3.6,3.6]:
			for z in [-1.6,1.6]:
				var foot := at(point+Vector2(x,z))
				box(foot+Vector3.UP*1.43,Vector3(.118,2.86,.119),frame)
		box(p+Vector3.UP*2.90,Vector3(7.64,.18,3.52),Color("#889b9b"))
		box(p+Vector3(0,2.61,1.76),Vector3(7.57,.36,.19),frame)
		for i in 4:
			var where := t*Vector3(-2.61+i*1.72,.35,-.65)
			box(where,Vector3(1.06,.61,.77),Color("#777572").lightened(float(i%3)*.10))
			box(where+Vector3.UP*.357,Vector3(1.11,.12,.80),Color("#c1bba6"))
			for dx in [-.29,.29]:
				box(where+Vector3(dx,-.07,.399),Vector3(.085,.24,.062),frame)
		lettering("PRODUZIONE  /  MATERIALI",p+Vector3(0,2.57,1.875),.24,METRO_LIGHT,0)
		landscape_stops.append({"style":"studio","position":point})
		record("Area materiali degli Studi",&"arredo",p)
		if landscape_stops.size()>=4:
			break

func dress_lake_spots() -> void:
	for lake: Dictionary in regional_lakes:
		var center: Vector2=lake.center
		var altitude: float=lake.altitude
		var span := Vector2(90,64) if altitude>10.0 else Vector2(124,92)
		for i in 14:
			# Break the nonwalkable spill shoulder into scree patches; leave
			# the traversable forester paths, bridge and level banks untouched.
			var off := Vector2((i-6.5)*7.0,span.y*(1.12+.30*sin(i*.618)))
			var shelf := at(center+off)
			if shelf.y<2 or lake_inundates(planar(shelf),.1) or forestry_path(planar(shelf)) or is_road_lane(planar(shelf),2.1):
				continue
			for j in 3:
				var patch := at(planar(shelf)+Vector2.from_angle(i*.29+j*2.399)*(1.3+1.23*j))
				if lake_inundates(planar(patch),.08) or forestry_path(planar(patch)):
					continue
				var breadth := 1.65+j*.70
				crag(patch+Vector3.UP*(.33+j*.14),Vector3(breadth,1.05+j*.29,breadth*.73),RIDGE_ROCK.lightened(j*.018),i*.37+j*.97)
		var accepted := 0
		for i in 21:
			var ray := Vector2.from_angle(i*TAU/21.0)
			var q := center+ray*span*(.99+.075*sin(i*1.47))
			if ground(q)<altitude-.16 or is_road_lane(q,1.30) or forestry_path(q) or point_reserved(q,2.7):
				continue
			var turn := atan2(ray.x,ray.y)+.38
			for j in 4:
				var rock := at(q+Vector2.from_angle(i*.712+j*2.4)*(1.12+j*.42))
				if rock.y<altitude-.23 or forestry_path(planar(rock)):
					continue
				var size := [.55,1.10,1.50,2.06][j] as float
				crag(rock+Vector3.UP*(.20*size),Vector3(1.44,.72,1.13)*size,RIDGE_ROCK.lightened(j*.024),turn+j*.37)
				if j%2==0:
					grass_patch(rock+Vector3(.14,.02,-.05),.60+size*.22,turn)
			landscape_stops.append({"style":"riva","position":q})
			accepted+=1
		record("Riva con sassi e vegetazione selettiva",&"paesaggio",at(center+Vector2(0,span.y)))
		flush()

func dress_ordinary_street(street: Dictionary,ward: int,limit: int) -> int:
	if limit<=0:
		return 0
	var route: PackedVector2Array=street.path
	var width: float=street.width
	var distance := 0.0
	var target := 22.0
	var accepted := 0
	for i in range(2,route.size()-3):
		distance+=route[i-1].distance_to(route[i])
		if distance<target:
			continue
		var forward := route[i-2].direction_to(route[i+2])
		var candidate := route[i]
		var side := 1.0 if (accepted+ward)%2==0 else -1.0
		for side_multiplier in [side,-side]:
			var normal: Vector2 = forward.orthogonal()*float(side_multiplier)
			var curb := candidate+normal*(width*.5+1.67)
			var center := candidate+normal*(width*.5+5.25)
			var yaw := atan2(-normal.x,-normal.y)
			if not pocket_is_clear(center,curb,yaw,ward):
				continue
			build_curb_pocket(center,yaw,ward,accepted+i)
			ordinary_sites.append({"position":center,"width":width,"ward":ward,"curb":curb,"yaw":yaw})
			var cell := Vector2i((center/23.0).floor())
			if not pocket_cells.has(cell):
				pocket_cells[cell]=PackedVector2Array()
			pocket_cells[cell].append(center)
			accepted+=1
			target=distance+33.0
			break
		if accepted>=limit:
			break
	return accepted

func pocket_is_clear(center: Vector2,curb: Vector2,yaw: float,ward: int) -> bool:
	var terrain_y := ground(center)
	if terrain_y < .81 or is_road_lane(curb,.23) or absf(terrain_y-ground(curb))>.36:
		return false
	var cell := Vector2i((center/23.0).floor())
	for z in range(-1,2):
		for x in range(-1,2):
			for p: Vector2 in pocket_cells.get(cell+Vector2i(x,z),PackedVector2Array()):
				if p.distance_squared_to(center)<21.0*21.0:
					return false
	var breadth := 4.8 if ward in [District.SERVICE,District.RAIL,District.MARINA] else 4.1
	for p in oriented_lot(center,Vector2(breadth,2.38),yaw):
		if absf(ground(p)-terrain_y)>.29 or is_road_lane(p,1.05) or point_reserved(p,1.1):
			return false
	for plant in preexisting_greenery:
		if absf(plant.x-center.x)>4.4 or absf(plant.z-center.y)>4.4:
			continue
		if planar(plant).distance_squared_to(center)<11.2:
			return false
	return not point_reserved(center,1.3)

func build_curb_pocket(center: Vector2,yaw: float,ward: int,variation: int) -> void:
	var p := at(center)
	var t := Transform3D(Basis(Vector3.UP,yaw),p)
	var local := COLORS[ward] as Color
	var paving := Color("#9b9488") if ward in [District.HILLS,District.MARKET,District.LIDO,District.OCEAN] else Color("#81888a")
	ground_patch(oriented_lot(center,Vector2(4.10,2.37),yaw),.131,paving)
	for x in [-1.61,1.61]:
		var end := at(planar(t*Vector3(x,0,-.95)))
		box(end+Vector3.UP*.096,Vector3(.58,.14,.12),paving.lightened(.18),false,yaw)
	match ward:
		District.CIVIC,District.FINANCIAL:
			var face := t*Vector3(-.6,.73,-.60)
			box(face,Vector3(1.48,1.32,.42),local.darkened(.19),false,yaw)
			box(face+t.basis*Vector3(0,.35,.23),Vector3(1.27,.41,.057),Color("#c1bab0"),false,yaw)
			box(face+t.basis*Vector3(0,-.31,.23),Vector3(1.28,.17,.055),local.lightened(.20),false,yaw)
			for k in [-1,0,1]:
				box(face+t.basis*Vector3(k*.34,.40,.265),Vector3(.25,.26,.018),Color("#ede4cc"),false,yaw)
			box(t*Vector3(1.34,.62,-.52),Vector3(.45,1.04,.49),METRO_DEEP,false,yaw)
		District.MARKET,District.MARINA:
			var wood := Color("#927657")
			for k in range(2+(variation%2)):
				var where := t*Vector3(-1.37+k*.89,.21,-.37+k*.05)
				box(where,Vector3(.80,.41,.62),wood,false,yaw)
				box(where+t.basis*Vector3(0,-.04,.33),Vector3(.68,.11,.027),wood.darkened(.28),false,yaw)
				box(where+Vector3.UP*.22,Vector3(.66,.09,.46),local,false,yaw)
			var table_top := t*Vector3(1.14,.91,-.44)
			box(table_top,Vector3(1.32,.126,.73),wood,false,yaw)
			for side in [-1,1]:
				box(table_top+t.basis*Vector3(side*.48,-.41,.03),Vector3(.12,.83,.57),local,false,yaw)
		District.RAIL,District.CANAL,District.SERVICE:
			var machine := t*Vector3(-.74,.44,-.40)
			box(machine,Vector3(1.68,.78,.70),local,false,yaw)
			box(machine+Vector3.UP*.43,Vector3(1.72,.11,.75),METRO_DEEP,false,yaw)
			for i in 4:
				box(machine+t.basis*Vector3(-.49+i*.28,.18,.366),Vector3(.20,.07,.029),local.darkened(.28),false,yaw)
			for k in [-1,1]:
				var stand := t*Vector3(.54+k*.36,.37,-.05)
				column(stand,.072,.062,.64,Color("#625b52"),8)
				column(stand+Vector3.UP*.23,.076,.068,.12,Color("#c59b5a"),8)
			box(t*Vector3(1.50,.24,-.71),Vector3(.37,.43,.70),local.darkened(.20),false,yaw)
		District.HILLS,District.LIDO,District.OCEAN:
			var flower := t*Vector3(1.22,.14,-.38)
			flower_box(Vector3(flower.x,ground(planar(flower))+.14,flower.z),Vector2(.94,.73),yaw)
			var seat := at(planar(t*Vector3(-.71,0,-.35)))+Vector3.UP*.145
			bench(seat,yaw)
			if ward==District.LIDO:
				var base := t*Vector3(1.20,.34,.60)
				column(base,.17,.14,.55,local.darkened(.19),8)
				column(base+Vector3.UP*.34,.22,.15,.13,Color("#c5cac2"),10)
			else:
				var base := t*Vector3(-1.75,.71,-.51)
				box(base,Vector3(.10,1.43,.10),METRO_DEEP,false,yaw)
				box(base+t.basis*Vector3(.31,.44,.03),Vector3(.72,.30,.094),local,false,yaw)
				box(base+t.basis*Vector3(.31,.44,.081),Vector3(.55,.059,.013),Color("#d4d0b4"),false,yaw)
	record(TYPES[ward],&"arredo",p)
