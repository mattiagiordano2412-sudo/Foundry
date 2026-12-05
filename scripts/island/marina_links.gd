extends "res://scripts/graphics/district_atelier.gd"
## Playable town-to-water sequence in the unified island. The regional roads
## remain intact: surface-only crossings and colliders only for real objects.
const INNER := [
	Vector2(1219,913),Vector2(1216,925),Vector2(1225,937),Vector2(1235,943),Vector2(1240,947),
	Vector2(1239,968),Vector2(1240,977),Vector2(1239,997),Vector2(1243,1025),Vector2(1250,1032),Vector2(1257.6,1038),Vector2(1257.6,1057),
	Vector2(1254,1079),Vector2(1257,1085),Vector2(1261,1086),Vector2(1274,1104),Vector2(1282,1118),
	Vector2(1302,1147),Vector2(1330,1164),Vector2(1358,1175),Vector2(1385,1170),
]
const GARDEN := [
	Vector2(1282,1118),Vector2(1297,1114),Vector2(1310,1117),Vector2(1321,1127),
	Vector2(1331,1135),Vector2(1335,1151),Vector2(1343,1164),Vector2(1358,1175),
]
const QUAYS := [
	Vector2(1302,1147),Vector2(1290,1144),Vector2(1275,1140),Vector2(1252,1141),Vector2(1231,1140),
	Vector2(1210,1145),Vector2(1189,1147),Vector2(1175.844,1150.466),
]
const MARKETSTONE := Color("#c2a789")
const QUAYSTONE := Color("#a2afb0")
const REEDSTONE := Color("#a9a674")
const AQUA := Color("#5b8286")
const TILE_ROOF := Color("#9e624b")
const LOTS := [
	[Vector2(1201,920),Vector2(10,9),1.37,2,"CASA DEI NAVIGANTI",Color("#cfb995"),0],
	[Vector2(1252,1019),Vector2(10,8),-1.42,1,"VETRAIO",Color("#a8b8b2"),1],
	[Vector2(1258,1127),Vector2(14,15),1.53,2,"UFFICIO DELLE VELE",Color("#c7927a"),0],
	[Vector2(1287,1190),Vector2(13,11),.92,1,"OFFICINA MARINA",Color("#8b9b9d"),2],
	[Vector2(1214,1187),Vector2(20,10),2.64,1,"MAGAZZINO DEL SALE",Color("#c0ab91"),2],
	[Vector2(1318,1172),Vector2(22,12),2.78,1,"CASA DELLE RETI",Color("#a1aca4"),2],
	[Vector2(1295,1171),Vector2(13,11),2.65,2,"BANCHINA VECCHIA",Color("#d4b997"),0],
	[Vector2(1385,1139),Vector2(17,11),-.43,2,"OSTERIA DELLA RIVA",Color("#cb9880"),0],
	[Vector2(1339,1187),Vector2(15,10),2.87,1,"RIMESSA DEL MOLO",Color("#a9ac9b"),2],
	[Vector2(1370,1182),Vector2(12,9),-2.95,1,"BIGLIETTI / GITE",Color("#9eb6b4"),1],
	[Vector2(1290,1100),Vector2(12,9),.80,2,"POSTA DEL QUARTIERE",Color("#caba9c"),0],
	[Vector2(1324,1110),Vector2(12,8),.05,1,"RIPARAZIONI E VELE",Color("#a1afab"),2],
]
var land: Node3D
var walks: Array[PackedVector2Array] = []
var road_markers: Array[Vector2] = []
var installed_lots: Array[Vector2] = []

static func install(region: Node3D,mobile: bool) -> void:
	var layout := new()
	region.add_child(layout)
	layout.name="ConnectedMarina"
	layout.land=region
	layout.construct(mobile)

func construct(mobile: bool) -> void:
	var main := resample(INNER)
	var loop := resample(GARDEN)
	var coast := resample(QUAYS)
	walks.assign([main,loop,coast])
	lay(main,4.0,0,mobile)
	lay(loop,3.2,1,mobile)
	lay(coast,4.8,2,mobile)
	for route in walks:
		land.walking_routes.append(route)
	for spec in LOTS:
		var q:Vector2=spec[0]
		var dim:Vector2=spec[1]
		var yaw:float=spec[2]
		if not lot_clear(q,dim+Vector2.ONE*1.35,yaw) or touches_volley(q,dim,yaw):
			continue
		var cell := sector(q,"MarinaParcel_%02d" % installed_lots.size(),mobile)
		cell.frontage(dim,yaw,int(spec[3]),spec[4],spec[5],int(spec[6]))
		cell.finish()
		installed_lots.append(q)
	for room in [
		[Vector2(1215,909),Vector2(22,19),.14,MARKETSTONE,0],
		[Vector2(1244,1035),Vector2(20,18),.32,MARKETSTONE,1],
		[Vector2(1309,1151.25),Vector2(28,18),1.09,QUAYSTONE,2],
		[Vector2(1331,1135),Vector2(26,21),-.22,REEDSTONE,3],
		[Vector2(1358,1175),Vector2(24,18),.15,QUAYSTONE,4],
	]:
		room_floor(room[0],room[1],room[2],room[3],room[4],mobile)
	var hall := sector(Vector2(1309,1151.25),"Marina_MercatoCoperto",mobile)
	hall.market_hall(atan2(28.0,17.0))
	hall.finish()
	land.day_night_lamp_points.append(land.to_local(hall.to_global(Vector3(0,3.35,0))))
	var garden := sector(Vector2(1331,1135),"Marina_GiardinoDellaDarsena",mobile)
	garden.grove(Vector2(1331,1135),mobile)
	garden.finish()
	var shore := sector(Vector2(1374,1172),"Marina_TerrazzaDelleBarche",mobile)
	shore.shore_edge()
	shore.finish()
	for planting in [
		[Vector2(1289,1128),Vector2(13,5),.64,0], [Vector2(1314,1136),Vector2(13,5),.64,1],
		[Vector2(1310,1166),Vector2(17,5),.32,2], [Vector2(1344,1185),Vector2(15,4),.15,3],
		[Vector2(1224,1149),Vector2(13,4),.24,4], [Vector2(1362,1162),Vector2(13,4),.12,5],
	]:
		var bed := sector(planting[0],"MarinaPlantBed_%d" % int(planting[3]),mobile)
		bed.square_bed(planting[0],planting[1],planting[2],int(planting[3]))
		bed.finish()
	var activities := sector(Vector2(1309,1151.25),"County_Marina_PercorsiAbitanti_District_Atelier",mobile)
	activities.people_route(2,"Mercato delle Reti",activities.local_at(Vector2(1304,1148)),activities.local_at(Vector2(1314,1154)),.84,[1,2],[2,5,7,8],4)
	activities.people_route(2,"Giardino della Darsena",activities.local_at(Vector2(1322,1127)),activities.local_at(Vector2(1333,1140)),.87,[1,2,3],[2,5,7,8,9],4)
	activities.people_route(2,"Terrazza delle Barche",activities.local_at(Vector2(1350,1169)),activities.local_at(Vector2(1375,1172)),.94,[1,2,3],[2,5,7,8,9],4)
	activities.finish()
	for marker in [["Mercato delle Reti",Vector2(1309,1151.25)],["Giardino della Darsena",Vector2(1331,1135)],["Terrazza delle Barche",Vector2(1374,1172)]]:
		land.record(marker[0],&"struttura",land.at(marker[1]))
	land.flush()
	set_meta("walks",walks)
	set_meta("marked_crossings",road_markers)
	set_meta("marina_lots",installed_lots)

func resample(points: Array) -> PackedVector2Array:
	var result := PackedVector2Array([points[0]])
	for i in range(1,points.size()):
		var first:Vector2=points[i-1]
		var last:Vector2=points[i]
		var steps:=ceili(first.distance_to(last)/1.15)
		for j in range(1,steps+1):
			result.append(first.lerp(last,float(j)/steps))
	return result

func sector(q:Vector2,tag:String,mobile:bool) -> Node3D:
	var cell := new()
	add_child(cell)
	cell.land=land
	cell.global_position=land.to_global(land.at(q))
	cell.begin(tag,mobile)
	return cell

func local_at(q:Vector2,lift:=0.0) -> Vector3:
	return to_local(land.to_global(land.at(q)))+Vector3.UP*lift

func distance_from_walk(q:Vector2) -> float:
	var best := INF
	for route in walks:
		for i in range(1,route.size()):
			best=minf(best,q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q,route[i-1],route[i])))
	return sqrt(best)

func lot_clear(q:Vector2,dim:Vector2,yaw:float) -> bool:
	var turning:=Transform2D(-yaw,q)
	var floor_value:float=land.ground(q)
	for x in [-.5,-.25,0.,.25,.5]:
		for z in [-.5,-.25,0.,.25,.5]:
			var p:=turning*Vector2(dim.x*x,dim.y*z)
			if land.is_road_lane(p,1.05) or land.point_reserved(p,.05) or distance_from_walk(p)<3.05:
				return false
			if land.ground(p)<-.34 or absf(land.ground(p)-floor_value)>.46:
				return false
	return true

func distance_on_main(p:Vector2) -> float:
	var best := INF
	var line:=walks[0]
	for i in range(1,line.size()):
		best=minf(best,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,line[i-1],line[i])))
	return sqrt(best)

func in_volley(p:Vector2) -> bool:
	var relative:=(p-Vector2(1253,1164)).rotated(.20)
	return absf(relative.x)<29.9 and absf(relative.y)<15.2

func touches_volley(q:Vector2,dim:Vector2,yaw:float) -> bool:
	for i in range(-2,3):
		for j in range(-2,3):
			if in_volley(q+(dim*Vector2(i,j)*.25).rotated(-yaw)):
				return true
	return false

func lay(trace:PackedVector2Array,width:float,zone:int,mobile:bool) -> void:
	var finish_color: Color=[MARKETSTONE,REEDSTONE,QUAYSTONE][zone]
	var part:Node3D
	var crossing := false
	for i in range(1,trace.size()):
		var a:=trace[i-1]
		var b:=trace[i]
		var q:=a.lerp(b,.5)
		var heading:=a.direction_to(b)
		var n:=heading.orthogonal()
		var angle:=atan2(heading.x,heading.y)
		if not is_instance_valid(part) or i%28==0:
			if is_instance_valid(part): part.finish()
			part=sector(q,"MarinaWalk_%d_%03d" % [zone,i],mobile)
		var left:=q+n*width*.5
		var right:=q-n*width*.5
		var in_lane:bool=land.is_road_lane(q,.40) or land.is_road_lane(left,.06) or land.is_road_lane(right,.06)
		if in_lane:
			if not crossing:
				road_markers.append(q)
			part.plate("Road zebra paint",part.local_at(q,.147),Vector2(width,.39),Color("#d8d1b3"),angle)
			crossing=true
			continue
		crossing=false
		var skin:=finish_color.lerp(AQUA,float(posmod(i*13,9))*.037)
		if zone>0 and (distance_on_main(q)<width*.78):
			continue
		part.plate("Marina pedestrian paving",part.local_at(q,.193),Vector2(width,a.distance_to(b)+.14),skin,angle)
		for s in [-1,1]:
			var edge:=q+n*float(s)*(width*.50-.14)
			part.plate("Stone edging",part.local_at(edge,.198),Vector2(.24,a.distance_to(b)+.18),finish_color.darkened(.29),angle)
		if is_instance_valid(land.detail_dressing):
			land.detail_dressing.record_quad(land.to_global(land.at(a-n*width*.5))+Vector3.UP*.196,land.to_global(land.at(a+n*width*.5))+Vector3.UP*.196,
				land.to_global(land.at(b-n*width*.5))+Vector3.UP*.196,land.to_global(land.at(b+n*width*.5))+Vector3.UP*.196,1,3)
	if is_instance_valid(part): part.finish()

func room_floor(q:Vector2,dim:Vector2,yaw:float,tone:Color,index:int,mobile:bool) -> void:
	var cell := sector(q,"MarinaCourt_%d" % index,mobile)
	var t:=Transform2D(-yaw,q)
	for x in range(-floori(dim.x/3),floori(dim.x/3)+1):
		for z in range(-floori(dim.y/3),floori(dim.y/3)+1):
			var p:=t*Vector2(x*1.47,z*1.47)
			if land.is_road_lane(p,1.45) or land.ground(p)<-.40 or in_volley(p):
				continue
			# The axial path stays distinct through each square.
			var palette:=tone.lerp(AQUA,float(posmod(x*9+z*13+index,13))*.024)
			if distance_from_walk(p)>1.65:
				cell.plate("Courtyard bonded tiles",cell.local_at(p,.168),Vector2(1.465,1.465),palette,yaw)
	cell.finish()

func frontage(dim:Vector2,yaw:float,floors:int,copy:String,tone:Color,style:int) -> void:
	var t:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	var height:=3.42+float(floors-1)*2.77
	var wall:=t*Vector3(0,(height-.44)*.5,0)
	box(wall,Vector3(dim.x,height+.44,dim.y),tone,yaw,true,175)
	solid(wall,Vector3(dim.x,height+.44,dim.y),yaw)
	var roof:=TILE_ROOF if style==0 else (DARK.lightened(.10) if style==2 else AQUA.darkened(.21))
	box(t*Vector3(0,height+.118,0),Vector3(dim.x+.44,.28,dim.y+.59),roof,yaw)
	if style==2:
		var pitch:=.19
		for side in [-1,1]:
			var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.FORWARD,-pitch*float(side))
			make_cell("ShedSheathing",bevel,t*Vector3(dim.x*.25*side,height+.36,0),
				basis.scaled_local(Vector3(dim.x*.52,.18,dim.y+.68)),paint_batch(),true,155.0,roof)
		box(t*Vector3(0,height+.81,0),Vector3(.34,.16,dim.y+.70),roof,yaw)
	else:
		box(t*Vector3(-dim.x*.17,height+.37,-dim.y*.15),Vector3(dim.x*.38,.24,dim.y*.54),roof.lightened(.12),yaw)
	for face in 4:
		var angle:=yaw+face*PI*.5
		var width:=dim.x if face%2==0 else dim.y
		var depth:=dim.y if face%2==0 else dim.x
		var f:=Transform3D(Basis(Vector3.UP,angle),Vector3(0,0,depth*.5).rotated(Vector3.UP,angle))
		box(f*Vector3(0,.15,.035),Vector3(width+.06,.30,.15),tone.darkened(.29),angle)
		var bays:=maxi(2,roundi(width/2.52))
		for storey in floors:
			for i in bays:
				var xx:float=(float(i)+.5)*width/float(bays)-width*.5
				var entry:=face==0 and storey==0 and i==bays/2
				var yy:=1.19 if entry else 1.77+storey*2.77
				var trim:=Vector3(1.36,2.38,.13) if entry else Vector3(1.53,1.42,.15)
				box(f*Vector3(xx,yy,.078),trim,tone.lightened(.23),angle)
				box(f*Vector3(xx,yy,.15),trim-Vector3(.20,.20,.078),GLASS.lightened(.048 if storey==0 else 0.),angle)
				if not entry:
					box(f*Vector3(xx,yy-.77,.14),Vector3(1.75,.125,.23),tone.lightened(.20),angle)
					box(f*Vector3(xx,yy,.204),Vector3(.072,1.15,.053),tone.lightened(.21),angle)
				else:
					box(f*Vector3(xx,1.04,.205),Vector3(.085,.20,.068),BRASS_COLOR,angle)
					box(f*Vector3(xx,.075,.29),Vector3(1.61,.14,.53),tone.lightened(.12),angle)
		if face==0:
			box(f*Vector3(0,2.78,.53),Vector3(width*.79,.165,1.06),roof.lightened(.12),angle)
			box(f*Vector3(0,3.15,.058),Vector3(width*.79,.405,.154),DARK,angle)
			label(copy,f*Vector3(0,3.16,.145),.31,angle,WHITE)

const BRASS_COLOR:=Color("#ae916b")
func market_hall(yaw:float) -> void:
	var t:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	var nickel:=Color("#527178")
	for z in [-6.0,-2.0,2.0,6.0]:
		for x in [-4.3,4.3]:
			var foot:=t*Vector3(x,0,z)
			solid(foot+Vector3.UP*1.74,Vector3(.26,3.53,.32),yaw)
			box(foot+Vector3.UP*1.73,Vector3(.29,3.51,.34),nickel,yaw)
		box(t*Vector3(0,3.48,z),Vector3(8.99,.23,.33),nickel,yaw)
	for x in [-3.02,0.0,3.02]:
		box(t*Vector3(x,3.67+.34*(1.-absf(x)/3.03),0),Vector3(3.08,.22,14.05),TILE_ROOF.lightened(.14),yaw)
	for side in [-1,1]:
		var z:=float(side)*5.83
		box(t*Vector3(0,3.09,z),Vector3(4.50,.48,.15),DARK,yaw)
		label("MERCATO  DELLE  RETI",t*Vector3(0,3.09,z+float(side)*.09),.31,yaw+(PI if side<0 else 0.),CREAM)
		for j in 3:
			var counter:=t*Vector3(float(side)*3.29,.40,-3.3+3.16*j)
			box(counter,Vector3(1.41,.84,1.82),Color("#93795e"),yaw)
			solid(counter,Vector3(1.41,.9,1.82),yaw)
			box(counter+Vector3.UP*.45,Vector3(1.51,.13,1.93),QUAYSTONE,yaw)
			for k in 3:
				var p:=counter+t.basis*Vector3(.17*(k%2),.62,(k-1)*.52)
				box(p,Vector3(.64,.22,.46),[AQUA,CREAM,TILE_ROOF][j],yaw,false)

func grove(q:Vector2,mobile:bool) -> void:
	for offset in [Vector2(-9,-5),Vector2(-7,1),Vector2(-6,7),Vector2(-1,10),Vector2(5,-9),Vector2(11,-4),Vector2(11,3),Vector2(7,8)]:
		var p:Vector2=q+offset
		if get_parent().distance_from_walk(p)<3.6 or land.is_road_lane(p,2.0):
			continue
		var world_p:Vector3=land.at(p)
		land.broadleaf(world_p,1.67 if p.x<q.x else 1.28)
		var foot:=local_at(p,.033)
		var tone:=REEDSTONE.darkened(.19)
		plate("Garden raised soil",foot,Vector2(4.40,3.35),tone)
		for i in (3 if mobile else 6):
			var twig:=foot
			twig+=Vector3(cos(i*2.4)*1.59,0,sin(i*2.4)*1.22)
			prop("shore_leaf",twig,Vector3(.89,.59,.78),float(i)*1.7)
		var seat:=foot+Vector3(1.05,.26,.88)
		box(seat,Vector3(.81,.46,1.93),QUAYSTONE,0,false)
		solid(seat,Vector3(.81,.46,1.93))

func square_bed(q:Vector2,dim:Vector2,yaw:float,pattern:int) -> void:
	var local_to_land:=Transform2D(-yaw,q)
	var parent_node:=get_parent()
	for n in range(-4,5):
		var p:=local_to_land*Vector2(n*dim.x/9.,0)
		if parent_node.distance_from_walk(p)<4.4 or land.is_road_lane(p,1.8) or parent_node.in_volley(p):
			return
	var angle:=Basis(Vector3.UP,yaw)
	plate("Bounded planter soil",Vector3.UP*.021,dim,REEDSTONE.darkened(.24),yaw)
	for z in [-1,1]:
		var point:=angle*Vector3(0,.14,float(z)*(dim.y*.5-.08))
		box(point,Vector3(dim.x,.28,.18),QUAYSTONE,yaw,false)
	for x in [-1,1]:
		box(angle*Vector3(float(x)*(dim.x*.5-.08),.14,0),Vector3(.18,.28,dim.y),QUAYSTONE,yaw,false)
	for i in 3:
		var p:=local_to_land*Vector2((i-1)*dim.x*.29,0)
		if i==1 or pattern%2==0:
			land.broadleaf(land.at(p),1.35+.19*float(i%2))
		else:
			land.shrub(land.at(p),1.27)
	for j in (6 if low_power else 10):
		var p:=local_to_land*Vector2((float(j)/float(5 if low_power else 9)-.5)*dim.x*.89,dim.y*.23*(1 if j%2==0 else -1))
		prop(["flowers_gold","shore_leaf","flowers_pink","ground_body"][(j+pattern)%4],local_at(p),Vector3(.78,.32,.61),yaw)

func shore_edge() -> void:
	for i in 7:
		var p:=Vector2(1372+i*2.16,1161-i*.62)
		if get_parent().distance_from_walk(p)<3.1 or land.ground(p)<-.65:
			continue
		var foot:=local_at(p)
		box(foot+Vector3.UP*.43,Vector3(.16,.88,.18),AQUA)
		barrel(foot+Vector3.UP*.88,Vector3(.23,.075,.23),CREAM)
		solid(foot+Vector3.UP*.44,Vector3(.14,.88,.19))
		if i<6:
			var next:=p+Vector2(2.16,-.62)
			var mid:=local_at(p.lerp(next,.5),.60)
			rail(foot+Vector3.UP*.71,mid,.043,CREAM)
			rail(mid,local_at(next,.71),.043,CREAM)
