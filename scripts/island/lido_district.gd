extends "res://scripts/island/county_places.gd"
## A second line of public movement along the shoreline: stair, lower deck,
## central pavilion and sports court. Its landward entries rejoin the Lido.
const START := Vector2(-233.5,-961.0)
const HALL := Vector2(-103.0,-972.8)
const COURT := Vector2(-34.5,-990.0)
const WALK := [
	START,Vector2(-216.8,-960.7),Vector2(-197.7,-962.9),
	Vector2(-175.1,-965.5),Vector2(-154.5,-969.8),
	Vector2(-129.3,-972.1),HALL,Vector2(-80.4,-976.2),
	Vector2(-55.8,-982.4),Vector2(-33.8,-983.8),Vector2(-16.3,-981.3),
	Vector2(2.4,-979.8),Vector2(23.0,-979.1),Vector2(45.2,-980.9),
]
const ACCESS := [
	[Vector2(-232.3,-935.0),Vector2(-233.5,-949.0),START],
	[Vector2(-104.5,-946.2),Vector2(-104.3,-956.4),HALL],
	[Vector2(47.0,-970.4),Vector2(45.6,-975.0),Vector2(45.2,-980.9)],
]
const WOOD_DARK := Color("#73594a")
const WOOD_EDGE := Color("#ad8d72")
const SAND_STONE := Color("#c1ab8d")
const GREEN_WATER := Color("#527f79")
const IRON := Color("#485b65")
const RED_SALT := Color("#a96151")
var planned_links: Array[PackedVector2Array] = []
var screens: Array[Dictionary] = []

static func install(land: Node3D,mobile: bool) -> void:
	var layout := new()
	land.add_child(layout)
	layout.name="ConnectedLido"
	layout.build_shore(land,mobile)

func begin_sector(land: Node3D,q: Vector2,tag: String,mobile: bool) -> Node3D:
	var part := new()
	add_child(part)
	part.global_position=land.to_global(land.at(q))
	part.begin(tag,mobile)
	return part

func build_shore(land: Node3D,mobile: bool) -> void:
	var spine:=land.smooth_route(WALK,false) as PackedVector2Array
	build_link(land,spine,4.12,mobile,true)
	for link in ACCESS:
		var route:=land.smooth_route(link,false) as PackedVector2Array
		build_link(land,route,2.77,mobile,false)
	var hall := begin_sector(land,HALL,"LidoSalt_District_Atelier",mobile)
	hall.salt_pavilion()
	hall.finish()
	var court := begin_sector(land,COURT,"LidoSport_District_Atelier",mobile)
	court.sport_court()
	court.finish()
	for entry in [[Vector2(-204.4,-956.0),.075,0],[Vector2(-163.3,-961.7),.155,1],
			[Vector2(-118.8,-960.4),.15,2],[Vector2(-65.5,-970.2),.20,3],
			[Vector2(-6.0,-990.4),-.10,4],[Vector2(35.0,-987.6),-.045,5]]:
		var stop := begin_sector(land,entry[0],"LidoEdge_%02d" % int(entry[2]),mobile)
		stop.approach_landscape(float(entry[1]),int(entry[2]))
		stop.finish()
	land.day_night_lamp_points.append(land.to_local(hall.to_global(Vector3(0,3.35,-.2))))
	land.day_night_lamp_points.append(land.to_local(court.to_global(Vector3(8.7,2.85,5.5))))
	land.record("Passeggiata bassa del Lido",&"struttura",land.at(START))
	land.record("Padiglione del Sale attraversabile",&"struttura",land.at(HALL))
	land.record("Campo sulla sabbia e officina delle tavole",&"struttura",land.at(COURT))
	var node := begin_sector(land,Vector2(-180.6,-964.0),"LidoDune_District_Atelier",mobile)
	node.dune_court()
	node.finish()
	set_meta("planned_links",planned_links)

func build_link(land: Node3D,route: PackedVector2Array,width: float,mobile: bool,main: bool) -> void:
	if route.size()<2:
		return
	planned_links.append(route)
	land.map_features.append({"kind":"paths","points":route,"width":width})
	var next_section:=0.0
	var distance := 0.0
	var part: Node3D
	for i in range(1,route.size()):
		var first:=route[i-1]
		var finish_p:=route[i]
		var forward:=first.direction_to(finish_p)
		var side:=forward.orthogonal()
		var angle := atan2(forward.x,forward.y)
		var length:=first.distance_to(finish_p)
		if length<.015:
			continue
		if not is_instance_valid(part) or distance>next_section:
			if is_instance_valid(part): part.finish()
			part=begin_sector(land,first,"LidoWalk_%03d" % int(distance),mobile)
			next_section=distance+30.0
		var boards := maxi(1,roundi(length/.62))
		for j in boards:
			var frac: float=(j+.5)/boards
			var q:=first.lerp(finish_p,frac)
			if land.is_road_lane(q,.40):
				continue
			var center: Vector3=part.to_local(land.to_global(land.at(q)))
			var skin:=WOOD_EDGE.lerp(SAND_STONE,float(posmod(i*17+j*31,19))*.04)
			part.plate("Cedar traversing deck",center+Vector3.UP*.064,Vector2(width,length/boards+.06),skin,angle)
			for k in [-1,1]:
				var p:Vector2=q+side*float(k)*(width*.50-.083)
				var edge:Vector3=part.to_local(land.to_global(land.at(p)))
				part.plate("Sealed footpath edge",edge+Vector3.UP*.073,Vector2(.147,length/boards+.076),WOOD_DARK,angle)
			if main and i%15==2 and j==0 and q.distance_to(HALL)>18.0:
				var p2:=q+side*(width*.5+1.50)
				var marker:Vector3=part.to_local(land.to_global(land.at(p2)))
				part.beach_lamp(marker,angle)
		if is_instance_valid(land.detail_dressing):
			var a:Vector3=land.at(first-side*width*.5)+Vector3.UP*.069
			var b:Vector3=land.at(first+side*width*.5)+Vector3.UP*.069
			var c:Vector3=land.at(finish_p-side*width*.5)+Vector3.UP*.069
			var d:Vector3=land.at(finish_p+side*width*.5)+Vector3.UP*.069
			land.detail_dressing.record_quad(land.to_global(a),land.to_global(b),land.to_global(c),land.to_global(d),0,7)
		distance+=length
	if is_instance_valid(part): part.finish()

func beach_lamp(p: Vector3,yaw:float) -> void:
	var t:=Transform3D(Basis(Vector3.UP,yaw),p)
	block(t,Vector3(0,1.31,0),Vector3(.108,2.63,.105),IRON)
	block(t,Vector3(0,.274,0),Vector3(.164,.548,.178),SAND_STONE)
	block(t,Vector3(.24,2.626,0),Vector3(.58,.081,.094),IRON)
	block(t,Vector3(.47,2.56,0),Vector3(.24,.156,.232),GREEN_WATER)
	block(t,Vector3(.47,2.48,0),Vector3(.153,.061,.162),CREAM)

func salt_pavilion() -> void:
	var t:=Transform3D(Basis.IDENTITY,Vector3.ZERO)
	var width := 16.8
	var depth := 9.5
	for i in 24:
		for j in 14:
			ground_tile(t,Vector3((i-11.5)*.695,.068,(j-6.5)*.683),Vector2(.687,.674),
				SAND_STONE.lerp(Color("#ddc5a2"),float((i*3+j*11)%7)*.09))
	# Lower route passes through the long centre aisle. Rooms and counters
	# sit behind it, not in the middle of the pedestrian approach.
	for x in [-8.04,-4.01,4.01,8.04]:
		for z in [-3.91,3.91]:
			block(t,Vector3(x,1.69,z),Vector3(.188,3.38,.191),WOOD_DARK,true)
			block(t,Vector3(x,.381,z),Vector3(.30,.75,.34),SAND_STONE)
		block(t,Vector3(x,3.43,0),Vector3(.26,.26,8.98),WOOD_DARK)
	for z in [-4.18,-1.80,1.8,4.18]:
		block(t,Vector3(0,3.50,z),Vector3(width+.39,.25,.23),RED_SALT)
	silo_roof(t,width,depth,3.59,GREEN_WATER)
	for x in [-5.59,5.59]:
		for z in [-2.83,2.99]:
			block(t,Vector3(x,.52,z),Vector3(2.85,1.04,.73),WOOD_DARK,true)
			block(t,Vector3(x,1.09,z),Vector3(3.0,.13,.86),SAND_STONE)
		var framed := Transform3D(Basis.IDENTITY,Vector3(x,0,-4.08))
		block(framed,Vector3(0,1.48,0),Vector3(3.43,2.96,.21),RED_SALT,true)
		block(framed,Vector3(0,2.27,.125),Vector3(2.32,1.12,.10),GREEN_WATER)
		for j in 3:
			block(framed,Vector3((j-1)*.66,2.30,.191),Vector3(.53,.71,.04),CREAM.darkened(.21))
		block(framed,Vector3(0,1.63,.22),Vector3(2.42,.15,.41),SAND_STONE)
		var letter := "ACQUA E SALE" if x<0 else "PUNTO MARE"
		paint_label(framed,letter,Vector3(0,3.04,.16),.24)
	for x in [-2.1,2.1]:
		block(t,Vector3(x,3.263,0),Vector3(.075,.35,.075),IRON)
		block(t,Vector3(x,3.075,0),Vector3(.403,.155,.44),IRON)
		block(t,Vector3(x,2.98,0),Vector3(.33,.041,.37),CREAM)
	block(t,Vector3(0,3.18,4.43),Vector3(6.91,.54,.129),GREEN_WATER)
	paint_label(t,"PADIGLIONE DEL SALE",Vector3(0,3.17,4.506),.286)
	people_route(3,"Padiglione del Sale",Vector3(-6.43,.04,0),Vector3(6.43,.04,0),1.09,[0,1,2],[4,6,9,10,14,18],5)
	authored["Padiglione del Sale"]=1

func sport_court() -> void:
	var t:=Transform3D(Basis(Vector3.UP,-.13),Vector3(0,0,-2.61))
	var linen:=Color("#e4d7b4")
	ground_tile(t,Vector3(0,.068,0),Vector2(19.6,10.48),Color("#cba981"))
	for x in [-8.0,8.0]:
		ground_tile(t,Vector3(x,.087,0),Vector2(.078,8.12),linen)
	for z in [-4.07,4.07]:
		ground_tile(t,Vector3(0,.087,z),Vector2(16.06,.078),linen)
	for z in [-4.36,4.36]:
		block(t,Vector3(0,1.06,z),Vector3(.13,2.12,.13),GREEN_WATER,true)
		block(t,Vector3(0,.24,z),Vector3(.33,.47,.33),IRON)
	for i in 24:
		var z:float=(i-11.5)*.352
		block(t,Vector3(0,1.73,z),Vector3(.04,.61,.039),linen)
	for y in [1.46,1.66,1.86,2.06]:
		block(t,Vector3(0,y,0),Vector3(.04,.043,8.65),linen)
	for x in [-9.92,9.92]:
		block(t,Vector3(x,.27,.12),Vector3(.70,.54,3.46),WOOD_DARK,false)
		block(t,Vector3(x,.545,.12),Vector3(.79,.103,3.68),SAND_STONE)
	var room:=Transform3D(Basis(Vector3.UP,PI),Vector3(13.5,0,-3.0))
	opening(room,-3.55,3.55,2.32,2.06,2.87,GREEN_WATER,SAND_STONE)
	for side in [-1,1]:
		block(room,Vector3(side*3.49,1.43,0),Vector3(.204,2.87,4.24),GREEN_WATER,true)
	block(room,Vector3(0,1.43,-2.04),Vector3(7.08,2.87,.211),GREEN_WATER,true)
	silo_roof(room,7.23,4.38,2.88,RED_SALT)
	ground_tile(room,Vector3(0,.071,0),Vector2(7.33,4.28),WOOD_EDGE)
	for x in [-2.52,2.49]:
		block(room,Vector3(x,.58,-.52),Vector3(.87,1.12,2.43),WOOD_DARK,true)
		var a:=room*Vector3(x-.18,1.44,.35)
		var b:=room*Vector3(x-.12,1.92,-1.42)
		rail(a,b,.129,linen)
	paint_label(room,"RIMESSA TAVOLE",Vector3(0,2.72,2.21),.236)
	beach_lamp(Vector3(8.7,0,5.50),0)
	authored["Campo sulla sabbia"]=1
	authored["Rimessa delle tavole"]=1

func approach_landscape(yaw: float,design: int) -> void:
	var t:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	# Fences and dune pockets sit off the walking line. They signal a use
	# (protected plants, turn onto a deck or space to stop), not a rank of litter.
	var length:=10.2 if design%3==0 else 8.15
	var bed:=Color("#b09a76")
	var fine:=Color("#c4ab80")
	for j in 17:
		var x: float=(j-8.0)*length/17.0
		var z:=sin(j*.37+design)*.26
		var width: float=(2.9+sin(j*.38+design)*.73)*smoothstep(-2,3,j)*(1.0-smoothstep(13,19,j))
		ground_tile(t,Vector3(x,.038,z),Vector2(length/17.0+.036,maxf(.16,width)),
			bed.lerp(fine,.31+float((j*5+design*3)%11)*.057))
		if j%2==0 and j>=2 and j<16:
			var grass:=Vector3(x,.035,z+cos(j*.87)*.81)
			var model: String = ["shore_leaf","flowers_gold","shore_bloom","beach_grass"][posmod(j*3+design,4)]
			if not atlas.has(model):
				model="shore_leaf"
			prop(model,t*grass,Vector3(.72,.42,.73)*(.69+float(j%5)*.11),yaw+j*.621)
			if (j+design)%4==0:
				prop("flat_rock",t*(grass+Vector3(.38,.034,.23)),Vector3(.78,.32,.61),yaw+j*.2)
		if j%4==0 and j>0 and j<15:
			var post:=Vector3(x,0,1.56)
			block(t,post+Vector3.UP*.34,Vector3(.106,.69,.131),WOOD_DARK)
			block(t,post+Vector3.UP*.687,Vector3(.14,.059,.151),SAND_STONE)
			if j<12:
				var p0:=t*(post+Vector3(0,.61,0))
				var p1:=t*(post+Vector3(length*4.0/17.0,.610,0))
				var mid:=p0.lerp(p1,.5)-Vector3.UP*.07
				rail(p0,mid,.037,IRON)
				rail(mid,p1,.037,IRON)
	if design in [1,3]:
		var place:=t*Vector3(0,0,-2.16)
		prop("street_seat",place,Vector3(1.63,.88,.57),yaw)
		for j in [-1,1]:
			var q:=t*Vector3(float(j)*1.78,0,-2.17)
			plate("Low shoulder tile",q+Vector3.UP*.048,Vector2(.59,.87),fine,yaw)
	elif design==5:
		beach_lamp(t*Vector3(-3.4,0,-1.95),yaw)

func dune_court() -> void:
	var t:=Transform3D(Basis(Vector3.UP,.27),Vector3(0,.0,-3.32))
	for i in 13:
		var tone:=SAND_STONE.lerp(RED_SALT,float(i%3)*.153)
		var a:=float(i)*.152
		var local:=Vector3(-sin(a)*6.3,.286,-cos(a)*4.85+1.7)
		var yaw:=i*.107
		box(t*local,Vector3(1.02,.57,1.12),tone,yaw)
		box(t*(local+Vector3.UP*.316),Vector3(1.01,.113,1.19),SAND_STONE,yaw)
	var edges := [Vector3(-3.64,0,1.62),Vector3(-7.09,0,-3.11),Vector3(-3.88,0,-8.34)]
	for j in edges.size():
		var p2:=edges[j] as Vector3
		prop("shore_bloom",t*p2,Vector3(1.04,.59,.78),j*.39)
		prop("flat_rock",t*(p2+Vector3(.83,.02,-.88)),Vector3(.77,.37,.65),j*.62)
	authored["Corte delle dune"]=1
