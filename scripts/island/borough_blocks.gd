extends "res://scripts/island/marina_art_edge.gd"
## Three different street fronts frame the old market lane. Public space
## connects their thresholds instead of treating each object as an island.
const LOT56 := [
	[Vector2(725.5,224.1),Vector2(11.9,9.2),PI*.5,0,"PANIFICIO DEL BORGO",Color("#cf9e70")],
	[Vector2(729.5,236.3),Vector2(8.9,8.25),PI*.5,1,"CICLI E RIPARAZIONI",Color("#86a397")],
	[Vector2(767.15,227.7),Vector2(11.6,10.05),-PI*.5,2,"BOTTEGA DELLE CERAMICHE",Color("#bf8170")],
]
const ROUTE56 := [
	Vector2(719.,195.75),Vector2(722.5,201.),Vector2(723.8,205.7),
	Vector2(728.7,210.7),Vector2(739.4,214.8),Vector2(748.8,219.6),
	Vector2(752.1,224.7),Vector2(752.8,232.3),Vector2(752.2,239.2),
	Vector2(751.7,247.1),Vector2(750.2,254.7),Vector2(749.,261.2),
	Vector2(747.9,267.45),Vector2(746.,273.75),Vector2(743.2,280.3),
	Vector2(743.3,287.3),
]
const LANE_WEST56 := [
	Vector2(723.8,205.7),Vector2(727.2,212.9),Vector2(732.65,218.8),
	Vector2(732.80,224.),Vector2(734.2,229.9),Vector2(735.65,236.2),Vector2(735.65,244.),
]
const LANE_EAST56 := [Vector2(752.25,223.8),Vector2(755.6,225.7),Vector2(758.8,226.6),Vector2(760.05,227.5)]
const PASS_NORTH56 := [Vector2(719.,195.75),Vector2(722.5,201.),Vector2(723.8,205.7),Vector2(728.7,210.7)]
const PASS_SOUTH56 := [Vector2(750.2,254.7),Vector2(749.,261.2),Vector2(747.9,267.45),Vector2(746.,273.75),Vector2(743.2,280.3),Vector2(743.3,287.3)]
const BEIGE56:=Color("#d4c3a5")
const TILE56:=Color("#a45d49")
const SLATE56:=Color("#466365")
const CEDAR56:=Color("#8f634e")
const OLIVE56:=Color("#677d60")
const DARK56:=Color("#373f41")
const FRONT56:=preload("res://assets/environment/art_marina/court-stone.jpg")
var canopy_mesh56:SphereMesh

static func attach(region:Node3D,mobile:bool)->void:
	var v:=new()
	v.land=region
	region.add_child(v)
	v.begin("BoroughMarketBlocks",mobile)
	v.setup_mats()
	v.install56()

func height56(q:Vector2)->float:
	var flat:Vector3=land.at(q)
	var high:=smoothstep(752.8,760.1,q.x)*smoothstep(221.55,225.1,q.y)*(1.-smoothstep(230.25,235.6,q.y))
	var west:=smoothstep(237.0,243.0,q.y)*(1.-smoothstep(252.2,257.35,q.y))*(1.-smoothstep(736.0,744.0,q.x))
	return flat.y+.187+maxf(.28*high,.42*west)

func point56(q:Vector2)->Vector3:
	return Vector3(q.x,height56(q),q.y)

func foundation56(p:Vector3,d:Vector3,c:Color,yaw:=0.)->void:
	box(p,d,c,yaw)
	solid(p,d,yaw)

func install56()->void:
	var base:=batch_stream()
	var route:=batch_stream()
	var skirt:=batch_stream()
	var sample:=PackedVector3Array()
	for lot in LOT56:
		var q:Vector2=lot[0]
		var dim:Vector2=lot[1]
		var yaw:float=lot[2]
		var frame:=Transform3D(Basis(Vector3.UP,yaw),point56(q))
		for z in [-1,0,1]:
			for x in [-1,0,1]:
				var p:=frame*Vector3(float(x)*(dim.x*.5+1.15),0,float(z)*(dim.y*.5+1.15))
				if land.is_road_lane(Vector2(p.x,p.z),.98):return
		var e:=dim*.5+Vector2(2.40,2.4)
		plot56(base,frame,-e,e,Color("#b7a593"),.030)
		house56(frame,dim,int(lot[3]),lot[4],lot[5])
		for side in [-1.,1.]:
			for ratio in [-.63,.0,.63]:
				for axis in 2:
					var v:=Vector3(float(ratio)*dim.x*.5,0,(dim.y*.5+.97)*float(side)) if axis==0 else Vector3((dim.x*.5+.97)*float(side),0,float(ratio)*dim.y*.5)
					var p:=frame*v
					sample.append(point56(Vector2(p.x,p.z))+Vector3.UP*.030)
		land.record(lot[4],&"edificio",frame.origin)
	for entry in [[PASS_NORTH56,3.9,Color("#b9ab96")],[LANE_WEST56,3.8,Color("#bcad97")],[LANE_EAST56,4.2,Color("#b4a58c")],[PASS_SOUTH56,3.6,Color("#b5a58e")]]:
		passage56(route,entry[0],entry[1],entry[2],.041 if entry[0]==PASS_NORTH56 else .056)
	# Context at the south exit, not an abrupt end on a showcase plot.
	plot56(base,Transform3D(Basis.IDENTITY,point56(Vector2(742.5,282.7))),Vector2(-3.3,-4.2),Vector2(4.5,4.65),Color("#a7a596"),.029)
	place_workyard56()
	garden56()
	for side in [-1.,1.]:
		var z:=228.+float(side)*5.5
		for i in 12:
			var a:=Vector2(754.+i*.73,z)
			var b:=a+Vector2(.73,0)
			var A:=point56(a)
			var B:=point56(b)
			var av:Vector3=land.at(a)
			var bv:Vector3=land.at(b)
			put_quad(skirt,A,B,bv,av,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,Color("#927766"))
	node_mesh(base,"Concrete collars and entrances",finish_material(FRONT56,Color("#eee9db")),true)
	node_mesh(route,"Borough lanes: continuous even past the old endpoints",finish_material(FRONT56,Color("#eee9db")),true)
	node_mesh(skirt,"Retaining cheeks at the raised ceramics approach",masonry)
	set_meta("borough_blocks_cement",sample)
	for record in [["borough_through",ROUTE56],["borough_west",LANE_WEST56],["borough_east",LANE_EAST56]]:
		var trace:=PackedVector3Array()
		var population_trace:=PackedVector2Array()
		for q:Vector2 in record[1]:
			trace.append(point56(q))
			population_trace.append(q)
		set_meta(record[0],trace)
		if record[0]!="borough_through":land.walking_routes.append(population_trace)
	set_meta("borough_landmarks",3)
	land.flush()
	finish()

func plot56(s:SurfaceTool,t:Transform3D,minimum:Vector2,maximum:Vector2,col:Color,offset:float)->void:
	var n:=ceili(maximum.x-minimum.x)
	var m:=ceili(maximum.y-minimum.y)
	for i in n:
		for j in m:
			var a:=Vector2(lerpf(minimum.x,maximum.x,float(i)/float(n)),lerpf(minimum.y,maximum.y,float(j)/float(m)))
			var b:=Vector2(lerpf(minimum.x,maximum.x,float(i+1)/float(n)),lerpf(minimum.y,maximum.y,float(j+1)/float(m)))
			var corners:=PackedVector3Array()
			var legal:=true
			for u in [a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]:
				var p:=t*Vector3(u.x,0,u.y)
				var q:=Vector2(p.x,p.z)
				if land.is_road_lane(q,.04):legal=false
				corners.append(point56(q)+Vector3.UP*offset)
			if not legal:continue
			put_quad(s,corners[0],corners[1],corners[2],corners[3],a*.30,Vector2(b.x,a.y)*.30,b*.30,Vector2(a.x,b.y)*.30,
				col.darkened(float(posmod(i*13+j*17,13))*.010))

func passage56(s:SurfaceTool,points:Array,width:float,col:Color,lift:float)->void:
	var trace:=PackedVector2Array()
	var q0:Vector2=points[0]
	var q1:Vector2=points[1]
	trace.append(q0+q1.direction_to(q0)*.62)
	for i in range(1,points.size()):
		var p:Vector2=points[i-1]
		var q:Vector2=points[i]
		var n:=ceili(p.distance_to(q))
		for j in n:
			trace.append(p.lerp(q,float(j)/float(n)))
	var e:Vector2=points[-1]
	var e0:Vector2=points[-2]
	trace.append(e)
	trace.append(e+e0.direction_to(e)*.60)
	var last:=PackedVector3Array()
	for i in trace.size():
		var q:=trace[i]
		var side:=trace[maxi(i-1,0)].direction_to(trace[mini(i+1,trace.size()-1)]).orthogonal()
		var now:=PackedVector3Array()
		for j in [-.5,-.43,.43,.5]:
			now.append(point56(q+side*width*float(j))+Vector3.UP*lift)
		if i>0 and not land.is_road_lane(q,width*.42):
			for j in 3:
				var a:=last[j]
				var b:=last[j+1]
				var c:=now[j+1]
				var d:=now[j]
				var c0:=col.darkened(.24) if j!=1 else col.darkened(float(i%4)*.009)
				put_quad(s,a,b,c,d,Vector2(a.x,a.z)*.38,Vector2(b.x,b.z)*.38,Vector2(c.x,c.z)*.38,Vector2(d.x,d.z)*.38,c0)
		last=now

func house56(t:Transform3D,d:Vector2,style:int,copy:String,tone:Color)->void:
	var yaw:=t.basis.get_euler().y
	var h:float=[6.65,4.30,7.36][style]
	var roof:Color=[TILE56,SLATE56,TILE56.darkened(.20)][style]
	foundation56(t*Vector3(0,h*.5-.19,0),Vector3(d.x,h+.39,d.y),tone,yaw)
	box(t*Vector3(0,.29,0),Vector3(d.x+.19,.78,d.y+.19),tone.darkened(.25),yaw)
	if style==1:
		for sign_value in [-1.,1.]:
			var s:=float(sign_value)
			var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,s*.25)
			make_cell("BoroughRoof",bevel,t*Vector3(0,h+.47,s*d.y*.25),basis.scaled_local(Vector3(d.x+.56,.22,d.y*.555)),paint_batch(),true,150.,roof)
			for k in 5:
				box(t*Vector3(s*(d.x*.5+.04),h+.12+.16*float(k),0),Vector3(.16,.18,d.y*(1.-float(k)*.17)),tone,yaw)
		box(t*Vector3(0,h+.98,0),Vector3(d.x+.62,.15,.25),roof.lightened(.23),yaw)
	else:
		box(t*Vector3(0,h+.08,0),Vector3(d.x+.43,.23,d.y+.43),roof,yaw)
		var dy:float=.50 if style==0 else .69
		box(t*Vector3(0,h+.24,-.56),Vector3(d.x*.88,.12,d.y*.82),roof.lightened(.12),yaw)
		for s in [-1,1]:
			box(t*Vector3(float(s)*d.x*.46,h+dy,-.3),Vector3(.24,dy,d.y*.86),tone.lightened(.18),yaw)
		box(t*Vector3(0,h+dy,-d.y*.47),Vector3(d.x*.97,dy,.23),tone.lightened(.18),yaw)
		if style==0:
			box(t*Vector3(-d.x*.27,h+.65,-d.y*.17),Vector3(3.21,1.30,3.67),tone.lightened(.15),yaw)
			box(t*Vector3(-d.x*.27,h+1.35,-d.y*.17),Vector3(3.49,.18,4.00),roof,yaw)
		else:
			box(t*Vector3(d.x*.31,h+.71,-d.y*.31),Vector3(1.11,1.48,.86),tone.darkened(.25),yaw)
			box(t*Vector3(d.x*.31,h+1.49,-d.y*.31),Vector3(1.25,.18,1.02),BEIGE56,yaw)
	for face in 4:
		var direction:=yaw+PI*.5*float(face)
		var slice:=d.x if face%2==0 else d.y
		var depth:=d.y if face%2==0 else d.x
		var f:=Transform3D(Basis(Vector3.UP,direction),t.origin+Vector3(0,0,depth*.5).rotated(Vector3.UP,direction))
		for side in [-1.,1.]:
			box(f*Vector3(float(side)*(slice*.5-.20),h*.49,.09),Vector3(.34,h*.97,.18),tone.lightened(.14),direction)
		if face==0:
			doors56(f,slice,style,copy,direction)
		else:
			for u in [-.27,.23]:
				glaze56(f,Vector3(slice*float(u),1.93,.12),1.66 if style!=1 else 1.89,1.32,tone.lightened(.18),direction)
			var drain:=f*Vector3(slice*.5-.60,0,.24)
			var d0:=point56(Vector2(drain.x,drain.z))
			rail(d0+Vector3.UP*.19,f*Vector3(slice*.5-.60,h-.24,.24),.108,SLATE56)
		if style!=1:
			var y:=h-1.42
			for j in 3:
				var u:float=(float(j)-1.)*slice*.278
				glaze56(f,Vector3(u,y,.14),slice*.158,1.37,BEIGE56,direction)
				if face==0 and style==2 and j==1:
					box(f*Vector3(u,y-.83,.61),Vector3(2.54,.21,1.23),BEIGE56,direction)
					for k in 6:
						box(f*Vector3(u+(float(k)-2.5)*.443,y-.45,1.16),Vector3(.077,.73,.079),SLATE56,direction)
					for s in [-1.,1.]:
						rail(f*Vector3(u+float(s)*1.14,y-.03,1.16),f*Vector3(u+float(s)*1.14,y-.03,.15),.087,SLATE56)
					box(f*Vector3(u,y-.03,1.16),Vector3(2.42,.09,.10),SLATE56,direction)
				elif face==0:
					box(f*Vector3(u,y-.80,.26),Vector3(slice*.168,.20,.43),TILE56,direction)
					for k in 3:
						prop("flowering_low",f*Vector3(u+(float(k)-1.)*.37,y-.69,.30),Vector3(.37,.26,.34),float(k)*.49)
			box(f*Vector3(0,h-2.67,.075),Vector3(slice+.10,.12,.19),tone.lightened(.22),direction)

func glaze56(t:Transform3D,p:Vector3,w:float,h:float,trim:Color,yaw:float)->void:
	box(t*p,Vector3(w,h,.18),trim,yaw)
	box(t*(p+Vector3(0,0,.12)),Vector3(w-.19,h-.19,.078),Color("#49727d"),yaw)
	box(t*(p+Vector3(0,0,.169)),Vector3(.075,h-.16,.062),trim,yaw)
	box(t*(p+Vector3(0,-h*.5-.044,.13)),Vector3(w+.14,.12,.33),trim,yaw)

func doors56(t:Transform3D,w:float,style:int,copy:String,yaw:float)->void:
	var accents:=[TILE56,SLATE56,OLIVE56]
	var a:Color=accents[style]
	box(t*Vector3(0,1.20,.12),Vector3(1.47,2.4,.15),BEIGE56,yaw)
	box(t*Vector3(0,1.20,.217),Vector3(1.25,2.23,.085),DARK56,yaw)
	box(t*Vector3(.38,1.07,.277),Vector3(.074,.16,.056),BEIGE56,yaw)
	for f in [-1.,1.]:
		var x:=float(f)*w*.276
		var window_w:=w*.25
		glaze56(t,Vector3(x,1.62,.12),window_w,1.80,BEIGE56,yaw)
		box(t*Vector3(x,1.63,.311),Vector3(window_w-.29,.088,.061),a,yaw)
		if style==2:
			for j in 4:
				box(t*Vector3(x+(float(j)-1.5)*.38,.92,.238),Vector3(.28,.29,.12),
					[BEIGE56,Color("#257e89"),TILE56,OLIVE56][j],yaw)
		if style==1:
			box(t*Vector3(x,2.83,.24),Vector3(window_w+.06,.27,.25),SLATE56,yaw)
	box(t*Vector3(0,3.22,.13),Vector3(w*.83,.52,.25),a,yaw)
	label(copy,t*Vector3(0,3.21,.294),.27,yaw,Color("#f9e3be"))
	if style!=1:
		for j in 15:
			var x:=(float(j)-7.)*w*.052
			make_cell("BoroughCanvas",bevel,t*Vector3(x,2.84,.61),
				(Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,.16)).scaled_local(Vector3(w*.0523,.103,1.16)),
				paint_batch(),true,108.,a if j%2==0 else BEIGE56)
		box(t*Vector3(0,2.69,1.14),Vector3(w*.785,.24,.13),a,yaw)
	land.day_night_lamp_points.append(t*Vector3(0,3.4,.84))

func place_workyard56()->void:
	# Sinks, bakery carts and worktables sit behind the curb, not on the
	# walking axis. Local details are tied to the building's business.
	for row in [[Vector2(730.85,221.3),0],[Vector2(733.85,239.7),1],[Vector2(760.96,231.7),2]]:
		var q:Vector2=row[0]
		var p:=point56(q)
		var j:int=row[1]
		var yaw:=PI*.5 if j<2 else -PI*.5
		foundation56(p+Vector3.UP*.40,Vector3(1.37,.79,.78),CEDAR56,yaw)
		box(p+Vector3.UP*.83,Vector3(1.53,.125,.86),BEIGE56,yaw)
		var t:=Transform3D(Basis(Vector3.UP,yaw),p)
		for k in 3:
			var u:=(float(k)-1.)*.45
			if j==1:
				box(t*Vector3(u,.98,.04),Vector3(.33,.238,.48),SLATE56,yaw)
				box(t*Vector3(u,1.11,.04),Vector3(.29,.084,.40),DARK56,yaw)
			else:
				barrel(t*Vector3(u,1.028,.04),Vector3(.33,.28,.32),[BEIGE56,TILE56,OLIVE56][k])
		box(t*Vector3(0,.29,.43),Vector3(1.39,.11,.08),SLATE56,yaw)

func garden56()->void:
	# Land that stays green reads as an actual common garden: low masonry
	# walls, raised soil, aligned trees, service gap and lower public edge.
	var beds:=[
		[Vector2(758.45,216.9),Vector2(6.7,4.55),-.29],
		[Vector2(746.9,254.5),Vector2(3.2,8.55),.20],
		[Vector2(741.6,259.2),Vector2(8.2,6.65),.05],
		[Vector2(754.05,269.15),Vector2(4.85,10.80),-.14],
		[Vector2(738.45,220.3),Vector2(4.35,3.8),.07],
	]
	for k in beds.size():
		var row:Array=beds[k]
		var q:Vector2=row[0]
		var d:Vector2=row[1]
		var y:float=row[2]
		var p:Vector3=land.at(q)
		var t:=Transform3D(Basis(Vector3.UP,y),p)
		box(p+Vector3.UP*.17,Vector3(d.x,.32,d.y),Color("#89725a"),y)
		box(p+Vector3.UP*.347,Vector3(d.x-.26,.045,d.y-.25),Color("#786b49"),y)
		for f in [-1.,1.]:
			var v:=float(f)
			foundation56(t*Vector3(0,.227,v*d.y*.5),Vector3(d.x+.14,.47,.23),TILE56.darkened(.14),y)
			foundation56(t*Vector3(v*d.x*.5,.227,0),Vector3(.23,.47,d.y+.12),TILE56.darkened(.14),y)
			box(t*Vector3(0,.50,v*d.y*.5),Vector3(d.x+.21,.097,.34),BEIGE56,y)
		for n in (2 if k!=1 else 1):
			var z:=d.y*(float(n)-.46)*.51 if k!=1 else 0.
			var stem:=t*Vector3(-d.x*.05,.37,z)
			tree56(stem,2.75+float(posmod(k+n,3))*.75)
		for j in ceili(d.y/1.2):
			var g:=t*Vector3(d.x*.28,.36,(float(j)+.5)/float(ceili(d.y/1.2))*d.y*.87-d.y*.435)
			prop("flowering_low" if j%3==0 else "evergreen_hedge",g,Vector3(.63,.43,.68),float(j)*.41)
	for q in [Vector2(729.8,217.2),Vector2(736.4,228.4),Vector2(747.8,255.7),Vector2(745.1,272.3),Vector2(745.8,284.5)]:
		var p:=point56(q)
		box(p+Vector3.UP*.08,Vector3(.31,.17,.32),SLATE56)
		barrel(p+Vector3.UP*1.41,Vector3(.11,2.83,.11),DARK56)
		box(p+Vector3.UP*2.85,Vector3(.31,.38,.31),SLATE56)
		box(p+Vector3.UP*2.91,Vector3(.26,.26,.33),Color("#d6bf8c"))
		box(p+Vector3.UP*3.09,Vector3(.42,.095,.43),SLATE56)
		land.day_night_lamp_points.append(p+Vector3.UP*2.91)

func tree56(p:Vector3,h:float)->void:
	if not canopy_mesh56:
		canopy_mesh56=SphereMesh.new()
		canopy_mesh56.radial_segments=9
		canopy_mesh56.rings=4
	barrel(p+Vector3.UP*h*.37,Vector3(.22,h*.76,.22),CEDAR56)
	for i in 3:
		var angle:=float(i)*TAU/3.
		var top:=p+Vector3(cos(angle)*.51,h*(.59+float(i)*.08),sin(angle)*.46)
		rail(p+Vector3.UP*h*.39,top,.12,CEDAR56)
		make_cell("BoroughTreeCrown",canopy_mesh56,top+Vector3.UP*h*.16,
			(Basis(Vector3.UP,angle)*Basis(Vector3.FORWARD,.10)).scaled_local(Vector3(h*.55,h*.44,h*.52)),
			paint_batch(),true,124.,[OLIVE56,Color("#718e60"),Color("#7f9862")][i])
