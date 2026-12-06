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
const MARKETSTONE := Color("#b8ae98")
const QUAYSTONE := Color("#a5bbb5")
const REEDSTONE := Color("#a9a674")
const AQUA := Color("#5b8286")
const TILE_ROOF := Color("#9e624b")
const LOTS := [
	[Vector2(1201,920),Vector2(10,9),1.37,2,"OCEAN HOUSE",Color("#cfb995"),0],
	[Vector2(1252,1019),Vector2(10,8),-1.42,4,"WAVE SERVICE",Color("#a8b8b2"),1],
	[Vector2(1258,1127),Vector2(14,15),1.53,5,"CORAL SURF",Color("#c7927a"),0],
	[Vector2(1287,1190),Vector2(13,11),.92,1,"DRY DOCK SERVICE",Color("#8b9b9d"),2],
	[Vector2(1214,1187),Vector2(20,10),2.64,1,"MAGAZZINO DEL SALE",Color("#c0ab91"),2],
	[Vector2(1318,1172),Vector2(22,12),2.78,4,"CASA DELLE RETI",Color("#a1aca4"),2],
	[Vector2(1295,1171),Vector2(13,11),2.65,8,"BAYSIDE APARTMENTS",Color("#d4b997"),0],
	[Vector2(1385,1139),Vector2(17,11),-.43,5,"TIDE RADIO CAFE",Color("#cb9880"),0],
	[Vector2(1339,1187),Vector2(15,10),2.87,1,"RIMESSA DEL MOLO",Color("#a9ac9b"),2],
	[Vector2(1370,1182),Vector2(12,9),-2.95,1,"BIGLIETTI / GITE",Color("#9eb6b4"),1],
	[Vector2(1290,1100),Vector2(12,9),.80,6,"PELAGO RECORDS",Color("#caba9c"),0],
	[Vector2(1324,1110),Vector2(12,8),.05,5,"BLUE LINE LAUNDRY",Color("#a1afab"),2],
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
		cell.marina_frontage(dim,yaw,int(spec[3]),spec[4],spec[5],int(spec[6]))
		cell.finish()
		installed_lots.append(q)
		if int(spec[3])>=4:
			land.record("Casa a gradoni sopra il lungomare",&"edificio",land.at(q))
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
	activities.people_route(2,"Mercato delle Reti",activities.local_at(Vector2(1304,1148)),activities.local_at(Vector2(1314,1154)),.84,[1,2,3],[2,5,7,8],4)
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

const NIGHT_GLASS := preload("res://assets/environment/art_marina/marina_afterhours.gdshader")
const CORAL := Color("#d28779")
const MINT := Color("#72b3a5")
const INK := Color("#233941")
const SHELL := Color("#e8d9bc")
const HONEY := Color("#ffd386")
const ICE := Color("#72e4de")
static var lamp_glass: ShaderMaterial

func luminous(p:Vector3, d:Vector3, yaw:float, tint:Color,range_end:=90.) -> void:
	if not lamp_glass:
		lamp_glass=ShaderMaterial.new()
		lamp_glass.shader=NIGHT_GLASS
	make_cell("OccupiedInterior",bevel,p,Basis(Vector3.UP,yaw).scaled_local(d),lamp_glass,false,range_end,tint)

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
func marina_frontage(dim:Vector2,yaw:float,floors:int,copy:String,tone:Color,style:int) -> void:
	var turn:=Basis(Vector3.UP,yaw)
	var t:=Transform3D(turn,Vector3.ZERO)
	var height:=3.42+float(mini(floors,2)-1)*2.77
	var wall:=t*Vector3(0,(height-.44)*.5,0)
	var compound:=posmod(roundi(land.to_local(global_position).x),3)
	var main_tone:Color=[SHELL if compound==0 else CORAL,MINT,SHELL.lerp(tone,.34)][style]
	var trim:Color=[INK,Color("#304c56"),CORAL if compound!=1 else MINT][style]
	box(wall,Vector3(dim.x,height+.44,dim.y),main_tone,yaw,true,175)
	solid(wall,Vector3(dim.x,height+.44,dim.y),yaw)
	# Longer flat rooflines and varied corner profiles read before the signs.
	box(t*Vector3(0,height+.14,0),Vector3(dim.x+.44,.32,dim.y+.52),trim,yaw)
	if style==0:
		box(t*Vector3(-dim.x*.16,height+.42,-dim.y*.17),Vector3(dim.x*.53,.37,dim.y*.52),SHELL,yaw)
		box(t*Vector3(-dim.x*.44,height+.46,0),Vector3(.32,.44,dim.y+.54),main_tone,yaw)
	elif style==1:
		box(t*Vector3(dim.x*.24,height+.38,0),Vector3(dim.x*.49,.27,dim.y+.17),MINT.lightened(.23),yaw)
	else:
		for i in 3:
			box(t*Vector3(dim.x*(i-1)*.28,height+.26,0),Vector3(.35,.25,dim.y+.27),trim,yaw)
	var region_center:Vector3=land.to_local(global_position)
	for face in 4:
		var angle:=yaw+face*PI*.5
		var width:=dim.x if face%2==0 else dim.y
		var depth:=dim.y if face%2==0 else dim.x
		var f:=Transform3D(Basis(Vector3.UP,angle),Vector3(0,0,depth*.5).rotated(Vector3.UP,angle))
		box(f*Vector3(0,.16,.045),Vector3(width+.06,.32,.16),INK,angle,false)
		var bays:=maxi(2,roundi(width/2.5))
		var pitch:=width/float(bays)
		# Street-floor apron follows grade. Do not pave live carriageways or the axial path.
		for i in ceili(width/1.05):
			var x:float=-width*.5+(float(i)+.5)*width/ceili(width/1.05)
			for j in 3:
				var p:=f*Vector3(x,0,.37+.65*j)
				var q:=Vector2(region_center.x+p.x,region_center.z+p.z)
				if land.is_road_lane(q,1.1) or get_parent().in_volley(q) or get_parent().distance_from_walk(q)<2.13:
					continue
				plate("Continuous concrete at facade",local_at(q,.055),Vector2(width/ceili(width/1.05)-.016,.641),SHELL.lerp(Color("#a9ac9f"),.28+.07*((i+j)%3)),angle)
		for i in bays:
			var x:float=(float(i)+.5)*pitch-width*.5
			var entry:=face==0 and i==bays/2
			var commercial:=face==0 or (face==1 and style!=2)
			var window_w:=pitch*(.84 if commercial else .59)
			if not commercial and style==2 and i%2==1:
				box(f*Vector3(x,1.38,.060),Vector3(window_w,1.72,.121),trim,angle,false)
				for k in 6:
					box(f*Vector3(x,.69+k*.255,.145),Vector3(window_w*.91,.070,.050),main_tone.darkened(.13),angle,false)
			else:
				var h:=2.30 if commercial else 1.23
				var y:=1.52 if commercial else 1.91
				box(f*Vector3(x,y,.069),Vector3(window_w,h,.14),trim,angle,false)
				if commercial:
					luminous(f*Vector3(x,y,.156),Vector3(window_w-.13,h-.16,.052),angle,HONEY if (i+face)%3!=1 else ICE)
				else:
					box(f*Vector3(x,y,.15),Vector3(window_w-.16,h-.18,.057),GLASS,angle,false)
				box(f*Vector3(x,y,.204),Vector3(.062,h,.050),trim,angle,false)
				if entry:
					box(f*Vector3(x+.14,1.16,.241),Vector3(.064,.27,.078),SHELL,angle,false)
			if floors>1:
				var upper_w:=pitch*(.79 if style==0 else .60)
				box(f*Vector3(x,4.52,.083),Vector3(upper_w,1.33,.16),trim,angle,false)
				if (i+face+compound)%4==0:
					luminous(f*Vector3(x,4.52,.179),Vector3(upper_w-.15,1.15,.064),angle,HONEY)
				else:
					box(f*Vector3(x,4.52,.167),Vector3(upper_w-.15,1.15,.077),GLASS,angle,false)
				if face==0 and style==0:
					box(f*Vector3(x,3.72,.35),Vector3(pitch-.07,.19,.74),SHELL,angle)
					box(f*Vector3(x,4.10,.66),Vector3(pitch-.12,.10,.079),trim,angle,false)
					for side in [-1,1]:
						box(f*Vector3(x+float(side)*pitch*.32,3.91,.66),Vector3(.056,.41,.069),trim,angle,false)
		if face==0:
			var awning:float=width*(.96 if style==0 else .79)
			box(f*Vector3(0,2.81,.50),Vector3(awning,.20,1.10),trim,angle)
			box(f*Vector3(0,2.83,1.05),Vector3(awning,.15,.118),MINT if style==0 else CORAL,angle,false)
			luminous(f*Vector3(0,2.69,.55),Vector3(awning*.94,.031,.10),angle,ICE if style==0 else HONEY)
			box(f*Vector3(0,3.16,.082),Vector3(width*.79,.39,.166),trim,angle,false)
			label(copy,f*Vector3(0,3.16,.179),.31,angle,SHELL)
			land.day_night_lamp_points.append(land.to_local(to_global(f*Vector3(0,2.68,.64))))

	if floors>2: upper_homes73(t,dim,height,floors-2,yaw,main_tone,trim,style)

func upper_homes73(t:Transform3D,footprint:Vector2,base:float,add_floors:int,yaw:float,tone:Color,trim:Color,style:int) -> void:
	var lower:=mini(add_floors,3)
	var above:=add_floors-lower
	for tier in 2:
		var storeys:=lower if tier==0 else above
		if storeys<1:continue
		var dims:=footprint*(Vector2(.82,.80) if tier==0 else Vector2(.64,.62))
		var inset:=Vector3(-.2*float(style),base+float(lower*tier)*2.77,-.50-.54*float(tier))
		var foundation:=t*inset
		var volume:=Vector3(dims.x,storeys*2.77,dims.y)
		var shell:=tone.lerp(Color("#f7dabb"),.24+float(tier)*.22)
		box(foundation+Vector3.UP*volume.y*.5,volume,shell,yaw,true,420.)
		box(foundation+Vector3.UP*(volume.y+.15),Vector3(dims.x+.73,.31,dims.y+.63),SHELL,yaw,true,420.)
		for face in 4:
			var angle:=yaw+PI*.5*face
			var width:=dims.x if face%2==0 else dims.y
			var depth:=dims.y if face%2==0 else dims.x
			var side:=Basis(Vector3.UP,angle)
			var frame:=Transform3D(side,foundation+side*Vector3(0,0,depth*.5))
			var slots:=maxi(2,roundi(width/2.39))
			var bay:=width/float(slots)
			for level in storeys:
				var y:=float(level)*2.77+1.49
				if face in [0,1] and (style!=2 or level%2==0):
					box(frame*Vector3(0,y-.96,.36),Vector3(width-.12,.155,.74),SHELL,angle,false,355.)
					box(frame*Vector3(0,y-.48,.67),Vector3(width-.21,.10,.060),trim,angle,false,270.)
				for i in slots:
					var x:=bay*(float(i)+.5)-width*.5
					var opening:=Vector3(bay*.74,1.66,.08)
					box(frame*Vector3(x,y,.035),opening,trim,angle,false,510.)
					var glass:=opening-Vector3(.15,.16,-.022)
					if (i+level+face+style)%3!=0:
						luminous(frame*Vector3(x,y,.088),glass,angle,HONEY if (i+level)%3!=1 else ICE,485.)
					else:
						box(frame*Vector3(x,y,.085),glass,GLASS.lightened(.10),angle,false,485.)

func market_hall(yaw:float) -> void:
	var t:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	for z in [-6.0,-2.0,2.0,6.0]:
		for x in [-4.3,4.3]:
			var foot:=t*Vector3(x,0,z)
			solid(foot+Vector3.UP*1.74,Vector3(.26,3.53,.32),yaw)
			box(foot+Vector3.UP*1.73,Vector3(.30,3.51,.34),INK,yaw)
		box(t*Vector3(0,3.48,z),Vector3(8.99,.23,.33),SHELL,yaw)
	box(t*Vector3(0,3.75,0),Vector3(9.47,.31,14.01),SHELL,yaw)
	box(t*Vector3(0,3.99,0),Vector3(8.40,.22,12.85),MINT,yaw)
	for side in [-1,1]:
		var f:=float(side)
		box(t*Vector3(f*4.74,3.72,0),Vector3(.15,.16,13.89),CORAL,yaw)
		luminous(t*Vector3(f*4.75,3.59,0),Vector3(.10,.032,13.68),yaw,ICE)
		box(t*Vector3(0,3.65,f*7.03),Vector3(9.40,.22,.11),MINT,yaw)
		box(t*Vector3(0,3.14,f*5.83),Vector3(5.18,.52,.15),INK,yaw)
		label("MARINA   SOCIAL",t*Vector3(0,3.14,f*5.94),.36,yaw+(PI if side<0 else 0.),SHELL)
		for j in 3:
			var z:float=-3.3+3.16*j
			var counter:=t*Vector3(f*3.29,.40,z)
			var accent:Color=[MINT,CORAL,Color("#d5a353")][j]
			box(counter,Vector3(1.41,.84,1.82),accent,yaw)
			solid(counter,Vector3(1.41,.9,1.82),yaw)
			box(counter+Vector3.UP*.45,Vector3(1.51,.13,1.93),SHELL,yaw)
			luminous(t*Vector3(f*2.58,.22,z),Vector3(.026,.07,1.42),yaw,HONEY)
			box(t*Vector3(f*3.32,2.48,z),Vector3(1.17,.27,1.68),INK,yaw,false)
			label(["JUICE","VINYL","TACOS"][j],t*Vector3(f*2.72,2.48,z),.18,yaw-f*PI*.5,SHELL)
			luminous(t*Vector3(f*3.22,2.32,z),Vector3(.47,.025,1.3),yaw,HONEY)
			for k in 3:
				var p:=counter+t.basis*Vector3(.17*(k%2),.62,(k-1)*.52)
				box(p,Vector3(.37,.21,.34),[MINT,SHELL,CORAL][j],yaw,false)
		land.day_night_lamp_points.append(land.to_local(to_global(t*Vector3(f*2.8,2.88,-1.7*f))))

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
