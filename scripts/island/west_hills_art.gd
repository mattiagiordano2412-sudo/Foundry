extends "res://scripts/island/marina_art_edge.gd"
## Salita dei Pini: existing hillside, two road-side connections and
## contour houses with individual masonry bases. No terrain reshaping.
const ROUTE := [
	Vector2(-1446.2,524.7),Vector2(-1454,524.),Vector2(-1463,522.),
	Vector2(-1470,520.8),Vector2(-1475,523.4),Vector2(-1475.6,531.),
	Vector2(-1475.35,541.6),Vector2(-1469.5,550.7),Vector2(-1461.1,554.1),
	Vector2(-1452.5,555.7),Vector2(-1444.3,554.6),Vector2(-1437.2,553.5),Vector2(-1433.1,554.2)
]
const HOMES := [
	[Vector2(-1484.1,515.5),Vector2(12.,9.2),1.49,0,Color("#d4a675"),"CASA DEL TINO"],
	[Vector2(-1485.0,531.6),Vector2(13.,10.0),1.59,1,Color("#dfad91"),"CASA DEL CORBEZZOLO"],
	[Vector2(-1482.0,547.8),Vector2(11.6,9.3),1.79,2,Color("#c5ba97"),"CASA DEGLI ULIVI"],
	[Vector2(-1472.0,563.3),Vector2(12.4,9.8),1.99,0,Color("#bdc39b"),"CASA DEL VENTO"]
]
const RIM_STONE := Color("#d8c0a3")
const CORAL_TILE := Color("#aa6755")
const RAIL_COLOR := Color("#56716c")
const PATH_TONE := Color("#c7b392")
const BASALT := Color("#8f8b82")
const S_PAVER := preload("res://assets/environment/art_marina/court-stone.jpg")

static func attach(region:Node3D,mobile:bool) -> void:
	var work:=new()
	work.name="SalitaDeiPini"
	work.land=region
	region.add_child(work)
	work.compose_hills(mobile)

func compose_hills(mobile:bool) -> void:
	setup_mats()
	begin("SalitaDeiPini",mobile)
	var walk_line:=PackedVector3Array()
	var trace:=land.smooth_route(ROUTE,false) as PackedVector2Array
	for q in trace:
		walk_line.append(land.at(q)+Vector3.UP*.083)
	var route_surface:=batch_stream()
	var retention:=batch_stream()
	var surface_mat:=finish_material(S_PAVER,Color("#edddc5"))
	for i in range(1,walk_line.size()):
		var a:=walk_line[i-1]
		var b:=walk_line[i]
		var a_before:=walk_line[maxi(0,i-2)]
		var b_after:=walk_line[mini(i+1,walk_line.size()-1)]
		var right:=normal_on_plan(a_before,b)*1.49
		var right_next:=normal_on_plan(a,b_after)*1.49
		var a_left:=edge_point(a-right)
		var b_left:=edge_point(b-right_next)
		var a_right:=edge_point(a+right)
		var b_right:=edge_point(b+right_next)
		var old:=a_left
		var following:=b_left
		for j in 4:
			var u:=float(j+1)/4.
			var p:=a_left.lerp(a_right,u)
			var q:=b_left.lerp(b_right,u)
			var tone:=RIM_STONE if j in [0,3] else PATH_TONE.lightened(float(posmod(i*29+j,7))*.019)
			put_quad(route_surface,old,following,q,p,Vector2(old.x,old.z)*.42,Vector2(following.x,following.z)*.42,
				Vector2(q.x,q.z)*.42,Vector2(p.x,p.z)*.42,tone)
			old=p
			following=q
		for side in [-1,1]:
			var p:=a_left if side<0 else a_right
			var q:=b_left if side<0 else b_right
			var low_p:=p
			var low_q:=q
			low_p.y=float(land.ground(Vector2(p.x,p.z)))-.13
			low_q.y=float(land.ground(Vector2(q.x,q.z)))-.13
			if maxf(p.y-low_p.y,q.y-low_q.y)<.06: continue
			put_quad(retention,p,q,low_q,low_p,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,BASALT)
	node_mesh(route_surface,"Contour sidewalk between the existing roads",surface_mat)
	node_mesh(retention,"Retaining cheeks keyed into the hillside",masonry)
	var hillside_lots:Array[Dictionary]=[]
	var entries:Array[PackedVector3Array]=[]
	for index in HOMES.size():
		var h:Array=HOMES[index]
		if not quiet_lot(h[0],h[1],h[2]): continue
		var p:Vector3=land.at(h[0])
		# Front door aligns at the uphill half of the plot; the exposed rear
		# is a lower story, not four metres of hanging foundations.
		var approach:=p+Basis(Vector3.UP,float(h[2]))*Vector3(0,0,float(h[1].y)*.5+.43)
		p.y=float(land.ground(Vector2(approach.x,approach.z)))+.045
		var b:=new()
		add_child(b)
		b.land=land
		b.setup_mats()
		b.global_position=land.to_global(p)
		b.begin("ContourHouse_%s" % index,mobile)
		b.glazing=b.batch_stream()
		b.slope_house(h[1],h[2],h[3],h[4],h[5])
		b.node_mesh(b.glazing,"Tinted windows in true surrounds",b.glass_mat)
		for key in b.surface_batches:
			var k:Dictionary=b.surface_batches[key]
			b.node_mesh(k.stream,k.label,k.material)
		var door:=p+Basis(Vector3.UP,float(h[2]))*Vector3(0,0,float(h[1].y)*.5+1.23)
		door.y=float(land.ground(Vector2(door.x,door.z)))+.06
		var aim:=nearest_join(door,walk_line)
		# The threshold is part of the continuous walk, not a landing that
		# floats above natural ground or a step left in front of the door.
		if door.distance_to(aim)<15.8:
			var ramp:=b.entry_shoulder(b.to_local(land.to_global(door)),b.to_local(land.to_global(aim)),h[2])
			entries.append(PackedVector3Array([aim,land.to_local(b.to_global(ramp[1])),door]))
		b.finish()
		var tone_record:Color=h[4]
		hillside_lots.append({"q":h[0],"f":h[3],"altitude":p.y,"tint":tone_record})
		land.record(h[5],&"edificio",p)
	plant_hill_frame(walk_line)
	contour_gardens(walk_line)
	upper_garden()
	land.record("SALITA DEI PINI",&"struttura",walk_line[walk_line.size()/2])
	land.flush()
	finish()
	set_meta("hill_walk",walk_line)
	set_meta("houses",hillside_lots)
	set_meta("house_entries",entries)

func normal_on_plan(a:Vector3,b:Vector3) -> Vector3:
	var d:=Vector2(b.x-a.x,b.z-a.z).normalized()
	return Vector3(-d.y,0,d.x)

func edge_point(p:Vector3) -> Vector3:
	var floor_y:float=land.ground(Vector2(p.x,p.z))
	p.y=floor_y+.155
	return p

func nearest_join(p:Vector3,route:PackedVector3Array) -> Vector3:
	var best:=INF
	var v:=route[0]
	for q in route:
		var dist:=Vector2(q.x-p.x,q.z-p.z).length_squared()
		if dist<best:
			best=dist
			v=q
	return v

func quiet_lot(q:Vector2,dims:Vector2,yaw:float) -> bool:
	for i in 7:
		for j in 7:
			var place:=q+Vector2((float(i)/6.-.5)*(dims.x+2.35),
				(float(j)/6.-.5)*(dims.y+2.15)).rotated(-yaw)
			if land.point_reserved(place,.30) or land.is_road_lane(place,1.3):
				return false
	return true

func slope_house(dim:Vector2,yaw:float,kind:int,tint:Color,copy:String) -> void:
	var frame:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	var high:=5.82 if kind!=1 else 7.72
	var upper:=dim*Vector2(.94,.88)
	solid(Vector3(0,high*.5-.17,0),Vector3(dim.x,high+.34,dim.y),yaw)
	solid(Vector3(0,-1.30,0),Vector3(dim.x,2.60,dim.y),yaw)
	for face in 4:
		var angle:=yaw+PI*.5*float(face)
		var basis:=Basis(Vector3.UP,angle)
		var w:=dim.x if face%2==0 else dim.y
		var d:=dim.y if face%2==0 else dim.x
		var wall:=Transform3D(basis,basis*Vector3(0,0,d*.5))
		skin(wall*Vector3(0,high*.5,0),Vector2(w,high),false,angle,masonry,"Tinted plaster",tint,Vector2(w/4.2,high/4.4))
		seat_plinth(wall,w,angle)
		var count:=3 if w>11.0 else 2
		for j in count:
			var xx:=((float(j)+.5)/float(count)-.5)*w
			if face==0 and j==count/2:
				fit_window(wall,xx,1.31,Vector2(1.48,2.44),angle,true)
				box(wall*Vector3(xx,2.75,.52),Vector3(2.28,.19,1.28),RAIL_COLOR,angle)
			else:
				var dims:=Vector2(1.52 if kind==2 else 1.36,1.59 if face==2 else 1.23)
				fit_window(wall,xx,1.50,dims,angle,false)
			fit_window(wall,xx,4.27,Vector2(1.22,1.63 if kind==1 else 1.31),angle,false)
			if face in [0,2]:
				for side in [-1,1]:
					box(wall*Vector3(xx+float(side)*.83,4.28,.14),Vector3(.32,1.42,.15),RAIL_COLOR,angle)
			if face==2 or (face==3 and kind==1):
				box(wall*Vector3(xx,3.35,.61),Vector3(2.70,.22,1.44),RIM_STONE,angle,true)
				box(wall*Vector3(xx,3.88,1.24),Vector3(2.58,.075,.08),RAIL_COLOR,angle,false)
				for k in 6:
					box(wall*Vector3(xx-1.10+float(k)*.44,3.62,1.24),Vector3(.055,.54,.076),RAIL_COLOR,angle,false)
		if face==0:
			label(copy,wall*Vector3(0,2.96,.14),.202,angle)
		box(wall*Vector3(0,high-.13,.15),Vector3(w+.20,.23,.41),RIM_STONE,angle,true,235.)
	if kind==1:
		box(Vector3(0,high+.12,0),Vector3(dim.x+.44,.32,dim.y+.41),BASALT,yaw,true,245.)
		box(Vector3(-.25,high+.78,-1.0),Vector3(upper.x*.73,1.22,upper.y*.66),tint.lightened(.20),yaw,true,239.)
		box(Vector3(-.25,high+1.37,-1.0),Vector3(upper.x*.77,.27,upper.y*.72),RIM_STONE,yaw,true,239.)
	else:
		var lean:=.29 if kind==0 else .19
		var depth:=dim.y*.54
		var roof_y:=high+.11
		for side in [-1,1]:
			var s:=float(side)
			var panel:=frame.basis*Basis(Vector3.RIGHT,s*lean)
			var place:=frame*Vector3(0,roof_y+sin(lean)*depth*.51,s*depth*.46)
			make_cell("TiledHillsideRoof",bevel,place,panel.scaled_local(Vector3(dim.x+.53,.26,depth*1.08)),terra_mat,true,257.,Color.WHITE)
		var gable:=batch_stream()
		for side in [-1.,1.]:
			var a:=frame*Vector3(side*dim.x*.5,roof_y-.19,-dim.y*.5)
			var b:=frame*Vector3(side*dim.x*.5,roof_y-.19,dim.y*.5)
			var c:=frame*Vector3(side*dim.x*.5,roof_y+sin(lean)*depth,0)
			put_quad(gable,a,b,c,c,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.DOWN,tint)
		node_mesh(gable,"Closed gable below the tiles",masonry)
		box(frame*Vector3(dim.x*.19,roof_y+1.20,-.81),Vector3(.74,1.61,.76),CORAL_TILE,yaw,true,211.)

func seat_plinth(wall:Transform3D,w:float,yaw:float) -> void:
	var bed:=batch_stream()
	var pieces:=0
	for i in ceili(w):
		var n:=float(ceili(w))
		var a:=wall*Vector3(w*(float(i)/n-.5),.09,0.)
		var b:=wall*Vector3(w*(float(i+1)/n-.5),.09,0.)
		var aq:=land.to_local(to_global(a))
		var bq:=land.to_local(to_global(b))
		var low_a:=to_local(land.to_global(land.at(Vector2(aq.x,aq.z))+Vector3.DOWN*.20))
		var low_b:=to_local(land.to_global(land.at(Vector2(bq.x,bq.z))+Vector3.DOWN*.20))
		if maxf(a.y-low_a.y,b.y-low_b.y)<.12:continue
		put_quad(bed,a,b,low_b,low_a,Vector2(a.x,a.z)*.30,Vector2(b.x,b.z)*.30,Vector2.ONE,Vector2.DOWN,BASALT)
		pieces+=1
	box(wall*Vector3(0,.097,.097),Vector3(w+.16,.21,.25),RIM_STONE,yaw,true,190.)
	if pieces>0: node_mesh(bed,"Stone foundations down to the actual slope",quay_mat)

func entry_shoulder(a:Vector3,b:Vector3,yaw:float) -> PackedVector3Array:
	var surface:=batch_stream()
	var side:=normal_on_plan(a,b)
	var previous:=a
	var middle:=a.lerp(b,.5)
	var count:=maxi(8,ceili(a.distance_to(b)/.58))
	for i in range(1,count+1):
		var q:=a.lerp(b,float(i)/float(count))
		var span:=lerpf(1.63,1.27,float(i)/float(count))
		var former:=lerpf(1.63,1.27,float(i-1)/float(count))
		# The driveway walks and main pavement share the physical hill,
		# so the junction has no artificial surface edge to catch a foot.
		for j in 4:
			var u:=float(j)/4.*2.-1.
			var v:=float(j+1)/4.*2.-1.
			put_quad(surface,entry_point(previous+side*former*u),entry_point(q+side*span*u),
				entry_point(q+side*span*v),entry_point(previous+side*former*v),
				Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,RIM_STONE.darkened(.07*float(j in [0,3])))
		previous=q
	node_mesh(surface,"Walk connected from curb to threshold",quay_mat)
	var pad:=entry_point(a)
	box(pad+Vector3.UP*.025,Vector3(3.21,.093,1.18),RIM_STONE,yaw)
	return PackedVector3Array([entry_point(a),entry_point(middle),entry_point(b)])

func entry_point(p:Vector3) -> Vector3:
	var global_q:=land.to_local(to_global(p))
	return to_local(land.to_global(land.at(Vector2(global_q.x,global_q.z))+Vector3.UP*.051))

func upper_garden() -> void:
	var wall:=batch_stream()
	var terrace:=batch_stream()
	var stripes:Array[Vector2]=[
		Vector2(-1467.3,526.),Vector2(-1468.1,532.0),Vector2(-1467.7,537.3),
		Vector2(-1466.1,543.4),Vector2(-1462.8,548.3)]
	for i in range(1,stripes.size()):
		var first:=stripes[i-1]
		var last:=stripes[i]
		var side:=first.direction_to(last)
		var upper:=Vector2(absf(side.y),-side.x)*4.30
		var units:=ceili(first.distance_to(last)/.96)
		for j in units:
			var a:=first.lerp(last,float(j)/float(units))
			var b:=first.lerp(last,float(j+1)/float(units))
			if land.point_reserved(a,.54) or land.is_road_lane(a,2.1):continue
			var foot_a:Vector3=land.at(a)
			var foot_b:Vector3=land.at(b)
			var top_a:=foot_a+Vector3.UP*.81
			var top_b:=foot_b+Vector3.UP*.81
			var ca:Vector3=land.at(a+upper)+Vector3.UP*.13
			var cb:Vector3=land.at(b+upper)+Vector3.UP*.13
			put_quad(wall,foot_a-Vector3.UP*.17,foot_b-Vector3.UP*.17,top_b,top_a,
				Vector2(a.y*.29,0),Vector2(b.y*.29,0),Vector2(b.y*.29,.74),Vector2(a.y*.29,.74),
				RIM_STONE if j%4 else BASALT.lightened(.38))
			put_quad(terrace,top_a,top_b,cb,ca,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,
				Color("#829657").lightened(float(posmod(j*23+i,4))*.034))
			# One lush band, with more open gaps at the lower path exits.
			if j%2==1:
				var p:=a+upper*.23
				var ground_y:float=land.ground(p)
				prop("hedge_broad",Vector3(p.x,ground_y+.55,p.y),Vector3(1.95,.94,1.54),17.*float(i+j))
				if j%4==1:
					var v:=a+upper*.73
					var root:Vector3=land.at(v)
					prop("shore_bloom" if i%2 else "flowering_hedge",root+Vector3.UP*.26,
						Vector3(2.42,1.03,1.74),float(i)*.45)
	for q:Vector2 in [Vector2(-1464.7,530.7),Vector2(-1464.4,538.3),Vector2(-1458.0,547.6)]:
		var root:Vector3=land.at(q)
		if land.point_reserved(q,1.5) or land.is_road_lane(q,3.8):continue
		prop("palmetto_02",root+Vector3.UP*.11,Vector3(6.6,8.35,6.6),q.y*.63,true,230.)
		solid(root+Vector3.UP*.81,Vector3(.43,1.63,.43))
	node_mesh(wall,"Hillside street wall at the terrace step",masonry)
	node_mesh(terrace,"Green banks at shoulder height",quay_mat)

func contour_gardens(walk_line:PackedVector3Array) -> void:
	var masonry_band:=batch_stream()
	var greener:=batch_stream()
	# Three stepped gardens descend behind the homes. Pair a taller
	# silhouette at the outer edge with low plants beside windows.
	var gardens:Array=[
		[Vector2(-1502,514),Vector2(-1502.0,533.5),0],
		[Vector2(-1498,538),Vector2(-1497.8,557.0),1],
		[Vector2(-1488,558),Vector2(-1482.0,579.0),2]
	]
	for garden in gardens:
		var first:Vector2=garden[0]
		var last:Vector2=garden[1]
		var index:int=garden[2]
		var vector:=first.direction_to(last)
		var rear:=Vector2(-absf(vector.y),vector.x)*2.8
		for i in 12:
			var a:=first.lerp(last,float(i)/12.)
			var b:=first.lerp(last,float(i+1)/12.)
			if land.point_reserved(a,.50) or land.is_road_lane(a,2.4):continue
			var foot_a:Vector3=land.at(a)
			var foot_b:Vector3=land.at(b)
			var top_a:=foot_a+Vector3.UP*.72
			var top_b:=foot_b+Vector3.UP*.72
			var inner_a:Vector3=land.at(a-rear)+Vector3.UP*.09
			var inner_b:Vector3=land.at(b-rear)+Vector3.UP*.09
			put_quad(masonry_band,foot_a-Vector3.UP*.20,foot_b-Vector3.UP*.20,top_b,top_a,
				Vector2(a.y*.29,0),Vector2(b.y*.29,0),Vector2(b.y*.29,1),Vector2(a.y*.29,1),BASALT.lightened(.20))
			put_quad(greener,top_a,top_b,inner_b,inner_a,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,
				Color("#81915d").lightened(float(posmod(i+index,4))*.033))
			if i in [1,4,7,10]:
				var p:=a-rear*.38
				var ground_y:float=land.ground(p)
				var rooted:=Vector3(p.x,ground_y+.40,p.y)
				prop("hedge_broad",rooted,Vector3(2.06,1.08,1.74),float(i)*.45)
				if i in [1,7]:
					var item:="palmetto_02" if (index+i)%2==0 else "maple_05"
					prop(item,rooted,Vector3(5.1,7.8+float(index)*.38,4.90),.43*float(i),true,260.)
					solid(rooted+Vector3.UP*.79,Vector3(.41,1.58,.40))
	# Preserve the longer sightline through the middle instead of closing
	# the sea behind a solid tree wall.
	for i in 18:
		var band:=float(i%3)
		var q:=Vector2(-1515.0-8.6*band+sin(float(i))*3.6,487.0+float(i)*6.2)
		if i in [8,9,10] or land.point_reserved(q,2.9) or land.is_road_lane(q,5.):continue
		var p:Vector3=land.at(q)
		var key:String=["maple_05","palmetto_04","maple_04"][i%3]
		prop(key,p,Vector3(7.7+band*.80,8.0+band*1.05,7.0),float(i)*.82,true,284.)
		var sub:=q+Vector2(-2.1,2.3 if i%2==0 else -2.7)
		var base:Vector3=land.at(sub)
		prop("flowering_hedge" if i%3==0 else "evergreen_hedge",base,Vector3(3.05,1.48,2.59),float(i)*.52)
	node_mesh(masonry_band,"Three stone garden walls set into the slope",masonry)
	node_mesh(greener,"Planted terraces with open views across the water",quay_mat)
	var perch:=walk_line[walk_line.size()/2]
	var seat_q:=Vector2(perch.x+5.23,perch.z+1.09)
	var seat:Vector3=land.at(seat_q)
	if not land.point_reserved(seat_q,.50) and not land.is_road_lane(seat_q,1.5):
		box(seat+Vector3.UP*.22,Vector3(2.90,.43,.65),BASALT,-.21)
		box(seat+Vector3.UP*.46,Vector3(3.0,.11,.73),Color("#a97c57"),-.21)
		solid(seat+Vector3.UP*.21,Vector3(2.90,.42,.65),-.21)

func plant_hill_frame(route:PackedVector3Array) -> void:
	for data in [[Vector2(-1488,505.8),0],[Vector2(-1493,519),1],[Vector2(-1495,533),2],
		[Vector2(-1493,552),3],[Vector2(-1482,564),4],[Vector2(-1454,545.8),5],
		[Vector2(-1460.8,559.1),6],[Vector2(-1496,545),7]]:
		var spec:Array=data
		var q:Vector2=spec[0]
		var ix:int=spec[1]
		if land.point_reserved(q,.70) or land.is_road_lane(q,2.5):continue
		var p:Vector3=land.at(q)
		var which:String=["palmetto_02","maple_05","palmetto_04","maple_04"][ix%4]
		prop(which,p,Vector3(4.5+float(ix%3)*.65,7.40+float(ix%3)*.72,4.9),float(ix)*.43,true,270.)
		solid(p+Vector3.UP*.79,Vector3(.38,1.58,.35))
		for j in 5:
			var v:=q+Vector2.from_angle(float(j)*1.9+float(ix))*(1.16+float(j)*.34)
			if land.is_road_lane(v,2.4) or land.point_reserved(v,.48):continue
			var foot:Vector3=land.at(v)
			prop("flowering_low" if j%2==0 else "hedge_broad",foot,Vector3(1.49,.76,1.42),float(j)*.77)
	for j in [4,10,16]:
		var p:=route[mini(j,route.size()-3)]
		var q:=p+Vector3(2.88,0,.81)
		q.y=float(land.ground(Vector2(q.x,q.z)))
		if land.is_road_lane(Vector2(q.x,q.z),1.):continue
		box(q+Vector3.UP*1.57,Vector3(.14,3.13,.14),RAIL_COLOR)
		box(q+Vector3.UP*3.18,Vector3(.35,.25,.35),RIM_STONE)
		land.day_night_lamp_points.append(q+Vector3.UP*3.1)
