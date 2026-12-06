extends "res://scripts/island/lido_citywall81.gd"
## Connect active shoreline fronts, monumental mid-rise corners and the
## inland skyline in one street district. A shell occupies a real lot; no
## scenery-only silhouette and no imaginary car lanes over the water.
const BASIN82 := Rect2(992,794,605,423)
const BASIN_ROWS82 := [
	[Vector2(1192,1092),Vector2(36.,20.),.30,11,0,"CORTE DEL ROSMARINO",Color("#dec2aa")],
	[Vector2(1252,1077),Vector2(31.,18.),.43,15,2,"TORRE DELLE MAREE",Color("#a4c6c5")],
	[Vector2(1300,1064),Vector2(35.,18.),.20,11,4,"GALLERIA DEL MOLO",Color("#d2b6ab")],
	[Vector2(1347,1038),Vector2(42.,22.),.75,16,1,"HOTEL GIADA",Color("#c8b7ab")],
	[Vector2(1384,1022),Vector2(31.,17.),.65,10,3,"OFFICINE DEL VENTO",Color("#b5c7bf")],
	[Vector2(1420,1045),Vector2(35.,20.),.55,13,0,"PALAZZO NEREIDE",Color("#d4c3a9")],
	[Vector2(1470,1032),Vector2(36.,18.),.32,12,2,"IL BALCONE SUL GOLFO",Color("#c9a8a2")],
	[Vector2(1516,1017),Vector2(32.,19.),.16,7,4,"EMBARCADERO",Color("#aac7ba")],
	[Vector2(1270,1014),Vector2(32.,18.),.27,17,1,"TORRE FENICE",Color("#a9bec9")],
	[Vector2(1330,995),Vector2(40.,22.),.61,12,0,"PALAZZO SALE",Color("#d8b8a5")],
	[Vector2(1390,975),Vector2(41.,24.),.49,18,3,"GRAND HOTEL DEL PORTO",Color("#c9c4ad")],
	[Vector2(1461,950),Vector2(32.,19.),.42,14,2,"TORRE CORALLO",Color("#aac5c5")],
	[Vector2(1502,949),Vector2(32.,18.),.39,10,4,"VECCHIA LANTERNA",Color("#cbb2aa")],
	[Vector2(1322,949),Vector2(26.,15.),.13,11,1,"SERRA DEL MARE",Color("#b1c6b7")],
	[Vector2(1395,1131),Vector2(24.,14.),.79,7,0,"MERCATO DI MARINA",Color("#d8bb9b")],
	[Vector2(1450,1121),Vector2(23.,13.),.58,6,3,"PORTICO DEL SOLE",Color("#c5aca1")],
	[Vector2(1377,1087),Vector2(29.,16.),.68,8,2,"CAFFÈ DEL MOLO",Color("#c6d1bc")],
	[Vector2(1197,1032),Vector2(30.,18.),.35,12,4,"CORTE DELLA DARSENA",Color("#b3c8c2")],
	[Vector2(1176,969),Vector2(29.,17.),.61,13,3,"CASA DELLE RETI",Color("#d8aa96")],
	[Vector2(1358,904),Vector2(36.,20.),.18,14,1,"RESIDENZE GOLFO",Color("#c5c9b0")],
	[Vector2(1480,923),Vector2(35.,20.),.41,16,2,"TORRE ALISEO",Color("#c3c4ab")],
	[Vector2(1207,874),Vector2(33.,22.),.29,11,4,"CORTI LAGUNA",Color("#afc3b9")],
	[Vector2(1320,866),Vector2(31.,17.),.36,15,0,"CASA ARGENTO",Color("#d9c2a8")],
	[Vector2(1453,851),Vector2(30.,18.),.20,16,3,"CASA DELL’ORIZZONTE",Color("#b7bdc8")],
	# Bridge all three bands with narrower wedges instead of leaving full
	# blocks empty around the towers. Footprints still pass the real checks.
	[Vector2(1230,953),Vector2(24.,14.),.25,8,2,"MERCATO DEI FIORI",Color("#ddbcb0")],
	[Vector2(1279,924),Vector2(23.,13.),.35,11,0,"CASA DEL TÈ",Color("#a8c4c0")],
	[Vector2(1234,1004),Vector2(23.,13.),.18,7,4,"PORTICO DEL RAME",Color("#cba58d")],
	[Vector2(1310,965),Vector2(23.,14.),.35,13,1,"HOTEL GLICINE",Color("#c6b7c8")],
	[Vector2(1384,931),Vector2(19.,12.),.34,11,3,"CORTILE VIOLA",Color("#bdabc6")],
	[Vector2(1400,886),Vector2(25.,14.),.61,14,2,"CASA DEL TRAMONTO",Color("#d3b495")],
	[Vector2(1518,897),Vector2(26.,15.),.41,12,4,"PALAZZO PESCATORI",Color("#aac1b9")],
	[Vector2(1546,946),Vector2(26.,14.),.31,9,3,"VIA DEI TESSUTI",Color("#cbb5a0")],
	[Vector2(1164,894),Vector2(23.,14.),.13,11,0,"TORRE DEL VETRO",Color("#bbcad2")],
	[Vector2(1148,940),Vector2(22.,14.),.35,8,2,"CASA CONCHIGLIA",Color("#dec2ae")],
	[Vector2(1534,1096),Vector2(23.,13.),.41,8,1,"CORTI SALMASTRE",Color("#a5c4ba")],
	[Vector2(1181,1081),Vector2(22.,14.),.41,10,0,"CASA DELLA GINESTRA",Color("#d6bf98")],
	# West landward gaps identified by roof, street reservation and terrain
	# survey. Articulated perimeter blocks stay at walking scale next to the
	# coast; intersections and the park shoulder remain open.
	[Vector2(1017,1123),Vector2(41.,20.),.30,7,0,"PORTICI DELLA DARSENA",Color("#dec2ab")],
	[Vector2(1062,952),Vector2(30.,18.),.43,12,2,"TORRE DEL PONENTE",Color("#a6c4ce")],
	[Vector2(1107,1006),Vector2(39.,20.),.22,10,3,"CORTI DELLE ARANCE",Color("#dbb8a2")],
	[Vector2(1197,1141),Vector2(31.,16.),.60,6,0,"GALLERIA DEL MERCATO",Color("#cbb7a7")],
	[Vector2(1233,1024),Vector2(26.,15.),.30,12,1,"HOTEL DEI PINI",Color("#c6d0bb")],
	[Vector2(1107,934),Vector2(30.,17.),.41,14,2,"TORRE DELLA SCIA",Color("#aabec8")],
	[Vector2(1071,835),Vector2(36.,19.),.31,9,4,"MERCATO DI PONENTE",Color("#ddc499")],
	[Vector2(1134,1177),Vector2(26.,17.),.42,5,0,"CAFFÈ DEL PORTICO",Color("#d1a7a5")],
	[Vector2(1026,1069),Vector2(36.,18.),.20,7,3,"CASE DEL FORNAIO",Color("#b1c1af")],
	[Vector2(1224,844),Vector2(31.,17.),.42,11,1,"CASA DELLA LANTERNA",Color("#d0b4b1")],
	[Vector2(1170,862),Vector2(26.,16.),.37,8,2,"GALLERIA DELLE OLIVE",Color("#bfbdc6")],
	[Vector2(1269,952),Vector2(25.,14.),.30,11,4,"FARO DELLE CORTI",Color("#afc3b9")],
	[Vector2(1152,1114),Vector2(31.,16.),.21,6,0,"VECCHIA LOCANDA",Color("#dfc3a6")],
	[Vector2(1269,1132),Vector2(34.,18.),.39,7,1,"HOTEL DEL TRAMONTO",Color("#c7b9a2")],
	[Vector2(1134,1069),Vector2(24.,14.),.24,10,3,"CORTI DEI GABBIANI",Color("#c4aec2")],
	[Vector2(1062,1141),Vector2(28.,15.),.30,6,4,"MERCATO DELLE CERAMICHE",Color("#d7ad9c")],
	[Vector2(1053,1024),Vector2(27.,15.),.58,9,2,"CASA DEL PRETE",Color("#c7c9ad")],
	[Vector2(1008,997),Vector2(24.,15.),.39,12,0,"TORRE DELLA SIRENA",Color("#b6c4cb")],
	[Vector2(1224,1096),Vector2(25.,14.),.42,7,3,"LIMONI AL PORTICO",Color("#d8c49c")],
	[Vector2(1188,1051),Vector2(23.,14.),.18,7,4,"CASA DEL FERRO",Color("#afbeb7")],
]
const PUBLIC82 := [
	[Vector2(1250.,1083.),Vector2(42.,21.),-.38],[Vector2(1306.,1068.),Vector2(47.,26.),-.41],
	[Vector2(1357.,1052.),Vector2(41.,23.),-.38],[Vector2(1401.,1033.),Vector2(44.,26.),-.31],
	[Vector2(1445.,1027.),Vector2(42.,22.),-.20],[Vector2(1478.,1016.),Vector2(45.,26.),-.20],
	[Vector2(1516.,1012.),Vector2(35.,21.),-.22],
	[Vector2(1339.,1100.),Vector2(40.,23.),-.24],[Vector2(1380.,1124.),Vector2(38.,22.),-.32],
	[Vector2(1431.,1104.),Vector2(36.,20.),-.39],
	[Vector2(1009.,1131.),Vector2(44.,24.),-.02],
	[Vector2(1096.,1016.),Vector2(42.,22.),-.20],
	[Vector2(1031.,1079.),Vector2(35.,23.),-.21],
	[Vector2(1206.,1139.),Vector2(35.,22.),-.06],
]
var courtyards82:=0.
var canopy82:=0
var joins82:Array[PackedVector3Array]=[]
var joined_metres82:=0.
var refit82:=0

static func rebuild_original_harbor(terrain:Node3D,mobile:bool) -> void:
	var bank:=terrain.get_node_or_null("MarinaArtEdge") as Node3D
	if not bank:return
	var rows:Array=bank.get_meta("harbor_refit_specs82",[])
	var stats:Array[Dictionary]=[]
	for i in rows.size():
		var design:Array=rows[i]
		var point:Vector2=design[0]
		var dim:Vector2=design[1]
		var heading:float=design[2]
		var floors:int=design[3]
		var style:int=design[4]
		var hall:=new()
		bank.add_child(hall)
		hall.setup_mats()
		hall.global_position=terrain.to_global(terrain.at(point))
		hall.begin("MarinaRefit82_%02d" % i,mobile)
		hall.curved_or_atelier82(dim,heading,floors,style if i%2==0 else 1,design[5],design[6],i)
		if i%2==1:
			hall.roof_lantern82(dim,heading,floors)
		hall.finish()
		var base:Vector3=terrain.at(point)
		var light_at:=base+Vector3(0,0,dim.y*.50+1.3).rotated(Vector3.UP,heading)+Vector3.UP*2.7
		terrain.day_night_lamp_points.append(light_at)
		stats.append({"position":point,"size":dim,"yaw":heading,"floors":floors,"name":design[5],"volumes":hall.forms81})
	bank.set_meta("harbor_refitted82",stats)
	print("BASIN82 original harbor refits=",stats)

func roof_lantern82(dim:Vector2,yaw:float,floors:int)->void:
	var height:=4.25+float(floors-1)*2.65
	var t:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	var stone:=Color("#e6d3b1")
	var coast:=Color("#658d9d")
	var dims:=Vector2(4.8,3.8)
	var p:=t*Vector3(0.,height+1.18,-dim.y*.14)
	box(p,Vector3(dims.x,2.38,dims.y),coast,yaw,true,95.)
	box(p+Vector3.UP*1.22,Vector3(dims.x+.42,.21,dims.y+.38),stone,yaw,true,95.)
	for side:float in [-1.,1.]:
		for w:float in [-1.57,0.,1.57]:
			var frame:=t*Vector3(w,height+1.18,-dim.y*.14+side*(dims.y*.5+.055))
			box(frame,Vector3(.12,2.25,.12),stone,yaw,false,95.)

static func rebuild_inland(terrain:Node3D,mobile:bool) -> void:
	var inland:=terrain.get_node_or_null("MarinaInland") as Node3D
	if not inland:return
	var rows:Array=inland.get_meta("inland_refit_specs82",[])
	var stats:Array[Dictionary]=[]
	var lofts := [8,11,7,9,13,10]
	var profiles := [2,0,4,0,1,3]
	for i in rows.size():
		var design:Array=rows[i]
		var point:Vector2=design[0]
		var dim:Vector2=design[1]
		var heading:float=design[2]
		var floors:=maxi(design[3],lofts[i % lofts.size()])
		var style:int=profiles[i % profiles.size()]
		var hall:=new()
		inland.add_child(hall)
		hall.setup_mats()
		hall.global_position=terrain.to_global(terrain.at(point))
		hall.begin("LandwardRefit82_%02d" % i,mobile)
		hall.curved_or_atelier82(dim,heading,floors,style,design[5],design[6],i)
		hall.finish()
		var base:Vector3=terrain.at(point)
		var light_at:=base+Vector3(0,0,dim.y*.50+1.24).rotated(Vector3.UP,heading)+Vector3.UP*2.7
		terrain.day_night_lamp_points.append(light_at)
		stats.append({"position":point,"size":dim,"yaw":heading,"floors":floors,"name":design[5],"volumes":hall.forms81,"shops":hall.shops81})
	inland.set_meta("inland_refitted82",stats)
	print("BASIN82 landward refits=",stats)

static func install_basin(terrain:Node3D,mobile:bool) -> void:
	var work:=new()
	work.name="MarinaBasin82"
	work.land=terrain
	work.plan_bounds=BASIN82
	terrain.add_child(work)
	await work.assemble_basin82(mobile)

func assemble_basin82(mobile:bool) -> void:
	await land.world_slice()
	setup_mats()
	for route:PackedVector2Array in land.walking_routes:
		for q:Vector2 in route:
			if plan_bounds.grow(21).has_point(q):
				old_paths.append(route)
				break
	collect_solids(land)
	mesh77=batch_stream()
	lido_avenue_sidewalk81()
	var stock:=land.get_node_or_null("MarinaArtEdge")
	if stock:refit82=stock.get_meta("harbor_refitted82",[]).size()
	var inland:=land.get_node_or_null("MarinaInland")
	var remade:Array=inland.get_meta("inland_refitted82",[]) if inland else []
	refit82+=remade.size()
	for i in BASIN_ROWS82.size():
		await land.world_slice()
		var design:Array=BASIN_ROWS82[i].duplicate()
		var q:=fit_basin82(design)
		if not q.is_finite(): continue
		attach_hall82(design,q,i,mobile)
	await configure_paths()
	for i in parcels77.size():
		await land.world_slice()
		build_forecourt(parcels77[i],i)
	public_rooms82(mobile)
	link_basins82(mobile)
	if paving77>0:
		var mat:=ShaderMaterial.new()
		mat.shader=WEST_STONE74
		mat.set_shader_parameter("finish_detail",QUAY)
		node_mesh(mesh77,"Terraces, passages and precincts across the Marina",mat)
	land.flush()
	set_meta("marina_basin82",{"plots":parcels77,"paths":links77,"metres":paths77,"tiles":paving77,"court_area":courtyards82,
		"volumes":forms81,"shops":shops81,"landscape":planted81,"joins":joins82,"joined_metres":joined_metres82,
		"arterial_walk":road_walk_metres81,"canopies":canopy82,"refit":refit82})
	print("BASIN82 plots=",parcels77," paths=",links77.size()," metres=",paths77," tiles=",paving77,
		" court_area=",courtyards82," volumes=",forms81," frontage=",shops81," arcs=",canopy82,
		" joins=",joins82.size()," join_metres=",joined_metres82," arterial_walk=",road_walk_metres81," refit=",refit82)

# The original square-slab collector only recognized box and cylinder
# shapes. Rounded building shells are convex, and must participate equally
# in sidewalk clipping, lot fit and pedestrian pathfinding.
func collect_solids(n:Node)->void:
	if n is CollisionShape3D and not n.disabled and n.shape is ConvexPolygonShape3D:
		var q:Vector3=land.to_local(n.global_position)
		var center:=Vector2(q.x,q.z)
		if plan_bounds.grow(22.).has_point(center):
			var points:=PackedVector2Array()
			var low:=INF
			var high:=-INF
			for c:Vector3 in n.shape.points:
				var p:Vector3=land.to_local(n.to_global(c))
				points.append(Vector2(p.x,p.z))
				low=minf(low,p.y)
				high=maxf(high,p.y)
			if low<float(land.ground(center))+2.15 and high-low>.56:
				var hull:=Geometry2D.convex_hull(points)
				if hull.size()>=4:
					hull.resize(hull.size()-1)
					var bounds:=Rect2(hull[0],Vector2.ZERO)
					for p in hull:bounds=bounds.expand(p)
					if bounds.size.x>.28 and bounds.size.y>.28:
						solid_quads74.append(hull)
						obstacles.append(bounds)
	super.collect_solids(n)

# Smaller, individually proportioned plots fit between real streets and existing
# building bounds. They are never planted on roads, reserved parcels or trails.
func fit_basin82(design:Array)->Vector2:
	var desired:Vector2=design[0]
	var dim:Vector2=design[1]
	for radius:float in [0.,6.,11.,17.,24.,32.,41.,51.,63.,77.]:
		for i in (1 if radius==0. else 20):
			var q:=desired+Vector2.from_angle(float(i)*TAU/20.+.17)*radius
			if not plan_bounds.has_point(q) or land.point_reserved(q,.22) or land.is_road_lane(q,.9):continue
			var ground:float=land.ground(q)
			if ground<.92 or ground>18.:continue
			var curb:=nearest_walk(q)
			if not curb.is_finite() or curb.distance_squared_to(q)>3800. or curb.distance_squared_to(q)<42.:continue
			var toward:=q.direction_to(curb)
			var angle:=atan2(toward.x,toward.y)
			for factor:float in [1.,.72,.57]:
				var w:=maxf(14.4,dim.x*factor)
				var d:=maxf(8.9,dim.y*factor)
				for turn:float in [angle,angle-.34,angle+.34]:
					var bl:=outline74(q,Vector2(w,d),turn,1.52)
					var valid:=true
					for j in 4:
						for corner in [bl[j],bl[j].lerp(bl[(j+1)%4],.5)]:
							var p:Vector2=corner
							var h:float=land.ground(p)
							if not plan_bounds.has_point(p) or h<.87 or absf(h-ground)>.63 or land.point_reserved(p,.17) or land.is_road_lane(p,.69) or nearest_walk(p).distance_squared_to(p)<4.0:
								valid=false
								break
						if not valid:break
					if not valid:continue
					var bounds:=Rect2(bl[0],Vector2.ZERO)
					for point in bl:bounds=bounds.expand(point)
					for j in obstacles.size():
						if obstacles[j].grow(.20).intersects(bounds) and not Geometry2D.intersect_polygons(solid_quads74[j],bl).is_empty():
							valid=false
							break
					if valid:
						design[1]=Vector2(w,d)
						design[2]=turn
						return q
	return Vector2.INF

func attach_hall82(design:Array,center:Vector2,i:int,mobile:bool) -> void:
	var dim:Vector2=design[1]
	var yaw:float=design[2]
	var outline:=outline74(center,dim,yaw,1.10)
	var b:=Rect2(outline[0],Vector2.ZERO)
	for point in outline:b=b.expand(point)
	solid_quads74.append(outline)
	obstacles.append(b)
	var hall:=new()
	add_child(hall)
	hall.setup_mats()
	hall.global_position=land.to_global(land.at(center))
	hall.begin("Bacino | "+str(design[5]),mobile)
	hall.curved_or_atelier82(dim,yaw,design[3],design[4],design[5],design[6],i)
	hall.finish()
	forms81+=hall.forms81
	shops81+=hall.shops81
	land.reserved_lots.append(b)
	parcels77.append({"location":center,"size":dim,"yaw":yaw,"floors":design[3],"name":design[5]})
	land.record(design[5],&"edificio",land.at(center))
	if i%2==0:
		var face:=Vector3(0,0,dim.y*.5+1.24).rotated(Vector3.UP,yaw)
		land.day_night_lamp_points.append(land.at(center)+face+Vector3.UP*3.27)

func curved_or_atelier82(dim:Vector2,yaw:float,floors:int,kind:int,caption:String,tone:Color,seed:int) -> void:
	if kind in [0,1,2]:
		build_lido_profile(dim,yaw,floors,kind,caption,tone,seed)
	else:
		glazing=batch_stream()
		glass_mat.set_shader_parameter("glass",Color("#5d9bb5").lerp(tone,.14))
		glass_mat.set_shader_parameter("warm",Color("#ffce88"))
		mass79(dim,yaw,floors,kind,caption,tone)
		forms81+=volumes79
		shops81+=dress_count79
		node_mesh(glazing,"Stepped office glazing",glass_mat)
		for key in surface_batches:
			var layer:Dictionary=surface_batches[key]
			node_mesh(layer.stream,layer.label,layer.material)

func public_rooms82(mobile:bool) -> void:
	for i in PUBLIC82.size():
		var row:Array=PUBLIC82[i]
		var q:Vector2=row[0]
		var dim:Vector2=row[1]
		var turn:float=row[2]
		var t:=Transform2D(turn,q)
		var count:=Vector2i((dim/1.76).ceil())
		var unit:=dim/Vector2(count)
		var success:=0
		for j in count.x:
			for k in count.y:
				var p:Vector2=-dim*.50+Vector2(j,k)*unit
				var center:=t*(p+unit*.50)
				if not clear_path77(center,.39) or land.ground(center)<.87:continue
				var mask:=((p+unit*.5)/(dim*.5)).abs()
				if mask.length_squared()>1.85:continue
				var verts:=PackedVector2Array([t*p,t*(p+Vector2(unit.x,0)),t*(p+unit),t*(p+Vector2(0,unit.y))])
				var tint:=Color("#e2cab1").lerp(Color("#9fb3ab"),float(posmod(i+3*j+2*k,9))*.035)
				if j in [1,count.x-2] or k in [1,count.y-2]:tint=tint.lerp(Color("#947b72"),.37)
				if not tile_path(verts,tint,Vector2.INF,.164):continue
				success+=1
				courtyards82+=unit.x*unit.y
				if j%4==0 and k%3==0 and is_instance_valid(land.detail_dressing):
					land.detail_dressing.record_quad(land.at(verts[0])+Vector3.UP*.163,land.at(verts[1])+Vector3.UP*.163,
						land.at(verts[3])+Vector3.UP*.163,land.at(verts[2])+Vector3.UP*.163,1)
		if success>45:
			for arm in [-1,1]:
				var p:=t*Vector2(dim.x*.35*float(arm),dim.y*.39)
				if not clear_path77(p,2.1) or land.point_reserved(p,.65):continue
				var foot:Vector3=land.at(p)+Vector3.UP*.16
				land.flower_box(foot,Vector2(3.43,1.56),-turn)
				if i%3 in [0,1] and arm>0:land.palm(foot+Vector3.UP*.37,1.07 if mobile else 1.24)
				else:land.bench(foot+Vector3(0,0,1.45),-turn)
				if arm>0:land.lamp(foot+Vector3(1.43,0,.98),-turn)
				planted81+=1
	for i in 6:
		var q:Vector2=[Vector2(1270,1078),Vector2(1318,1051),Vector2(1361,1040),
			Vector2(1403,1023),Vector2(1441,1067),Vector2(1485,1047)][i]
		shelter82(q,i)

func shelter82(from:Vector2,seed:int)->void:
	var chosen:=Vector2.INF
	var angle:=0.
	for radius:float in [0.,4.7,7.5,11.8,16.,21.]:
		for i in (1 if radius==0. else 14):
			var q:=from+Vector2.from_angle(float(i)*TAU/14.+.20)*radius
			var target:=nearest_walk(q)
			if not target.is_finite() or q.distance_to(target)<3.15 or q.distance_to(target)>20.:continue
			var turn:=q.direction_to(target).orthogonal().angle()
			var frame:=Transform2D(turn,q)
			var clear:=true
			for c:Vector2 in [Vector2.ZERO,Vector2(-6.3,-1.62),Vector2(-6.3,1.62),Vector2(6.3,-1.62),Vector2(6.3,1.62)]:
				if not clear_path77(frame*c,.54) or land.point_reserved(frame*c,.28):
					clear=false
					break
			if not clear:continue
			chosen=q
			angle=-turn
			break
		if chosen.is_finite():break
	if not chosen.is_finite():return
	var p:Vector3=land.at(chosen)+Vector3.UP*.16
	var t:=Transform3D(Basis(Vector3.UP,angle),p)
	var cream:=Color("#e0cbb3")
	var frame_tint:Color=[Color("#597f82"),Color("#c08a7b"),Color("#687e89")][seed%3]
	for arm in [-1.,1.]:
		for w in [-5.64,-1.88,1.88,5.64]:
			var u:=t*Vector3(float(w),0,float(arm)*1.36)
			var f:Vector3=land.at(Vector2(u.x,u.z))+Vector3.UP*.11
			land.box(f+Vector3.UP*1.52,Vector3(.21,3.04,.21),cream,false,angle)
	land.box(t*Vector3(0,3.16,0),Vector3(11.9,.26,3.11),cream,false,angle)
	for i in 16:
		var dx:float=(float(i)-7.5)*.72
		land.box(t*Vector3(dx,3.28,0),Vector3(.49,.12,3.29),frame_tint.lerp(cream,.32*float(i%2)),false,angle)
	for k in [-1,1]:
		var place:=t*Vector3(3.18*float(k),.01,.36)
		land.bench(place,angle)
		land.day_night_lamp_points.append(t*Vector3(2.77*float(k),2.82,-.26))
	canopy82+=1

func link_basins82(mobile:bool) -> void:
	var anchors:=[nearest_walk(Vector2(1241,1060)),Vector2(1268,1054),Vector2(1310,1051),Vector2(1352,1038),
		Vector2(1398,1025),Vector2(1433,1032),Vector2(1470,1045),nearest_walk(Vector2(1502,1040))]
	var raw:=PackedVector2Array()
	for i in range(1,anchors.size()):
		var first:Vector2=anchors[i-1]
		var last:Vector2=anchors[i]
		if not first.is_finite() or not last.is_finite():continue
		var cell_a:=green_cell79(first,8)
		var cell_b:=green_cell79(last,8)
		var path:=PackedVector2Array()
		if cell_a.x>=0 and cell_b.x>=0:path=graph.get_point_path(cell_a,cell_b)
		if path.size()<2:
			if raw.size()>=4:grade_join82(raw,mobile)
			raw=PackedVector2Array()
			continue
		for point in path:
			if raw.is_empty() or point.distance_squared_to(raw[-1])>.10:raw.append(point)
	if raw.size()>=4:grade_join82(raw,mobile)

func grade_join82(points:PackedVector2Array,mobile:bool)->void:
	var colors:=[Color("#d8c3a9"),Color("#aa9e91"),Color("#c1bba4")]
	var route:=PackedVector3Array()
	var metres:=0.
	var painted:=0.
	for i in points.size():
		var q:=points[i]
		if not clear_path77(q,.44):return
		if i>0 and absf(land.ground(q)-land.ground(points[i-1]))>.52:return
		route.append(land.at(q)+Vector3.UP*.154)
	for i in range(1,points.size()):
		var a:=points[i-1]
		var b:=points[i]
		var forward:=a.direction_to(b)
		var span:=a.distance_to(b)
		var width:=3.58 if i%18>4 and i%18<15 else 2.80
		var side:=forward.orthogonal()
		var done:=false
		for band in [-1,0,1]:
			var at:=side*(float(band)*width*.36)
			var u:=at-side*width*.175
			var v:=at+side*width*.175
			var quad:=PackedVector2Array([a+u,b+u,b+v,a+v])
			if tile_path(quad,colors[0] if band==0 else colors[1+(i%2)],Vector2.INF,.154) and band==0:
				done=true
				if i%3==1 and is_instance_valid(land.detail_dressing):
					land.detail_dressing.record_quad(land.at(quad[0])+Vector3.UP*.153,land.at(quad[3])+Vector3.UP*.153,
						land.at(quad[1])+Vector3.UP*.153,land.at(quad[2])+Vector3.UP*.153,1)
		metres+=span
		if done:painted+=span
	if painted<metres*.92:return
	joins82.append(route)
	joined_metres82+=painted
	land.walking_routes.append(points)
	land.map_features.append({"kind":"paths","points":points,"width":3.45})
