extends "res://scripts/graphics/district_atelier.gd"
## Connect existing institutions, rather than building another landmark
## that only works in one shot. Towpath and production lane share the bridge.
const Facades := preload("res://scripts/island/marina_links.gd")
const WEST := [
	Vector2(-530,559),Vector2(-511,546),Vector2(-486,535),Vector2(-452,535),Vector2(-419,565),
	Vector2(-398,568),Vector2(-389,604),Vector2(-389,649),Vector2(-388,654),
	Vector2(-377,658),Vector2(-367,662),Vector2(-338,664),Vector2(-293,679),
	Vector2(-287,679),Vector2(-254,697),Vector2(-231,697),Vector2(-224,692),Vector2(-192,698),
]
const EAST := [
	Vector2(-33,698),Vector2(13,700),Vector2(23,700),Vector2(67,712),Vector2(85,712),
	Vector2(127,685),Vector2(157,703),Vector2(178,703),Vector2(223,709),Vector2(238,711),
]
const SITES := [
	[Vector2(-486,535),Vector2(33,18),.035,"CORTE DEL DEPOSITO",Color("#ae9787"),0],
	[Vector2(-381,651),Vector2(18,18),.28,"PIAZZA DEI TURNISTI",Color("#ad9685"),1],
	[Vector2(-220,694),Vector2(22,17),-.18,"RIVA DEL CANALE",Color("#b1ac8d"),2],
	[Vector2(-11,700),Vector2(34,21),-.06,"CORTE DELLE OFFICINE",Color("#aca690"),3],
	[Vector2(76,712),Vector2(30,18),.04,"VIA DEI LABORATORI",Color("#a8a6ac"),4],
]
const LOTS := [
	[Vector2(-472,518),Vector2(16,12),.05,1,"CARICO E SCARICO",Color("#a27d67"),2],
	[Vector2(-449,548),Vector2(13,9),-2.7,1,"OFFICINA TURNI",Color("#a38270"),2],
	[Vector2(-417,603),Vector2(17,12),1.53,2,"MENSA DEL DEPOSITO",Color("#b38f7c"),1],
	[Vector2(-371,600),Vector2(13,11),-1.42,2,"CASE DEI FERROVIERI",Color("#c1ab96"),0],
	[Vector2(-278,694),Vector2(16,10),2.88,2,"PANETTERIA DEL CANALE",Color("#c5ad8b"),0],
	[Vector2(-222,709),Vector2(15,9),3.12,2,"CAFFÈ DEL PONTE",Color("#cb9c79"),1],
	[Vector2(-6,715),Vector2(17,11),-3.13,1,"VELERIA DEL CANALE",Color("#839695"),2],
	[Vector2(20,714),Vector2(16,10),-3.02,2,"CASA DEL FIUME",Color("#beae96"),0],
	[Vector2(52,723),Vector2(15,10),-3.04,1,"LABORATORIO COSTUMI",Color("#b78c83"),2],
	[Vector2(88,734),Vector2(17,13),2.58,2,"STUDIO SUONO",Color("#929daa"),1],
	[Vector2(100,678),Vector2(11,10),.12,1,"MAGAZZINO SCENE",Color("#ab9488"),2],
	[Vector2(194,725),Vector2(13,11),-2.94,1,"CABINA LUCI",Color("#9c9b9f"),1],
]
# Second row gives the blocks thickness beyond the fronts facing the walk.
# Type is an existing district family, not a bespoke block mesh for each lot.
const BACKS := [
	[Vector2(-523,526),Vector2(23,14),2,.06,9],
	[Vector2(-490,514),Vector2(20,14),2,.05,9],
	[Vector2(-436,512),Vector2(19,15),2,.16,9],
	[Vector2(-417,542),Vector2(19,13),2,.51,9],
	[Vector2(-401,686),Vector2(14,11),3,.22,7],
	[Vector2(-362,696),Vector2(15,13),3,-.17,7],
	[Vector2(-303,694),Vector2(18,12),2,-2.87,7],
	[Vector2(-267,716),Vector2(17,12),3,3.06,7],
	[Vector2(-224,727),Vector2(19,12),3,3.04,7],
	[Vector2(-6,673),Vector2(17,13),3,.01,7],
	[Vector2(19,671),Vector2(18,14),2,.08,7],
	[Vector2(44,683),Vector2(20,13),2,.10,9],
	[Vector2(5,756),Vector2(18,14),2,3.10,7],
	[Vector2(38,753),Vector2(18,12),3,2.98,7],
	[Vector2(65,756),Vector2(19,13),2,3.13,9],
	[Vector2(114,742),Vector2(18,13),2,2.79,9],
]
const PALETTE := [Color("#ac9484"),Color("#c1aa91"),Color("#a5ada2"),Color("#b1a7ad")]
var land:Node3D
var full:PackedVector2Array
var paths:Array[PackedVector2Array]=[]
var frontage_count:=0
var join_points:Array[Vector2]=[]

static func install(region:Node3D,small:bool) -> void:
	var work:=new()
	work.name="ValleySequence"
	region.add_child(work)
	work.land=region
	work.compose(small)

func compose(small:bool) -> void:
	var west:=samples(WEST)
	var east:=samples(EAST)
	var bridge:=samples([WEST[-1],EAST[0]])
	paths.assign([west,bridge,east])
	full=west.duplicate()
	full.append_array(bridge.slice(1))
	full.append_array(east.slice(1))
	pave(west,0,small)
	pave(east,2,small)
	for route in paths:
		land.walking_routes.append(route)
	for spec in LOTS:
		var q:Vector2=spec[0]
		var dim:Vector2=spec[1]
		var yaw:float=spec[2]
		var slot:=parcel(q,dim,yaw)
		if not slot.is_finite(): continue
		var cell:=Facades.new()
		add_child(cell)
		cell.land=land
		cell.global_position=land.to_global(land.at(slot))
		cell.begin("ValleyFront_%02d" % frontage_count,small)
		cell.frontage(dim,yaw,int(spec[3]),spec[4],spec[5],int(spec[6]))
		cell.finish()
		frontage_count+=1
	for j in BACKS.size():
		var spec:Array=BACKS[j]
		var dim:Vector2=spec[1]
		var slot:=parcel(spec[0],dim,spec[3])
		if not slot.is_finite(): continue
		var point:Vector3=land.at(slot)
		land.street_building(point,dim,int(spec[2]),float(spec[3]),int(spec[4]),63+j*17,2 if spec[4]==7 else 0)
		frontage_count+=1
	land.flush()
	land.flush_metro_sectors()
	for spec in SITES:
		add_place(spec[0],spec[1],spec[2],spec[3],spec[4],spec[5],small)
	for spec in [
		[Vector2(-472,537),Vector2(12,5),.05,0],
		[Vector2(-397,622),Vector2(14,6),-.29,1],
		[Vector2(-268,695),Vector2(14,6),-.12,1],
		[Vector2(-203,708),Vector2(12,6),-.11,2],
		[Vector2(-9,688),Vector2(16,6),.21,2],
		[Vector2(36,690),Vector2(17,6),.22,2],
		[Vector2(54,722),Vector2(16,7),.20,3],
		[Vector2(97,704),Vector2(12,5),-.63,3],
		]:
		court_green(spec[0],spec[1],spec[2],spec[3],small)
	land.flush()
	set_meta(&"walks",paths)
	set_meta(&"end_to_end",full)
	set_meta(&"frontage",frontage_count)
	set_meta(&"crossings",join_points)

func samples(sequence:Array) -> PackedVector2Array:
	var points:=PackedVector2Array([sequence[0]])
	for i in range(1,sequence.size()):
		var first:Vector2=sequence[i-1]
		var last:Vector2=sequence[i]
		var parts:=ceili(first.distance_to(last)/1.44)
		for j in range(1,parts+1):
			points.append(first.lerp(last,float(j)/parts))
	return points

func local_on_ground(q:Vector2,lift:=0.0) -> Vector3:
	return to_local(land.to_global(land.at(q)))+Vector3.UP*lift

func route_distance(q:Vector2) -> float:
	var best:=INF
	for i in range(1,full.size()):
		best=minf(best,q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q,full[i-1],full[i])))
	return sqrt(best)

func section(point:Vector2,tag:String,small:bool) -> Node3D:
	var cell:=new()
	add_child(cell)
	cell.land=land
	cell.global_position=land.to_global(land.at(point))
	cell.begin(tag,small)
	return cell

func parcel(start:Vector2,dim:Vector2,yaw:float) -> Vector2:
	for off in [Vector2.ZERO,Vector2(0,3),Vector2(0,-3),Vector2(4,4),Vector2(-4,4),Vector2(7,0),Vector2(-7,0),Vector2(0,8),Vector2(0,-8)]:
		var q:Vector2=start+off
		var ok:=true
		for i in range(-2,3):
			for j in range(-2,3):
				var corner:=q+((dim+Vector2.ONE*1.4)*Vector2(i,j)*.25).rotated(-yaw)
				if route_distance(corner)<4.0 or land.ground(corner)<.8 or land.is_road_lane(corner,1.3):
					ok=false
		if ok and land.city_lot(q,dim.x,dim.y,yaw):
			return q
	return Vector2.INF

func pave(trace:PackedVector2Array,base_index:int,small:bool) -> void:
	var cell:Node3D
	var crossing:=false
	for i in range(1,trace.size()):
		var a:=trace[i-1]
		var b:=trace[i]
		var q:=a.lerp(b,.5)
		var heading:=a.direction_to(b)
		var side:=heading.orthogonal()
		var angle:=atan2(heading.x,heading.y)
		var half_width:=2.04 if base_index==0 else 2.26
		var palette_index:=base_index+int((q.x> -347 and base_index==0) or (q.x>61 and base_index==2))
		var tone:Color=PALETTE[palette_index]
		if not is_instance_valid(cell) or i%28==0:
			if is_instance_valid(cell): cell.finish()
			cell=section(q,"ValleyWalk_%d_%03d" % [base_index,i],small)
		var in_traffic:bool=land.is_road_lane(q,.44) or land.is_road_lane(q-side*half_width,.12) or land.is_road_lane(q+side*half_width,.12)
		if in_traffic:
			if not crossing: join_points.append(q)
			crossing=true
			cell.plate("Lane crossing paint",cell.local_on_ground(q,.15),Vector2(half_width*2.0,.41),CREAM,angle)
			continue
		crossing=false
		# Fade into the old bridge apron, with no second geometry on its deck.
		if q.distance_to(WEST[-1])<4.2 or q.distance_to(EAST[0])<4.2: continue
		var tint:=tone.lerp(STONE,float(posmod(i*43+base_index,9))*.031)
		cell.plate("Bonded walking route",cell.local_on_ground(q,.195),Vector2(half_width*2.,a.distance_to(b)+.14),tint,angle)
		for edge in [-1,1]:
			var p:=q+side*float(edge)*(half_width-.11)
			cell.plate("Contour edge band",cell.local_on_ground(p,.200),Vector2(.155,a.distance_to(b)+.08),tone.darkened(.24),angle)
		if is_instance_valid(land.detail_dressing):
			land.detail_dressing.record_quad(land.to_global(land.at(a-side*half_width))+Vector3.UP*.199,land.to_global(land.at(a+side*half_width))+Vector3.UP*.199,
				land.to_global(land.at(b-side*half_width))+Vector3.UP*.199,land.to_global(land.at(b+side*half_width))+Vector3.UP*.199,1)
	if is_instance_valid(cell): cell.finish()

func add_place(q:Vector2,dim:Vector2,yaw:float,title:String,tone:Color,style:int,small:bool) -> void:
	var c:=section(q,"ValleyCourt_%02d_District_Atelier" % style,small)
	var f:=Transform2D(-yaw,q)
	var width:=floori(dim.x/3.2)
	var depth:=floori(dim.y/3.2)
	for x in range(-width,width+1):
		for z in range(-depth,depth+1):
			var p:=f*Vector2(x*1.59,z*1.59)
			if land.is_road_lane(p,1.3) or land.point_reserved(p,.6) or land.ground(p)<.7 or route_distance(p)<2.05:
				continue
			var skin:=tone.lerp(STONE,float(posmod(x*11+z*13+style,11))*.029)
			c.plate("Porous courtyard masonry",c.local_on_ground(p,.167),Vector2(1.583,1.583),skin,yaw)
	var candidate:=Vector2.INF
	for v in [Vector2(0,-7.2),Vector2(0,7.2),Vector2(15,0),Vector2(-15,0),Vector2(-5.4,8.2)]:
		var p:Vector2=f*v
		if route_distance(p)>4.4 and not land.point_reserved(p,1.45) and not land.is_road_lane(p,2.) and land.ground(p)>.7:
			candidate=p;break
	if candidate.is_finite():
		var lamp_pos:Vector3=c.local_on_ground(candidate)
		c.court_light(lamp_pos,yaw,style)
		land.day_night_lamp_points.append(land.to_local(c.to_global(lamp_pos+Vector3.UP*3.26)))
		if style in [0,2,4]:
			var relative:Vector2=f.basis_xform(Vector2(1.56,0))
			var sign_pos:Vector3=c.local_on_ground(candidate+relative)
			c.place_marker(sign_pos,yaw,title,style)
	c.finish()
	land.record(title,&"struttura",land.at(q))

func court_light(p:Vector3,yaw:float,style:int) -> void:
	var arm:=Vector3(.34,0,0).rotated(Vector3.UP,yaw)
	var body:=SEA if style==2 else DARK.lightened(.11)
	box(p+Vector3.UP*1.63,Vector3(.14,3.26,.14),body,yaw)
	solid(p+Vector3.UP*.92,Vector3(.19,1.84,.19),yaw)
	box(p+Vector3.UP*3.27+arm*.55,Vector3(.80,.13,.31),body,yaw)
	box(p+Vector3.UP*3.19+arm,Vector3(.44,.07,.27),Color("#cbb796"),yaw,false)
	box(p+Vector3.UP*.19,Vector3(.29,.38,.29),body.lightened(.12),yaw)

func place_marker(p:Vector3,yaw:float,title:String,style:int) -> void:
	var t:=Transform3D(Basis(Vector3.UP,yaw),p)
	for side in [-1,1]:
		box(t*Vector3(1.18*side,.95,0),Vector3(.11,1.90,.12),DARK,yaw)
	box(t*Vector3(0,1.63,0),Vector3(2.61,.39,.17),SEA if style==2 else DARK,yaw)
	label(title,t*Vector3(0,1.64,.095),.18,yaw,CREAM)

func court_green(q:Vector2,dim:Vector2,yaw:float,kind:int,small:bool) -> void:
	var f:=Transform2D(-yaw,q)
	for x in [-.5,0.,.5]:
		for z in [-.5,0.,.5]:
			var p:=f*Vector2(dim.x*x,dim.y*z)
			if route_distance(p)<3.05 or land.point_reserved(p,.55) or land.is_road_lane(p,1.75) or land.ground(p)<.72:
				return
	var c:=section(q,"ValleyGreen_%d_%d" % [int(q.x),int(q.y)],small)
	var t:=Basis(Vector3.UP,yaw)
	c.plate("Planted courtyard soil",Vector3.UP*.034,dim,Color("#889767").darkened(.13 if kind==0 else .03),yaw)
	for z in [-1,1]:
		c.box(t*Vector3(0,.14,float(z)*(dim.y*.5-.09)),Vector3(dim.x,.27,.15),Color("#a6aaa0"),yaw,false)
	for x in [-1,1]:
		c.box(t*Vector3(float(x)*(dim.x*.5-.09),.14,0),Vector3(.15,.27,dim.y),Color("#a6aaa0"),yaw,false)
	for i in 3:
		var p:=f*Vector2((i-1)*dim.x*.29,0)
		if i==1 or kind==2:
			land.broadleaf(land.at(p),1.32+.14*(i%2))
		else:
			land.shrub(land.at(p),1.08)
	for j in (5 if small else 9):
		var p:=f*Vector2((j%5-2)*dim.x*.18,(1 if j%2==0 else -1)*dim.y*.31)
		c.prop(["flowers_gold","shore_leaf","flowers_pink","ground_body"][(j+kind)%4],c.local_on_ground(p,.03),Vector3(.8,.41,.69),float(j)*.72)
	c.finish()

