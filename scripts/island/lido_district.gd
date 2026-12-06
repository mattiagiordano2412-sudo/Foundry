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
const DECK_TIMBER := preload("res://assets/environment/art_pine/pine-cedar.jpg")
const DRAIN := Color("#48535a")
const PLANT_CAP := Color("#bfb297")
const WOOD_DARK := Color("#73594a")
const WOOD_EDGE := Color("#ad8d72")
const SAND_STONE := Color("#c1ab8d")
const GREEN_WATER := Color("#527f79")
const IRON := Color("#485b65")
const RED_SALT := Color("#a96151")
const GREENBELT := [
	Vector2(-235,-933),Vector2(-195,-932),Vector2(-154,-941),Vector2(-114,-946),
	Vector2(-72,-955),Vector2(-31,-960),Vector2(9,-969),Vector2(50,-990),
	Vector2(91,-997),Vector2(133,-1015),Vector2(172,-1029),Vector2(214,-1042),
]
const BEACH_ROOMS := [
	[Vector2(-196,-971),Vector2(15,9),-.11,0], [Vector2(-142,-980),Vector2(16,11),.19,1],
	[Vector2(-116,-988),Vector2(15,9),.29,3], [Vector2(-78,-994),Vector2(15,10),-.39,2],
	[Vector2(-37,-1003),Vector2(14,8),.07,0], [Vector2(2,-1004),Vector2(17,11),-.20,4],
	[Vector2(51,-1007),Vector2(17,12),.19,3], [Vector2(93,-1018),Vector2(17,10),-.26,1],
]
var promenade_stations: Array[Vector2] = []
var joined_boards := 0
var belt_trees := 0
var beach_sets := 0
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
	build_greenbelt(land,mobile)
	build_beach_rooms(land,mobile)
	set_meta("planned_links",planned_links)
	set_meta("promenade_stations",promenade_stations)
	set_meta("joined_boards",joined_boards)
	set_meta("belt_trees",belt_trees)
	set_meta("beach_sets",beach_sets)

func close_to_walk(land: Node3D,p: Vector2,margin: float) -> bool:
	var route_list: Array = []
	route_list.append_array(planned_links)
	route_list.append_array(land.walking_routes)
	for route: PackedVector2Array in route_list:
		if route.size()<2:
			continue
		for i in range(1,route.size()):
			if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,route[i-1],route[i]))<margin*margin:
				return true
	return false

func plantable(land: Node3D,p: Vector2,clearance: float) -> bool:
	if land.ground(p)<-2.0 or land.is_road_lane(p,clearance) or close_to_walk(land,p,clearance):
		return false
	if p.distance_squared_to(HALL)<220.0 or p.distance_squared_to(COURT)<235.0:
		return false
	return true

func build_greenbelt(land: Node3D,mobile: bool) -> void:
	var hues: Array[Color]=[Color("#879164"),Color("#98a071"),Color("#a5a46f"),Color("#9a976b")]
	for index in GREENBELT.size():
		var center: Vector2=GREENBELT[index]
		var part := begin_sector(land,center,"DunePark_%02d" % index,mobile)
		for j in 17:
			var offset:=Vector2.from_angle(j*2.399+index*.93)*sqrt(float(j+2))*Vector2(4.21,1.93)
			var q:=center+offset
			if not plantable(land,q,3.8):
				continue
			var p:Vector3=part.to_local(land.to_global(land.at(q)))
			var scale_value:=.84+.16*float(posmod(j*23+index,8))
			var yaw:=j*1.14+index*.724
			if j%4==0 or j%5==1:
				land.palm(land.at(q),1.04+scale_value*.82)
			else:
				if j%4==2:
					land.broadleaf(land.at(q),1.40+scale_value*.59)
				else:
					part.prop("palmetto_02" if (j+index)%2==0 else "palmetto_04",p,
						Vector3(6.6,5.9,6.6)*scale_value,yaw,true,155.0)
				part.solid(p+Vector3.UP*.68,Vector3(.34,1.36,.34))
			belt_trees+=1
			for i in (3 if mobile else 5):
				var twig:=q+Vector2.from_angle(i*2.4+index*.4+j)*(1.08+i*.39)
				if not plantable(land,twig,2.77):
					continue
				var plant: Vector3=part.to_local(land.to_global(land.at(twig)))
				var leaves: String=["palmetto_02","palmetto_04","shore_leaf","flowers_gold","ground_body"][(j+i)%5]
				part.prop(leaves,plant,Vector3(1.43,.68,1.33)*scale_value,yaw+i*.72,false)
				# Dune-scale patches collect shade at the feet of the groves.
				if i%2==0:
					part.plate("Shore sand and native grass",plant+Vector3.UP*.033,Vector2(2.44,1.92),
						hues[(j+i)%4].lerp(SAND_STONE,.38),yaw)
		part.finish()
		land.flush()
	land.record("Parco delle dune tra la città e il mare",&"paesaggio",land.at(GREENBELT[4]))

func build_beach_rooms(land: Node3D,mobile: bool) -> void:
	var colors: Array[Color]=[Color("#d0b576"),Color("#a86955"),Color("#649290"),Color("#cba68c"),Color("#6f879c")]
	for marker in BEACH_ROOMS.size():
		var row:Array=BEACH_ROOMS[marker]
		var center:Vector2=row[0]
		var radii:Vector2=row[1]
		var orient:float=row[2]
		var tint:=int(row[3])
		var part := begin_sector(land,center,"BeachCluster_%02d_District_Atelier" % marker,mobile)
		for j in (20 if mobile else 26):
			var angle:=j*2.399+marker*.14
			var offset:=Vector2.from_angle(angle)*radii*sqrt((j+.48)/(20.0 if mobile else 26.0))
			var q:=center+offset.rotated(orient)
			if not plantable(land,q,2.81):
				continue
			var point:Vector3=land.at(q)
			var here:Vector3=part.to_local(land.to_global(point))
			var color:Color=colors[tint].lerp(Color("#e1ceb0"),float(j%4)*.14)
			var yaw:=orient+(j%4-1.6)*.17
			var t:=Transform3D(Basis(Vector3.UP,yaw),here)
			land.umbrella(point,color,.86+.083*float(j%4))
			for side in [-1,1]:
				var seat:float=float(side)
				var wood:Color=WOOD_DARK.lightened(float(j%3)*.10)
				block_pair(part,t,seat,wood,color)
			if j%3==0:
				part.ground_tile(t,Vector3(.95,.021,.82),Vector2(.59,1.01),colors[(tint+j+2)%5])
				part.ground_tile(t,Vector3(.95,.023,1.26),Vector2(.59,.080),CREAM)
			if j%5==1:
				part.prop("parcel",t*Vector3(-.84,.045,1.06),Vector3(.33,.31,.36),yaw)
			beach_sets+=1
		var b:Vector2=center+Vector2(4.4,6.8)
		var a:Vector2=center+Vector2(-4.4,6.8)
		var loc0:Vector3=part.to_local(land.to_global(land.at(a)))
		var loc1:Vector3=part.to_local(land.to_global(land.at(b)))
		part.people_route(3,"Arenile del Lido %02d" % marker,loc0,loc1,1.46,[0,1,2],[5,7,9,10,14,18],4)
		part.finish()
		land.flush()
	land.record("Gruppi di ombrelloni e sedute sul Lido",&"arredo",land.at(BEACH_ROOMS[4][0]))

func block_pair(part: Node3D,t: Transform3D,side: float,wood: Color,cloth: Color) -> void:
	var x:=side*.73
	part.block(t,Vector3(x,.23,.64),Vector3(.42,.244,1.65),wood)
	part.block(t,Vector3(x,.379,.86),Vector3(.381,.077,1.04),cloth.lightened(.20))
	part.rail(t*Vector3(x,.27,-.11),t*Vector3(x,.60,.21),.09,wood)


func build_link(land: Node3D,route: PackedVector2Array,width: float,mobile: bool,main: bool) -> void:
	if route.size()<2:
		return
	planned_links.append(route)
	land.map_features.append({"kind":"paths","points":route,"width":width})
	var next_section:=0.0
	var distance := 0.0
	var part: Node3D
	var craft: SurfaceTool
	var next_planter:=8.0
	var next_cleat:=0.0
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
			if is_instance_valid(part):
				if main: part.finish_promenade(craft)
				part.finish()
			part=begin_sector(land,first,"LidoWalk_%03d" % int(distance),mobile)
			next_section=distance+30.0
			if main:
				craft=SurfaceTool.new()
				craft.begin(Mesh.PRIMITIVE_TRIANGLES)
		var boards := maxi(1,roundi(length/(.43 if main else .62)))
		for j in boards:
			var frac: float=(j+.5)/boards
			var q:=first.lerp(finish_p,frac)
			if land.is_road_lane(q,.40):
				continue
			var center: Vector3=part.to_local(land.to_global(land.at(q)))
			var skin:=WOOD_EDGE.lerp(SAND_STONE,float(posmod(i*17+j*31,19))*.04)
			part.plate("Cedar deck backing",center+Vector3.UP*(.078 if main else .086),Vector2(width,length/boards+.06),skin.darkened(.18 if main else .0),angle)
			if main:
				var board_length:=length/boards
				var station:=distance+frac*length
				var seam:float=[-.71,.63,-.13,1.02,-1.02][posmod(joined_boards,5)]
				part.deck_board(craft,land,q,side,forward,-width*.5+.10,seam-.009,board_length,joined_boards)
				part.deck_board(craft,land,q,side,forward,seam+.009,width*.5-.10,board_length,joined_boards+3)
				joined_boards+=1
				var fasteners:=station>=next_cleat
				if fasteners: next_cleat=station+1.1
				for k in [-1,1]:
					var f:=float(k)
					var p:Vector2=q+side*f*(width*.50-.086)
					var edge:Vector3=part.to_local(land.to_global(land.at(p)))
					part.plate("Deck perimeter channel",edge+Vector3.UP*.105,Vector2(.169,board_length+.029),DRAIN,angle)
					var edge_y:=edge.y
					for grate in range(maxi(1,roundi(board_length/.14))):
						var h:=((float(grate)+.5)/float(maxi(1,roundi(board_length/.14)))-.5)*board_length
						var lip:=edge+Vector3(forward.x*h,.108,forward.y*h)
						part.plate("Alternating drain slots",lip,Vector2(.112,.040),DRAIN.lightened(.23),angle)
					if fasteners:
						var inner:Vector3=edge+Vector3(-side.x*f*.122,.117,-side.y*f*.122)
						part.plate("Recessed decking fastener",inner,Vector2(.041,.037),DRAIN.lightened(.22),angle)
					# Visible wood end and metal lip set into the sand, not floating black lines.
					edge.y=edge_y+.049
					part.box(edge+Vector3(side.x*f*.078,0,side.y*f*.078),Vector3(.083,.16,board_length+.026),WOOD_DARK,angle)
				if station>=next_planter:
					next_planter=station+8.4
					for k in [-1,1]:
						var anchor:=q+side*float(k)*(width*.5+.85)
						if shore_garden_clear(land,anchor) and shore_garden_clear(land,anchor-forward*1.75) and shore_garden_clear(land,anchor+forward*1.75):
							part.promenade_garden(land,anchor,forward,int(station)+k)
							promenade_stations.append(anchor)
			else:
				for k in [-1,1]:
					var p:Vector2=q+side*float(k)*(width*.50-.083)
					var edge:Vector3=part.to_local(land.to_global(land.at(p)))
					part.plate("Sealed footpath edge",edge+Vector3.UP*.095,Vector2(.147,length/boards+.076),WOOD_DARK,angle)
			if main and i%15==2 and j==0 and q.distance_to(HALL)>18.0:
				var p2:=q+side*(width*.5+1.50)
				var marker:Vector3=part.to_local(land.to_global(land.at(p2)))
				part.beach_lamp(marker,angle)
		if is_instance_valid(land.detail_dressing):
			var a:Vector3=land.at(first-side*width*.5)+Vector3.UP*.091
			var b:Vector3=land.at(first+side*width*.5)+Vector3.UP*.091
			var c:Vector3=land.at(finish_p-side*width*.5)+Vector3.UP*.091
			var d:Vector3=land.at(finish_p+side*width*.5)+Vector3.UP*.091
			land.detail_dressing.record_quad(land.to_global(a),land.to_global(b),land.to_global(c),land.to_global(d),0,7)
		distance+=length
	if is_instance_valid(part):
		if main: part.finish_promenade(craft)
		part.finish()

func deck_board(stream:SurfaceTool,land:Node3D,q:Vector2,side:Vector2,forward:Vector2,x0:float,x1:float,depth:float,seed:int) -> void:
	var half:=depth*.5-.010
	var corners:=[Vector2(x0,-half),Vector2(x1,-half),Vector2(x1,half),Vector2(x0,half)]
	var tint:=Color("#c4cac9").lerp(Color("#a6adae"),float(posmod(seed*11,17))*.043)
	var uv_offset:=float(posmod(seed*13,19))*.04
	for index in [0,2,1,0,3,2]:
		var v:Vector2=corners[index]
		var p:Vector2=q+side*v.x+forward*v.y
		var pt:Vector3=to_local(land.to_global(land.at(p)))
		stream.set_normal(Vector3.UP)
		stream.set_color(tint)
		stream.set_uv(Vector2(v.x*.28+uv_offset,v.y*.24+uv_offset))
		stream.add_vertex(pt+Vector3.UP*.110)

func finish_promenade(stream:SurfaceTool) -> void:
	if not stream: return
	var mesh:=stream.commit()
	if mesh==null or mesh.get_surface_count()==0: return
	var deck:=MeshInstance3D.new()
	deck.name="Staggered weathered wood with longitudinal grain"
	deck.mesh=mesh
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=DECK_TIMBER
	mat.roughness=.87
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	deck.material_override=mat
	deck.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(deck)

func shore_garden_clear(land:Node3D,q:Vector2) -> bool:
	if land.ground(q)<-1.98 or land.is_road_lane(q,2.2):
		return false
	if q.distance_to(HALL)<10.5 or q.distance_to(COURT)<9.0:
		return false
	for access in ACCESS:
		for i in range(1,access.size()):
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q,access[i-1],access[i]))<4.9:
				return false
	for route:PackedVector2Array in land.walking_routes:
		for i in range(1,route.size()):
			if q.distance_to(Geometry2D.get_closest_point_to_segment(q,route[i-1],route[i]))<1.28:
				return false
	return true

func promenade_garden(land:Node3D,q:Vector2,forward:Vector2,seed:int) -> void:
	var yaw:=atan2(forward.x,forward.y)
	var base:Vector3=to_local(land.to_global(land.at(q)))
	var t:=Transform3D(Basis(Vector3.UP,yaw),base)
	var length:=3.8+float(posmod(seed,4))*.56
	var width:=1.18
	# Built stone retaining side, cap, then a recessed soil bed.
	for side in [-1,1]:
		var f:=float(side)
		block(t,Vector3(width*.48*f,.16,0),Vector3(.22,.43,length+.12),PLANT_CAP.darkened(.19))
		block(t,Vector3(width*.48*f,.395,0),Vector3(.27,.10,length+.19),PLANT_CAP)
		for row in 2:
			for j in int(length/.56):
				var z:float=(float(j)-floorf(length/.56)*.5+.50)*.56+(float(row)-.5)*.17
				var stone:=PLANT_CAP.darkened(.05+float(posmod(j+seed+row*3,5))*.055)
				block(t,Vector3(width*.58*f,.096+float(row)*.153,z),Vector3(.09,.137,.528),stone)
		block(t,Vector3(0,.133,length*.5*f),Vector3(width+.19,.38,.21),PLANT_CAP.darkened(.12))
		block(t,Vector3(0,.395,length*.5*f),Vector3(width+.29,.105,.26),PLANT_CAP)
	block(t,Vector3(0,.266,0),Vector3(width-.12,.14,length-.12),Color("#71644d"))
	for j in 7:
		var k:=float(j)
		var z:float=(k-3.)*length*.126
		var leaf:String=["shore_leaf","ground_body","shore_bloom","flowers_pink","shore_leaf","flowers_gold","ground_bright"][posmod(j+seed,7)]
		var spread:=.59+float(posmod(j*13+seed,4))*.091
		prop(leaf,t*Vector3(.16*sin(k*8.4),.326,z),Vector3(spread,.38+spread*.46,spread*.90),yaw+k*1.6)
	if posmod(seed,5)==1 and land.ground(q)>.1:
		prop("palmetto_01",t*Vector3(0,.34,0),Vector3(4.15,5.55,4.15),yaw,true,139.0)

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
	# Striped valance and exposed timber over the two ends that face the walk.
	for side in [-1,1]:
		var f:=float(side)
		for j in 18:
			var z:float=(float(j)-8.5)*.451
			var fabric:=Color("#ded1ac") if j%3!=0 else GREEN_WATER.lightened(.19)
			block(t,Vector3(f*8.40,3.30,z),Vector3(.085,.28-(.056 if j%2==0 else .0),.454),fabric)
		block(t,Vector3(f*8.38,3.48,0),Vector3(.27,.14,8.65),WOOD_DARK)
		for z in [-3.78,3.78]:
			rail(t*Vector3(f*8.01,2.62,float(z)),t*Vector3(f*6.7,3.43,float(z)),.139,WOOD_DARK)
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
