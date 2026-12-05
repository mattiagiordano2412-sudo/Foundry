extends "res://scripts/island/marina_art_edge.gd"
## Hood, east edge. The original court, lane, garage and market stay.
## Their two real gates become ends of a populated-looking street even
## with the NPC spawner turned off.
const ROUTE := [
	Vector3(22.7,.035,-46.5),Vector3(26.65,.045,-46.5),
	Vector3(26.50,.052,-52.7),Vector3(26.65,.074,-56.9),
	Vector3(29.76,.115,-58.45),Vector3(31.7,.19,-60.4),
	Vector3(31.8,.22,-66.2),Vector3(30.7,.175,-70.3),
	Vector3(28.0,.085,-73.1),Vector3(26.56,.055,-76.3),
	Vector3(26.65,.042,-79.8),Vector3(22.7,.032,-79.8)]
const STORES := [
	[Vector3(42.15,.048,-56.55),Vector2(7.7,8.85),0,Color("#bf9672"),"SARTORIA / RAMMENDI"],
	[Vector3(43.20,.048,-65.1),Vector2(8.35,9.20),1,Color("#ba7c69"),"CASA DI VIA DEL CAMPO"],
	[Vector3(41.8,.048,-73.4),Vector2(7.25,8.40),2,Color("#a3ae9b"),"CIRCOLO DEL CAMPO"]
]
const SOFT_STONE := Color("#d0bd9e")
const JOINT := Color("#8a7b71")
const SHOP_TEAL := Color("#456b69")
const FADED_OXIDE := Color("#92634f")
const CAST_IRON := Color("#414753")
const HOOD_PAVING := preload("res://assets/environment/art_marina/court-stone.jpg")

static func attach(town:Node3D,mobile:bool) -> void:
	var work:=new()
	town.district.add_child(work)
	work.begin("ViaDelleBotteghe",mobile)
	work.setup_mats()
	work.assemble_street(town,mobile)

func assemble_street(town:Node3D,mobile:bool) -> void:
	set_meta("hood_route",PackedVector3Array(ROUTE))
	lay_joint()
	var thresholds:Array[PackedVector3Array]=[]
	for i in STORES.size():
		var spec:Array=STORES[i]
		var part:=new()
		add_child(part)
		part.position=spec[0]
		part.begin("Bottega_%02d" % i,mobile)
		part.setup_mats()
		part.glazing=part.batch_stream()
		part.build_hood_front(spec[1],spec[2],spec[3],spec[4])
		part.node_mesh(part.glazing,"Ground-floor glazed openings",part.glass_mat)
		for key in part.surface_batches:
			var surface:Dictionary=part.surface_batches[key]
			part.node_mesh(surface.stream,surface.label,surface.material)
		part.finish()
		var origin:Vector3=spec[0]
		var dims:Vector2=spec[1]
		var front:=Vector3(origin.x-dims.y*.5-1.08,.045,origin.z)
		var walk_join:=join_spine(front.z)
		var path:=PackedVector3Array([walk_join,Vector3((front.x+walk_join.x)*.5,.036,front.z),front])
		thresholds.append(path)
		cross_walk(path,2.52)
		var lamp:=Vector3(front.x,3.10,front.z+1.15)
		town.day_night_lamp_points.append(town.to_local(to_global(lamp)))
	add_shared_court()
	set_meta("hood_thresholds",thresholds)
	finish()

func side_vector(a:Vector3,b:Vector3) -> Vector3:
	var d:=Vector2(b.x-a.x,b.z-a.z).normalized()
	return Vector3(-d.y,0,d.x)

func join_spine(z:float) -> Vector3:
	for i in range(1,ROUTE.size()):
		var a:Vector3=ROUTE[i-1]
		var b:Vector3=ROUTE[i]
		if a.z>z and b.z<=z:
			return a.lerp(b,clampf(inverse_lerp(a.z,b.z,z),0.,1.))
	return ROUTE[0]

func lay_joint() -> void:
	var path:=PackedVector3Array(ROUTE)
	var paving_stream:=batch_stream()
	var curb:=batch_stream()
	var edges:Array[Vector3]=[]
	for i in path.size():
		var a:=path[maxi(i-1,0)]
		var b:=path[mini(i+1,path.size()-1)]
		var width:=2.46 if i in [3,4,5,6,7,8] else 1.95
		edges.append(side_vector(a,b)*width*.5)
	for i in range(1,path.size()):
		var a:=path[i-1]
		var b:=path[i]
		var sub:=maxi(1,ceili(a.distance_to(b)/.59))
		for j in sub:
			var t:=float(j)/float(sub)
			var u:=float(j+1)/float(sub)
			var p:=a.lerp(b,t)
			var q:=a.lerp(b,u)
			var ep:=edges[i-1].lerp(edges[i],t)
			var eq:=edges[i-1].lerp(edges[i],u)
			for k in 6:
				var ra:=float(k)/6.*2.-1.
				var rb:=float(k+1)/6.*2.-1.
				var tint:=SOFT_STONE.lightened(float(posmod(j*23+k*11+i,5))*.031)
				if k in [0,5]: tint=JOINT
				var a0:=p+ep*ra
				var b0:=q+eq*ra
				var c0:=q+eq*rb
				var d0:=p+ep*rb
				# Lower both outer lips into the old yard surface so a door
				# approach can join perpendicular without a raised hard edge.
				a0.y=lerpf(p.y,.018,absf(ra)*absf(ra))
				b0.y=lerpf(q.y,.018,absf(ra)*absf(ra))
				c0.y=lerpf(q.y,.018,absf(rb)*absf(rb))
				d0.y=lerpf(p.y,.018,absf(rb)*absf(rb))
				put_quad(paving_stream,a0,b0,c0,d0,Vector2(a0.x,a0.z)*.56,Vector2(b0.x,b0.z)*.56,
					Vector2(c0.x,c0.z)*.56,Vector2(d0.x,d0.z)*.56,tint)
			if i in [4,5,6,7,8]:
				var c:=p+ep
				var d:=q+eq
				put_quad(curb,c,d,Vector3(d.x,.027,d.z),Vector3(c.x,.027,c.z),
					Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,SOFT_STONE)
	node_mesh(paving_stream,"Continuous curb from the market to the workshop",finish_material(HOOD_PAVING,Color("#dbd8cb")),true)
	node_mesh(curb,"Stone verge at the court level",masonry)

func cross_walk(path:PackedVector3Array,width:float) -> void:
	var cross:=batch_stream()
	var side:=side_vector(path[0],path[-1])*width*.5
	for i in range(1,path.size()):
		var a:=path[i-1]+Vector3.UP*.009
		var b:=path[i]+Vector3.UP*.009
		for j in 5:
			var x:=float(j)/5.*2.-1.
			var xx:=float(j+1)/5.*2.-1.
			put_quad(cross,a+side*x,b+side*x,b+side*xx,a+side*xx,
				Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,
				SOFT_STONE if j not in [0,4] else JOINT)
	node_mesh(cross,"Threshold walk continuous with the court",finish_material(HOOD_PAVING,Color("#d6caad")))

func add_shared_court() -> void:
	# Common table and shade are on the raised strip between entries, not
	# decorating the route used by the civilian clock and by the player.
	var rim:=batch_stream()
	var court:=batch_stream()
	var levels:PackedVector3Array=[
		Vector3(33.05,.17,-60.02),Vector3(35.9,.26,-60.8),Vector3(37.1,.33,-63.9),
		Vector3(37.1,.33,-67.35),Vector3(35.9,.27,-69.15),Vector3(33.25,.182,-67.6)]
	var t:=Vector3(35.0,.285,-64.7)
	for i in levels.size():
		var a:=levels[i]
		var b:=levels[(i+1)%levels.size()]
		put_quad(court,a,b,t,t,Vector2(a.x,a.z)*.45,Vector2(b.x,b.z)*.45,Vector2(t.x,t.z)*.45,Vector2(t.x,t.z)*.45,SOFT_STONE)
		put_quad(rim,a,b,Vector3(b.x,.02,b.z),Vector3(a.x,.02,a.z),Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,JOINT)
	node_mesh(court,"The raised neighbourhood table court",finish_material(HOOD_PAVING,Color("#dfd5ba")))
	node_mesh(rim,"Court sides in reused brown brick",terra_mat)
	for q:Vector3 in [Vector3(36,.31,-61.5),Vector3(33.66,.25,-68.45)]:
		box(q+Vector3.UP*.29,Vector3(1.0,.56,1.15),FADED_OXIDE)
		solid(q+Vector3.UP*.29,Vector3(.96,.54,1.11))
		prop("flowering_low",q+Vector3.UP*.52,Vector3(.94,.58,.95),q.x*.14)
	var front:=Vector3(35.71,.32,-67.60)
	box(front+Vector3(0,.71,0),Vector3(1.03,.12,3.80),SOFT_STONE)
	box(front+Vector3(.04,.33,1.26),Vector3(.48,.65,.59),CAST_IRON)
	box(front+Vector3(.04,.33,-1.26),Vector3(.48,.65,.59),CAST_IRON)
	solid(front+Vector3.UP*.41,Vector3(1.06,.83,3.81))
	for side in [-1,1]:
		var station:=front+Vector3(.97*float(side),0,0)
		box(station+Vector3.UP*.43,Vector3(.44,.16,2.93),FADED_OXIDE)
		for j in [-1,1]:
			box(station+Vector3(0,.24,float(j)*1.02),Vector3(.30,.48,.31),CAST_IRON)
		solid(station+Vector3.UP*.25,Vector3(.44,.50,2.93))
	for spec in [[Vector3(39.1,.069,-50.12),5.5],[Vector3(36.35,.20,-70.75),5.0],
			[Vector3(39.15,.069,-79.95),6.1]]:
		var p:Vector3=spec[0]
		var h:float=spec[1]
		box(p+Vector3.UP*.21,Vector3(1.85,.43,1.88),FADED_OXIDE)
		solid(p+Vector3.UP*.21,Vector3(1.86,.43,1.86))
		prop("maple_05" if p.z>-60 else "maple_04",p+Vector3.UP*.40,Vector3(4.10,h,4.14),.31,true,173.)
		solid(p+Vector3.UP*1.11,Vector3(.34,1.42,.34))
	ground_trim()

func ground_trim() -> void:
	# Brick strips define the lower through-way; the paths remain clear.
	for c:Vector3 in [Vector3(29.65,.088,-55.9),Vector3(30.0,.095,-72.6)]:
		box(c+Vector3.UP*.11,Vector3(.53,.19,2.14),SOFT_STONE)
		prop("hedge_broad",c+Vector3.UP*.19,Vector3(.52,.56,1.84),0.)

func build_hood_front(dim:Vector2,kind:int,tint:Color,copy:String) -> void:
	var yaw:=-PI*.5
	var frame:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	var height:=5.14 if kind==0 else (7.72 if kind==1 else 4.65)
	solid(Vector3(0,height*.5,0),Vector3(dim.y,height,dim.x),0.0)
	for face in 4:
		var angle:=yaw+PI*.5*float(face)
		var basis:=Basis(Vector3.UP,angle)
		var w:=dim.x if face%2==0 else dim.y
		var d:=dim.y if face%2==0 else dim.x
		var wall:=Transform3D(basis,basis*Vector3(0,0,d*.5))
		skin(wall*Vector3(0,height*.5,.014),Vector2(w,height),false,angle,
			masonry,"Hood brick and painted plaster",
			tint,Vector2(w/4.70,height/4.50))
		box(wall*Vector3(0,.22,.076),Vector3(w+.10,.42,.26),CAST_IRON,angle)
		if kind==1 and face in [0,3]:
			# Belt courses keep each storey legible; the wall does not use a
			# roof-tile map pretending to be brick.
			for yy in [3.16,5.08,7.36]:
				box(wall*Vector3(0,yy,.078),Vector3(w+.10,.105,.23),tint.darkened(.21),angle,true,190.)
		var ground_w:=w*.54 if face==0 else w*.36
		fit_window(wall,0.,1.42,Vector2(ground_w,2.25 if face==0 else 1.42),angle,face==0)
		if face==0:
			var accent:=SHOP_TEAL if kind!=1 else FADED_OXIDE
			for i in [-1,1]:
				box(wall*Vector3(float(i)*ground_w*.19,1.45,.31),Vector3(.07,2.15,.11),accent,angle)
				box(wall*Vector3(float(i)*w*.36,1.47,.998),Vector3(.117,2.94,.137),accent,angle)
			box(wall*Vector3(0,2.96,.61),Vector3(w*.79,.19,1.47),accent,angle,true,221.)
			for j in 11:
				if (j+kind)%3!=0:continue
				box(wall*Vector3((float(j)-5.)*w*.065,2.927,1.365),Vector3(w*.065,.15,.042),
					SOFT_STONE,angle,false)
			box(wall*Vector3(0,3.38,.29),Vector3(w*.80,.39,.17),accent,angle)
			label(copy,wall*Vector3(0,3.39,.38),.231,angle)
			box(wall*Vector3(0,.057,.69),Vector3(w*.82,.115,1.44),SOFT_STONE,angle)
		var levels:=2 if kind==1 else 1
		for floor_index in levels:
			var yy:=3.95+float(floor_index)*2.46
			for j in [-1.,1.]:
				var pos:float=j*w*.23
				var width:=w*.238
				fit_window(wall,pos,yy,Vector2(width,1.03 if kind!=1 else 1.38),angle,false)
				if kind==1 and face in [0,2]:
					box(wall*Vector3(pos,yy-.86,.49),Vector3(width+.39,.17,1.05),SOFT_STONE,angle,true)
					box(wall*Vector3(pos,yy-.51,.975),Vector3(width+.30,.058,.068),CAST_IRON,angle,false)
					for k in 4:
						box(wall*Vector3(pos+(float(k)-1.5)*(width+.18)/4.,yy-.66,.975),Vector3(.046,.33,.06),CAST_IRON,angle,false)
		box(wall*Vector3(0,height-.10,.12),Vector3(w+.15,.22,.34),SOFT_STONE,angle,true,217.)
	box(Vector3(0,height+.02,0),Vector3(dim.y+.31,.27,dim.x+.38),CAST_IRON,0.,true,219.)
	if kind==0:
		var pt:=frame*Vector3(0,height+.46,-1.23)
		box(pt,Vector3(dim.x*.72,.80,dim.y*.56),tint.lightened(.10),yaw,true,225.)
		box(pt+Vector3.UP*.42,Vector3(dim.x*.76,.18,dim.y*.60),FADED_OXIDE,yaw,true,225.)
	elif kind==1:
		for j in [-1,1]:
			box(frame*Vector3(float(j)*dim.x*.25,height+.48,-1.1),Vector3(dim.x*.30,.82,dim.y*.44),tint.darkened(.22),yaw,true,220.)
	else:
		var panel:=frame.basis*Basis(Vector3.RIGHT,.15)
		var point:=frame*Vector3(0,height+.53,0.)
		make_cell("Corrugated lean-to",bevel,point,panel.scaled_local(Vector3(dim.x+.44,.25,dim.y+.63)),
			paint_batch(),true,235.,Color("#67706c"))
