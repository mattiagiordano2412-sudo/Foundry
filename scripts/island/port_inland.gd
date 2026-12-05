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
	working_harbor54()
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

# Layer work-yard life onto the bonded lots, not into the walking corridor.
func working_harbor54() -> void:
	var finishes:=batch_stream()
	var steel:=Color("#48575b")
	var yellow:=Color("#cba25e")
	for row in [
		[Vector2(-1561.,-901.),PI,Vector2(12.,8.5),0],
		[Vector2(-1525.,-921.9),-PI*.5,Vector2(10.4,9.1),1],
		[Vector2(-1525.,-937.),-PI*.5,Vector2(11.6,10.05),2],
	]:
		var origin:=base53(row[0])
		var yaw:float=row[1]
		var dim:Vector2=row[2]
		var t:=Transform3D(Basis(Vector3.UP,yaw),origin)
		var front:=dim.y*.5
		var style:int=row[3]
		# A fixed outlet, window shade and lit notice where people actually queue.
		box(t*Vector3(1.43,1.56,front+.16),Vector3(.68,.81,.19),steel,yaw)
		box(t*Vector3(1.43,1.57,front+.265),Vector3(.54,.65,.023),Color("#e4d3ab"),yaw)
		for j in 3:
			box(t*Vector3(1.43,1.39+float(j)*.16,front+.283),Vector3(.34,.024,.021),BLUE,yaw)
		for j in [-1,1]:
			box(t*Vector3(float(j)*dim.x*.33,3.04,front+.35),Vector3(2.85,.13,.68),steel,yaw)
			box(t*Vector3(float(j)*dim.x*.33,2.95,front+.66),Vector3(2.84,.12,.068),BRASS,yaw)
		# Folded downpipe ending visibly at a drain rather than in the air.
		var x:=dim.x*.5-.24
		rail(t*Vector3(x,.26,front+.18),t*Vector3(x,3.96,front+.18),.10,steel)
		rail(t*Vector3(x,.26,front+.18),t*Vector3(x,.06,front+.47),.10,steel)
		var drip:=t*Vector3(x,0,front+.58)
		drain54(Vector2(drip.x,drip.z),yaw)
		# Alternate the work uses instead of repeating one kit at every door.
		if style==0:
			for u in [-3.3,2.95]:
				var w:=t*Vector3(float(u),0,front+2.8)
				w=base53(Vector2(w.x,w.z))
				piece53(w+Vector3.UP*.43,Vector3(.96,.88,.79),BLUE,yaw)
				box(w+Vector3.UP*.90,Vector3(1.04,.11,.86),steel,yaw)
				box(w+Vector3.UP*.81,Vector3(.80,.056,.80),yellow,yaw)
		elif style==1:
			var corner:=Vector2(-1524.7,-928.0)
			harbor_rack54(corner,steel,yellow)
		else:
			var w:=base53(Vector2(-1521.8,-943.4))
			for j in 3:
				var p:=w+Vector3(float(j)*1.12,0,0)
				box(p+Vector3.UP*.08,Vector3(1.02,.16,.98),WOOD)
				piece53(p+Vector3.UP*.47,Vector3(.84,.71,.83),[MOSS,BRASS,BLUE][j])
				for k in [-.27,.27]:
					box(p+Vector3(float(k),.82,0),Vector3(.061,.049,.85),steel)
	# Surface detail runs the whole way around the bend and old warehouse.
	for row in [
		[Vector2(-1585.5,-909.2),.55],[Vector2(-1568.5,-909.46),0.],
		[Vector2(-1552.,-909.56),0.],[Vector2(-1540.03,-912.7),.76],
		[Vector2(-1538.4,-918.2),PI*.5],[Vector2(-1538.37,-929.1),PI*.5],
		[Vector2(-1538.3,-942.2),PI*.5],[Vector2(-1538.,-952.1),PI*.5],
		[Vector2(-1537.8,-963.7),PI*.5],
	]:
		drain54(row[0],row[1])
	for z in [-918.,-921.,-926.,-933.,-939.,-948.,-954.,-963.]:
		var q:=Vector2(-1538.95,z)
		var p:=base53(q)
		box(p+Vector3.UP*.42,Vector3(.14,.84,.14),steel)
		box(p+Vector3.UP*.71,Vector3(.153,.12,.151),yellow)
	for edge in [[-1532.25,-918.,-927.8],[-1532.25,-934.,-943.],[-1532.0,-949.1,-965.5]]:
		for z in range(int(edge[1])+1,int(edge[2]),-2):
			var q:=Vector2(edge[0],float(z))
			mark54(finishes,q,Vector2(.16,1.19),yellow)
	for x in range(-1582,-1542,4):
		mark54(finishes,Vector2(x,-912.72),Vector2(2.17,.094),Color("#c7b78d"))
	for row in [[-1557.5,-905.85,1.8],[-1529.8,-924.9,1.1],[-1529.7,-940.8,1.25],[-1528.6,-952.8,2.]]:
		mark54(finishes,Vector2(row[0],row[1]),Vector2(row[2],.062),Color("#677776"))
	node_mesh(finishes,"Freight yard stencils and recessed slab joints",seam54())
	inspection54()
	set_meta("port_working_fronts",3)

func seam54() -> StandardMaterial3D:
	return finish_material(STONE52,Color("#f4ead6"))

func mark54(s:SurfaceTool,q:Vector2,d:Vector2,tint:Color) -> void:
	var a:=base53(q-d*.5)+Vector3.UP*.009
	var b:=base53(q+Vector2(d.x,-d.y)*.5)+Vector3.UP*.009
	var c:=base53(q+d*.5)+Vector3.UP*.009
	var v:=base53(q+Vector2(-d.x,d.y)*.5)+Vector3.UP*.009
	put_quad(s,a,b,c,v,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,tint)

func drain54(q:Vector2,yaw:float) -> void:
	var p:=base53(q)
	box(p+Vector3.UP*.016,Vector3(.76,.032,.31),Color("#515957"),yaw,false)
	var t:=Transform3D(Basis(Vector3.UP,yaw),p)
	for j in range(-3,4):
		box(t*Vector3(float(j)*.096,.036,0.),Vector3(.040,.012,.27),Color("#818783"),yaw,false)

func harbor_rack54(q:Vector2,steel:Color,yellow:Color) -> void:
	var p:=base53(q)
	piece53(p+Vector3.UP*.77,Vector3(2.80,1.52,1.00),steel)
	for x in [-1.25,1.25]:
		box(p+Vector3(float(x),1.0,0.),Vector3(.17,1.99,1.09),yellow)
	for j in [-1,0,1]:
		var u:=float(j)*.87
		var mesh_basis:=Basis(Vector3.RIGHT,PI*.5).scaled_local(Vector3(.73,.61,.73))
		make_cell("CableSpools",ridges,p+Vector3(u,1.88,0),mesh_basis,paint_batch(),true,100.,WOOD)
		for side in [-.31,.31]:
			make_cell("CableSpools",ridges,p+Vector3(u,1.88,float(side)),Basis(Vector3.RIGHT,PI*.5).scaled_local(Vector3(.84,.10,.84)),paint_batch(),true,100.,BRASS)
		for n in 5:
			make_cell("CableSpools",ridges,p+Vector3(u,1.88,(float(n)-2.)*.10),Basis(Vector3.RIGHT,PI*.5).scaled_local(Vector3(.76,.055,.76)),paint_batch(),true,100.,[BLUE,MOSS,CLAY][j+1])

func inspection54() -> void:
	# Two bays, angled to face the passage rather than the container trucks.
	var p:=base53(Vector2(-1548.8,-907.5))
	var steel:=Color("#4a5d5e")
	var red:=Color("#a87153")
	for x in [-2.84,.12,2.84]:
		for z in [-.84,1.10]:
			var foot:=base53(Vector2(p.x+float(x),p.z+float(z)))
			piece53(foot+Vector3.UP*1.14,Vector3(.16,2.30,.16),steel)
			box(foot+Vector3.UP*.17,Vector3(.31,.38,.31),GRAPHITE)
	box(p+Vector3.UP*2.35,Vector3(6.32,.19,2.87),steel)
	box(p+Vector3(0,2.25,-1.47),Vector3(6.36,.27,.11),red)
	for j in 9:
		box(p+Vector3((float(j)-4.)*.66,2.45,.04),Vector3(.08,.071,2.79),red)
	# Scale with rollers and wheel stops, and a dry desk for the manifest.
	var weigh:=base53(Vector2(p.x-1.42,p.z-.14))
	piece53(weigh+Vector3.UP*.12,Vector3(2.42,.25,1.42),steel)
	for j in 7:
		box(weigh+Vector3((float(j)-3.)*.331,.277,0),Vector3(.16,.041,1.29),BRASS)
	piece53(p+Vector3(1.42,.63,.40),Vector3(2.22,1.27,.77),red)
	box(p+Vector3(1.42,1.30,.40),Vector3(2.33,.12,.87),BRASS)
	piece53(p+Vector3(2.03,1.45,.27),Vector3(.37,.21,.33),steel)
	box(p+Vector3(-1.41,1.50,1.14),Vector3(2.32,.76,.14),PALE53)
	for j in 5:
		box(p+Vector3(-1.82,1.26+float(j)*.113,1.051),Vector3(1.24,.028,.022),BLUE)
	label("CONTROLLO DELLE MERCI",p+Vector3(0,2.22,-1.549),.25,PI,Color("#fff0cf"))
	land.day_night_lamp_points.append(p+Vector3(0,2.15,-.6))
	land.record("Tettoia controllo merci",&"struttura",p)

	# Dress the service backs too: freight pallets behind the cargo office
	# and one covered reclaimed-net point near the warehouse wall.
	for q:Vector2 in [Vector2(-1515.4,-928.4),Vector2(-1517.3,-942.2),Vector2(-1529.75,-960.4)]:
		var b:=base53(q)
		for j in 3:
			box(b+Vector3((float(j)-1.)*.39,.061,0),Vector3(.29,.12,1.08),WOOD)
		for j in 2:
			var shade:Color=[Color("#8f7665"),Color("#a99070")][j]
			box(b+Vector3((float(j)-.5)*.49,.37,0),Vector3(.48,.52,.86),shade,0.)
		box(b+Vector3.UP*.66,Vector3(.96,.055,.91),steel)
