extends "res://scripts/island/marina_art_edge.gd"
## Public footpath around the freight stacks. The original terminal lanes,
## containers and the public quay remain in place.
const STONE52 := preload("res://assets/environment/art_marina/court-stone.jpg")
const BLUE := Color("#59777f")
const BRASS := Color("#c4a878")
const CLAY := Color("#a97562")
const MOSS := Color("#7d8872")
const GLASS53 := Color("#4c6c72")
const PALE53 := Color("#cebca1")
const GRAPHITE := Color("#69706c")
const LOTS53 := [
	[Vector2(-1561.,-901.),Vector2(12.,8.5),Color("#8b9b93"),"SPEDIZIONI  /  MOLO OVEST",PI,0],
	[Vector2(-1525.,-921.9),Vector2(10.4,9.1),Color("#b28a74"),"RIPARAZIONI E RETI",-PI*.5,1],
	[Vector2(-1525.,-937.0),Vector2(11.6,10.05),Color("#a3a595"),"UFFICIO MERCI",-PI*.5,2],
]
const ROUTE53 := [
	Vector2(-1587.2,-906.2),Vector2(-1583.2,-908.9),Vector2(-1576.0,-911.0),
	Vector2(-1564.0,-911.0),Vector2(-1550.0,-911.0),Vector2(-1540.7,-911.2),
	Vector2(-1536.45,-914.0),Vector2(-1536.4,-923.0),Vector2(-1536.35,-935.0),
	Vector2(-1536.2,-942.9),Vector2(-1536.0,-953.0),Vector2(-1536.2,-961.4),
	Vector2(-1536.6,-968.9),
]
const RETAINED53 := [Vector2(-1534.9,-956.3),Vector2(-1514.55,-955.3),
	Vector2(-1524.5,-964.0),Vector2(-1523.8,-945.55)]

static func attach(region:Node3D,mobile:bool) -> void:
	var work:=new()
	work.land=region
	region.add_child(work)
	work.begin("PortInlandFrontages",mobile)
	work.setup_mats()
	work.install_port(mobile)

func depth53(q:Vector2) -> float:
	var p:Vector3=land.at(q)
	var first:=smoothstep(-1588.4,-1585.55,q.x)
	var bend:=smoothstep(-914.3,-911.1,q.y)
	var last:=smoothstep(-971.5,-965.5,q.y)
	var approach:=maxf(bend*first,(1.-bend)*last)
	var step:=smoothstep(-1533.4,-1530.6,q.x)*(1.-smoothstep(-1516.,-1514.,q.x))
	return p.y+.036+(.106+.105*step)*approach

func base53(q:Vector2) -> Vector3:
	return Vector3(q.x,depth53(q),q.y)

func install_port(mobile:bool) -> void:
	var pads:=batch_stream()
	var walk:=batch_stream()
	var seam:=finish_material(STONE52,Color("#ebe5d8"))
	# Shared bend of two streets: the freight buffer is dark, public walking
	# surfaces are lighter and every entrance reaches a full concrete lot.
	for z_i in range(-972,-894):
		var z:=float(z_i)
		var rear:=z < -914.
		var left:=-1540. if rear else -1588.0
		if not rear and z > -907.: left=lerpf(-1588.,-1569.,smoothstep(-907.,-901.,z))
		var right:=-1513. if rear else -1532.
		if rear and z<-969.:right=-1531.
		for i in ceili(right-left):
			var x:=left+float(i)
			var q:=Vector2(x+.5,z+.5)
			if land.is_road_lane(q,.04):continue
			# Leave an actual hole in the slab for the inherited palm, not
			# a trunk poking straight through concrete.
			if Rect2(-1576.0,-908.,4.0,4.0).has_point(q):continue
			if not rear and z>=-897. and x<-1569.:continue
			if not rear and z>-901. and x>-1551.:continue
			var foot:=x<-1534. and rear or z<=-908.5 and not rear
			var tint:=PALE53.darkened(float(posmod(i*13+z_i*7,8))*.017) if foot else Color("#a6a6a2").darkened(float(posmod(i*9+z_i*11,9))*.012)
			if rear and (i==0 or i==6) or not rear and z_i in [-914,-909]:tint=Color("#8d9491")
			if rear and i>=8 and (z_i>-934 and z_i<-918):tint=tint.lerp(Color("#a68d7e"),.38)
			if not rear and x<-1577. and z>-912.:tint=tint.lerp(BRASS,.27)
			tile53(walk if foot else pads,x,z,tint)
	node_mesh(pads,"Complete concrete parcels",seam,true)
	node_mesh(walk,"Walk from old port road to landward freight offices",seam,true)
	var samples:=PackedVector3Array()
	var installed:=0
	for spec in LOTS53:
		var q:Vector2=spec[0]
		var dim:Vector2=spec[1]
		var yaw:float=spec[4]
		var open:=true
		for i in 3:
			for j in 3:
				var p:=q+Vector2((float(i)-1.)*(dim.x*.5+.65),(float(j)-1.)*(dim.y*.5+.65)).rotated(-yaw)
				if land.is_road_lane(p,.48) or land.point_reserved(p,.15):open=false
		if not open:continue
		shell53(base53(q),dim,spec[2],spec[3],yaw,spec[5],mobile)
		installed+=1
		for v in [Vector2(0,dim.y*.5+.83),Vector2(0,-dim.y*.5-.83),Vector2(dim.x*.5+.83,0),Vector2(-dim.x*.5-.83,0)]:
			samples.append(base53(q+Vector2(v).rotated(-yaw)))
	for p:Vector2 in RETAINED53:samples.append(base53(p))
	var route:=PackedVector3Array()
	var people:=PackedVector2Array()
	for q:Vector2 in ROUTE53:
		route.append(base53(q))
		people.append(q)
	land.walking_routes.append(people)
	set_meta("port_route",route)
	set_meta("port_cement",samples)
	set_meta("port_fronts",installed)
	shop_edge53()
	palm_bed53()
	land.flush()
	finish()

func tile53(stream:SurfaceTool,x:float,z:float,tone:Color) -> void:
	var a:=base53(Vector2(x,z))
	var b:=base53(Vector2(x+1.,z))
	var c:=base53(Vector2(x+1.,z+1.))
	var d:=base53(Vector2(x,z+1.))
	put_quad(stream,a,b,c,d,Vector2(a.x,a.z)*.30,Vector2(b.x,b.z)*.30,
		Vector2(c.x,c.z)*.30,Vector2(d.x,d.z)*.30,tone)

func shell53(p:Vector3,d:Vector2,wall:Color,name_value:String,yaw:float,style:int,mobile:bool) -> void:
	var t:=Transform3D(Basis(Vector3.UP,yaw),p)
	var h:float=[4.20,4.90,5.25][style]
	var roof:Color=[BLUE.darkened(.24),CLAY.darkened(.18),MOSS.darkened(.22)][style]
	piece53(t*Vector3(0,h*.5-.04,0),Vector3(d.x,h+.10,d.y),wall,yaw)
	# Depot office: stepped upper office. Net loft: clerestory and pitched
	# roof. Cargo office: raised frame and full-width supported porch.
	box(t*Vector3(0,h+.075,0),Vector3(d.x+.29,.20,d.y+.39),roof,yaw)
	for face in 4:
		var turn:=yaw+PI*.5*float(face)
		var span:=d.x if face%2==0 else d.y
		var deep:=d.y if face%2==0 else d.x
		var frame:=Transform3D(Basis(Vector3.UP,turn),p+Vector3(0,0,deep*.5).rotated(Vector3.UP,turn))
		box(frame*Vector3(0,.35,.035),Vector3(span+.067,.69,.17),wall.darkened(.25),turn)
		var count:=3 if face==0 else 2
		for j in count:
			var x:=(float(j)+.5)*span/float(count)-span*.5
			if face==0 and j==1:
				box(frame*Vector3(x,1.32,.074),Vector3(1.70,2.60,.19),PALE53,turn)
				box(frame*Vector3(x,1.32,.203),Vector3(1.39,2.35,.105),BLUE.darkened(.18),turn)
				box(frame*Vector3(x-.40,1.06,.273),Vector3(.09,.19,.09),BRASS,turn)
				continue
			var y:=2.04 if style!=1 or face!=0 else 2.45
			var ww:float=minf(2.42,span/float(count)-.68)
			var hh:=1.52 if style!=1 or face!=0 else 1.13
			window53(frame,Vector3(x,y,.10),ww,hh,PALE53,turn)
		if face in [0,2] and style==2:
			for j in 3:
				window53(frame,Vector3((float(j)-1.)*span*.27,4.05,.10),1.37,.85,wall.lightened(.19),turn)
	var front:=d.y*.5
	label(name_value,t*Vector3(0,h-.68,front+.23),.31,yaw,Color("#fff0cf"))
	if style==0:
		box(t*Vector3(0,h+.75,-.22),Vector3(d.x*.72,1.45,d.y*.62),BLUE,yaw)
		box(t*Vector3(0,h+1.52,-.22),Vector3(d.x*.75,.25,d.y*.67),roof,yaw)
		for j in 3:
			var frame:=Transform3D(t.basis,t*Vector3(0,h+.73,d.y*.30))
			window53(frame,Vector3((float(j)-1.)*2.50,0,.1),1.96,.79,BRASS,yaw)
	elif style==1:
		for side in [-1.,1.]:
			var s:=float(side)
			var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,s*.24)
			make_cell("TiledPitch",bevel,t*Vector3(0,h+.53,s*d.y*.25),
				basis.scaled_local(Vector3(d.x+.55,.22,d.y*.54)),paint_batch(),true,150.,roof)
			for j in 4:
				box(t*Vector3(s*(d.x*.5+.060),h+.15+float(j)*.20,0),
					Vector3(.13,.21,d.y*(1.-float(j)/4.)),wall,yaw)
		box(t*Vector3(0,h+1.04,0),Vector3(d.x+.57,.16,.28),roof.lightened(.13),yaw)
	else:
		box(t*Vector3(0,h+.27,.0),Vector3(d.x*.89,.48,d.y*.84),wall.darkened(.13),yaw)
	var canopy_y:=3.11 if style!=2 else 3.48
	var canopy_d:=2.19 if style!=1 else 1.60
	box(t*Vector3(0,canopy_y,front+canopy_d*.44),Vector3(d.x*.78,.18,canopy_d),roof,yaw)
	for s in [-1.,1.]:
		var foot:=t*Vector3(float(s)*d.x*.363,0,front+canopy_d*.83)
		foot.y=depth53(Vector2(foot.x,foot.z))
		piece53(foot+Vector3.UP*canopy_y*.50,Vector3(.17,canopy_y,.18),BLUE,yaw)
	land.day_night_lamp_points.append(t*Vector3(0,canopy_y-.12,front+.91))
	land.record(name_value,&"edificio",p)

func window53(t:Transform3D,p:Vector3,w:float,h:float,trim:Color,yaw:float) -> void:
	box(t*p,Vector3(w,h,.18),trim,yaw)
	box(t*(p+Vector3(0,0,.117)),Vector3(w-.23,h-.23,.074),GLASS53,yaw)
	box(t*(p+Vector3(0,0,.18)),Vector3(.077,h-.21,.074),trim,yaw)
	box(t*(p+Vector3(0,-h*.5-.04,.119)),Vector3(w+.20,.12,.27),trim.darkened(.10),yaw)

func piece53(p:Vector3,dim:Vector3,tint:Color,yaw:=0.) -> void:
	box(p,dim,tint,yaw)
	solid(p,dim,yaw)

func shop_edge53() -> void:
	# Planting frames the bend; it does not fill the sidewalk or the load lanes.
	for p:Vector2 in [Vector2(-1547.8,-905.2),Vector2(-1532.7,-916.15),
			Vector2(-1530.3,-932.3),Vector2(-1517.3,-944.75)]:
		var q:=base53(p)
		piece53(q+Vector3.UP*.25,Vector3(2.1,.51,1.58),GRAPHITE)
		box(q+Vector3.UP*.51,Vector3(1.91,.044,1.39),MOSS.darkened(.20))
		for j in 2:
			prop("flowering_low" if j else "evergreen_hedge",
				q+Vector3((float(j)-.5)*.81,.51,0),Vector3(.91,.70,1.08),j*.47)
	var p:=base53(Vector2(-1544.,-906.6))
	box(p+Vector3.UP*.98,Vector3(.20,2.0,.22),BLUE)
	box(p+Vector3.UP*1.71,Vector3(.21,.56,3.96),BLUE)
	label("UFFICI  /  DOGANA",p+Vector3(.137,1.71,0),.24,PI*.5,Color("#f5e1b4"))

func palm_bed53() -> void:
	var center:=Vector2(-1574.,-906.)
	for z in [-908.,-904.]:
		var p:=base53(Vector2(center.x,float(z)))
		piece53(p+Vector3.UP*.13,Vector3(4.14,.28,.20),GRAPHITE)
	for x in [-1576.,-1572.]:
		var p:=base53(Vector2(float(x),center.y))
		piece53(p+Vector3.UP*.13,Vector3(.20,.28,3.98),GRAPHITE)
	var soil:=batch_stream()
	var a:Vector3=land.at(Vector2(-1575.90,-907.90))+Vector3.UP*.025
	var b:Vector3=land.at(Vector2(-1572.10,-907.90))+Vector3.UP*.025
	var c:Vector3=land.at(Vector2(-1572.10,-904.10))+Vector3.UP*.025
	var d:Vector3=land.at(Vector2(-1575.90,-904.10))+Vector3.UP*.025
	put_quad(soil,a,b,c,d,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,Color("#756653"))
	node_mesh(soil,"Permeable soil protected by the tree curb",masonry)
	for p in [Vector2(-1575.18,-906.95),Vector2(-1572.74,-905.05),Vector2(-1575.21,-904.73)]:
		var q:Vector3=land.at(p)
		prop("flowering_low",q,Vector3(.87,.41,.81),p.x)
	set_meta("port_palm_bed",land.at(center))
