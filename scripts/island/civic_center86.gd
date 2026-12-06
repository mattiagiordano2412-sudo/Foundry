extends "res://scripts/island/marina_basin82.gd"
## Strengthen the real Civic / Market street walls from surveyed legal voids.
## Protect the central fountain, existing market and the public foot link.
const FRAME86:=Rect2(-1440.,-581.,462.,412.)
const FOUNTAIN86:=Vector2(-1180.,-326.)
const MARKET86:=Vector2(-1180.,-247.)
const CANDIDATES86:=[
	[Vector2(-1362,-292),Vector2(39.,19.),.19,10,3,"CORTI DELLA STAMPA",Color("#c1b4a1")],
	[Vector2(-1416,-490),Vector2(34.,17.),.19,13,4,"TORRE DELLE POSTE",Color("#b2bac2")],
	[Vector2(-1011,-238),Vector2(28.,15.),.41,8,3,"EMPORIO SAN PIERO",Color("#c8b095")],
	[Vector2(-1299,-526),Vector2(36.,19.),.44,11,0,"BIBLIOTECA DELLA CITTÀ",Color("#d4c2a9")],
	[Vector2(-1236,-247),Vector2(31.,14.),.52,5,4,"LOGGIA DEI LIBRAI",Color("#bca798")],
	[Vector2(-1029,-544),Vector2(37.,18.),.30,14,1,"PALAZZO NORD",Color("#aebfc2")],
	[Vector2(-1155,-562),Vector2(31.,17.),.16,15,3,"TORRE DELLA CARTA",Color("#b7bac8")],
	[Vector2(-1200,-490),Vector2(40.,21.),.54,9,4,"GRAND HOTEL CIVICO",Color("#d1b4a5")],
	[Vector2(-1389,-373),Vector2(35.,18.),.29,12,3,"CASE DEGLI ORAFI",Color("#bac2b6")],
	[Vector2(-1101,-517),Vector2(32.,18.),.41,15,2,"TORRE DEI VETRAI",Color("#9db2b6")],
	[Vector2(-1191,-436),Vector2(31.,15.),.31,8,4,"GALLERIA DEL TEATRO",Color("#d5be9e")],
	[Vector2(-1362,-238),Vector2(28.,16.),.18,7,3,"PIAZZA DELLE CORDE",Color("#b8c5bd")],
	[Vector2(-1074,-355),Vector2(33.,18.),.44,12,4,"PALAZZO DELLA FIERA",Color("#b8b8ba")],
	[Vector2(-1119,-229),Vector2(28.,14.),.31,5,3,"FORNO DEL MERCATO",Color("#d2ab92")],
	[Vector2(-1272,-382),Vector2(30.,16.),.39,8,0,"ARCHIVIO DELLA MUSICA",Color("#b3bfa8")],
	[Vector2(-1308,-274),Vector2(33.,17.),.32,10,4,"CORTILE DEL RAME",Color("#cfb09b")],
	[Vector2(-1389,-427),Vector2(24.,14.),.11,9,3,"PASSAGGIO DI GIADA",Color("#b0bbb2")],
	[Vector2(-1101,-454),Vector2(27.,15.),.30,10,4,"GALLERIA DELLE ARTI",Color("#cbc3ae")],
	[Vector2(-1065,-202),Vector2(25.,14.),.35,7,3,"TESSUTI DEL BORGO",Color("#bfab99")],
	[Vector2(-1344,-562),Vector2(28.,16.),.52,13,1,"TORRE DEL TEMPO",Color("#aebcce")],
	[Vector2(-1335,-436),Vector2(31.,17.),.53,8,4,"CORTI LOMBARDE",Color("#d0bfa5")],
	[Vector2(-1119,-310),Vector2(28.,13.),.33,6,3,"TEATRO DELLA LOGGIA",Color("#cea68d")],
	[Vector2(-1245,-544),Vector2(29.,16.),.35,12,4,"RESIDENZE CENTRALI",Color("#c2b9ae")],
	[Vector2(-1398,-553),Vector2(26.,15.),.32,8,3,"CINEMA MAESTRALE",Color("#b9a7ba")],
]
const LANDINGS86:=[
	[Vector2(-1244,-253),Vector2(35,21),-.16],
	[Vector2(-1119,-318),Vector2(32,19),.17],
	[Vector2(-1274,-386),Vector2(33,22),.02],
	[Vector2(-1369,-292),Vector2(40,25),-.09],
	[Vector2(-1122,-226),Vector2(30,18),.03],
	[Vector2(-1197,-440),Vector2(31,20),.00],
	[Vector2(-1074,-364),Vector2(38,23),.27],
]
var surfaces86:=0.
var west_halls:=0
var market_halls:=0
var north_halls:=0

static func mount_civic86(terrain:Node3D,mobile:bool)->void:
	var quarter:=new()
	quarter.name="CivicCenter86"
	quarter.plan_bounds=FRAME86
	quarter.land=terrain
	terrain.add_child(quarter)
	quarter.finish_layout86(mobile)

func heritage_clear86(q:Vector2,margin:float)->bool:
	return q.distance_to(FOUNTAIN86)>45.+margin and q.distance_to(MARKET86)>26.+margin

func finish_layout86(mobile:bool)->void:
	setup_mats()
	for route:PackedVector2Array in land.walking_routes:
		for q:Vector2 in route:
			if plan_bounds.grow(21).has_point(q):
				old_paths.append(route)
				break
	collect_solids(land)
	mesh77=batch_stream()
	lido_avenue_sidewalk81()
	for i in CANDIDATES86.size():
		var design:Array=CANDIDATES86[i].duplicate()
		var q:=fit_basin82(design)
		if not q.is_finite() or not heritage_clear86(q,Vector2(design[1]).length()*.53):continue
		attach_hall82(design,q,i,mobile)
		west_halls+=int(q.x<-1270.)
		market_halls+=int(q.y>-320.)
		north_halls+=int(q.y<-426.)
	configure_paths()
	for i in parcels77.size():
		build_forecourt(parcels77[i],i)
	pave_floors86(mobile)
	if paving77>0:
		var surf:=ShaderMaterial.new()
		surf.shader=WEST_STONE74
		surf.set_shader_parameter("finish_detail",QUAY)
		node_mesh(mesh77,"Civic stone around existing public places",surf)
	land.flush()
	set_meta("civic_86",{"plots":parcels77,"paths":links77,"metres":paths77,"tiles":paving77,
		"area":surfaces86,"volumes":forms81,"shops":shops81,"west":west_halls,"market":market_halls,
		"north":north_halls,"arterial_walk":road_walk_metres81})
	print("CIVIC86 plots=",parcels77," paths=",links77.size()," metres=",paths77," area=",surfaces86,
		" volumes=",forms81," frontage=",shops81," west=",west_halls," market=",market_halls," north=",north_halls)

func pave_floors86(mobile:bool)->void:
	for row in LANDINGS86.size():
		var entry:Array=LANDINGS86[row]
		var dim:Vector2=entry[1]
		var space:=Transform2D(entry[2],entry[0])
		var count:=Vector2i((dim/1.53).ceil())
		var unit:=dim/Vector2(count)
		for j in count.x:
			for k in count.y:
				var p:Vector2=-dim*.50+Vector2(j,k)*unit
				var center:=space*(p+unit*.50)
				if not heritage_clear86(center,4.) or not clear_path77(center,.40) or land.ground(center)<.87:continue
				var corners:=PackedVector2Array([space*p,space*(p+Vector2(unit.x,0)),space*(p+unit),space*(p+Vector2(0,unit.y))])
				var tint:=Color("#dac7a9").lerp(Color("#a9ac9d"),float(posmod(row+3*j+2*k,7))*.041)
				if j in [0,1,count.x-2,count.x-1] or k in [0,1,count.y-2,count.y-1]:tint=tint.lerp(Color("#837f79"),.25)
				if not tile_path(corners,tint,Vector2.INF,.167):continue
				surfaces86+=unit.x*unit.y
				if j%4==0 and k%3==0 and is_instance_valid(land.detail_dressing):
					land.detail_dressing.record_quad(land.at(corners[0])+Vector3.UP*.166,land.at(corners[1])+Vector3.UP*.166,
						land.at(corners[3])+Vector3.UP*.166,land.at(corners[2])+Vector3.UP*.166,1)
		for side in [-1,1]:
			var p:=space*Vector2(dim.x*.37*float(side),dim.y*.29)
			if not heritage_clear86(p,4.) or not clear_path77(p,2.) or land.point_reserved(p,.6):continue
			var foot:Vector3=land.at(p)+Vector3.UP*.167
			land.flower_box(foot,Vector2(2.66,1.28),-entry[2])
			if side>0:land.lamp(foot+Vector3(1.33,0,.81),-entry[2])
			else:land.bench(foot+Vector3(0,0,1.43),-entry[2])
