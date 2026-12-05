extends "res://scripts/island/marina_art_edge.gd"
## Landward lane between the Darsena garden and the boat terrace. New
## buildings face the public route; bays, aprons and roots remain local.
const RUN59 := [
	Vector2(1325.,1128.5),Vector2(1333.5,1131.4),Vector2(1344.2,1136.6),Vector2(1350.6,1141.3),
	Vector2(1354.3,1145.4),Vector2(1353.4,1152.3),Vector2(1351.7,1158.6),Vector2(1350.75,1163.4),
	Vector2(1352.0,1169.2),Vector2(1358.3,1174.65),Vector2(1368.,1174.25),Vector2(1377.5,1171.8),
]
const APSE59 := [Vector2(1350.6,1141.3),Vector2(1355.2,1139.72),Vector2(1359.45,1137.55)]
const HALL59 := [Vector2(1354.3,1145.4),Vector2(1351.75,1146.43),Vector2(1349.05,1147.30),Vector2(1345.60,1147.30)]
const SITES59 := [
	[Vector2(1344.90,1147.30),Vector2(8.15,8.48),PI*.5,0,"PORTICO DEI CORDAI",Color("#cfac86")],
	[Vector2(1343.95,1158.6),Vector2(9.25,8.05),PI*.5,1,"CASE DI RIVA",Color("#c78775")],
	[Vector2(1365.80,1137.52),Vector2(10.69,9.43),-PI*.5,2,"VELERIA DI PONENTE",Color("#84a2a3")],
]
const CHALK59:=Color("#e4d1aa")
const SEA59:=Color("#43696e")
const TILE59:=Color("#b27459")
const DARK59:=Color("#4c5556")
const OCHRE59:=Color("#c69e68")
const PAVE59:=preload("res://assets/environment/art_marina/court-stone.jpg")

static func attach(region:Node3D,mobile:bool)->void:
	var v:=new()
	v.land=region
	region.add_child(v)
	v.begin("MarinaCordai",mobile)
	v.setup_mats()
	v.install59()

func grade59(q:Vector2)->float:
	var low:Vector3=land.at(q)
	var west:float=(1.-smoothstep(1346.,1354.5,q.x))*smoothstep(1141.3,1144.5,q.y)*(1.-smoothstep(1150.7,1155.,q.y))
	var east:float=smoothstep(1353.1,1361.7,q.x)*smoothstep(1131.,1136.8,q.y)*(1.-smoothstep(1139.4,1145.2,q.y))
	return low.y+.143+.26*maxf(west,east)

func p59(q:Vector2)->Vector3:
	return Vector3(q.x,grade59(q),q.y)

func stock59(p:Vector3,dim:Vector3,tone:Color,yaw:=0.)->void:
	box(p,dim,tone,yaw)
	solid(p,dim,yaw)

func install59()->void:
	var paving:=batch_stream()
	var apron:=batch_stream()
	var samples:=PackedVector3Array()
	var built:=0
	for entry in SITES59:
		var q:Vector2=entry[0]
		var dim:Vector2=entry[1]
		var yaw:float=entry[2]
		var frame:=Transform3D(Basis(Vector3.UP,yaw),p59(q))
		var legal:=true
		for a in [-.5,0.,.5]:
			for b in [-.5,0.,.5]:
				var probe:=frame*Vector3(dim.x*float(a),0,dim.y*float(b))
				if land.is_road_lane(Vector2(probe.x,probe.z),.59):legal=false
		if not legal:continue
		pad59(apron,frame,dim+Vector2(4.5,4.7),Color("#ae9d87"))
		facade59(frame,dim,int(entry[3]),entry[4],entry[5])
		for side in [-1.,1.]:
			for r in [-.62,0.,.62]:
				for axis in 2:
					var v:=Vector3(float(r)*dim.x*.5,0,(dim.y*.5+.81)*float(side)) if axis==0 else Vector3((dim.x*.5+.81)*float(side),0,float(r)*dim.y*.5)
					var w:=frame*v
					samples.append(p59(Vector2(w.x,w.z)))
		land.record(entry[4],&"edificio",frame.origin)
		built+=1
	for entry in [[RUN59,4.27,Color("#c4b598"),.020],[APSE59,3.8,Color("#ad9d85"),.030],[HALL59,3.6,Color("#bb9d88"),.043]]:
		passage59(paving,entry[0],entry[1],entry[2],entry[3])
	tower_apron59(apron)
	node_mesh(apron,"Cemento alle soglie e attorno ai muri",finish_material(PAVE59,Color("#efeadb")),true)
	node_mesh(paving,"Via dei Cordai e rampe alla quota del portico",finish_material(PAVE59,Color("#efeadb")),true)
	courtyard59()
	for entry in [["cordai_through",RUN59],["cordai_east",APSE59],["cordai_hall",HALL59]]:
		var trace:=PackedVector3Array()
		var population:=PackedVector2Array()
		for q:Vector2 in entry[1]:
			trace.append(p59(q))
			population.append(q)
		set_meta(entry[0],trace)
		land.walking_routes.append(population)
	set_meta("cordai_collars",samples)
	set_meta("cordai_built",built)
	land.flush()
	finish()

func tower_apron59(s:SurfaceTool)->void:
	# Continue the concrete under the retained tower and its landward
	# wall rather than leaving a triangular strip of lawn between blocks.
	# Keep the existing planted kerb centered on (1362,1162) open.
	for z in range(1147,1164):
		var left:=1355 if z<1158 else 1352
		for x in range(left,1378):
			var q:=Vector2(x,z)
			var m:=q+Vector2(.5,.5)
			if Rect2(1355.65,1159.65,13.50,4.72).has_point(m) or land.is_road_lane(m,.08):continue
			var a:=p59(q)+Vector3.UP*.009
			var b:=p59(q+Vector2.RIGHT)+Vector3.UP*.009
			var c:=p59(q+Vector2.ONE)+Vector3.UP*.009
			var d:=p59(q+Vector2.DOWN)+Vector3.UP*.009
			pave_quad59(s,a,b,c,d,Color("#aeac9e").darkened(float(posmod(x*17+z*13,8))*.013))

func pad59(s:SurfaceTool,t:Transform3D,dimension:Vector2,c:Color)->void:
	var nx:=ceili(dimension.x)
	var nz:=ceili(dimension.y)
	for i in nx:
		for j in nz:
			var start:=Vector2(i/float(nx)-.5,j/float(nz)-.5)*dimension
			var step:=dimension/Vector2(nx,nz)
			var points:=PackedVector3Array()
			var legal:=true
			for r in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
				var p:=t*Vector3(start.x+r.x*step.x,0,start.y+r.y*step.y)
				var q:=Vector2(p.x,p.z)
				if land.is_road_lane(q,.05):legal=false
				points.append(p59(q)+Vector3.UP*.009)
			if not legal:continue
			pave_quad59(s,points[0],points[1],points[2],points[3],c.darkened(float(posmod(i*9+j*13,9))*.011))

func pave_quad59(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,tone:Color)->void:
	put_quad(s,a,b,c,d,Vector2(a.x,a.z)*.35,Vector2(b.x,b.z)*.35,Vector2(c.x,c.z)*.35,Vector2(d.x,d.z)*.35,tone)

func passage59(s:SurfaceTool,points:Array,width:float,col:Color,lift:float)->void:
	var trace:=PackedVector2Array()
	var start:Vector2=points[0]
	var second:Vector2=points[1]
	trace.append(start+second.direction_to(start)*.60)
	for i in range(1,points.size()):
		var p:Vector2=points[i-1]
		var q:Vector2=points[i]
		var n:=ceili(p.distance_to(q)/.90)
		for j in n:
			trace.append(p.lerp(q,float(j)/float(n)))
	var e:Vector2=points[-1]
	var e0:Vector2=points[-2]
	trace.append(e)
	trace.append(e+e0.direction_to(e)*.58)
	var last:=PackedVector3Array()
	for i in trace.size():
		var q:=trace[i]
		var side:=trace[maxi(i-1,0)].direction_to(trace[mini(i+1,trace.size()-1)]).orthogonal()
		var now:=PackedVector3Array()
		for j in [-.50,-.43,.43,.50]:
			now.append(p59(q+side*width*float(j))+Vector3.UP*lift)
		if i>0 and not land.is_road_lane(q,width*.45):
			for j in 3:
				var skin:=col.darkened(.24) if j!=1 else col.darkened(float(i%4)*.009)
				pave_quad59(s,last[j],last[j+1],now[j+1],now[j],skin)
		last=now

func facade59(t:Transform3D,dim:Vector2,kind:int,caption:String,tone:Color)->void:
	var yaw:=t.basis.get_euler().y
	var h:float=[6.13,10.05,8.65][kind]
	var front:=dim.y*.5
	var roof:Color=[TILE59.darkened(.20),TILE59,SEA59.darkened(.23)][kind]
	if kind==0:
		# Three clear openings, one truly passable bay up to the work floor.
		stock59(t*Vector3(0,4.57,0),Vector3(dim.x,3.16,dim.y),tone,yaw)
		stock59(t*Vector3(0,1.56,-front+.12),Vector3(dim.x,3.16,.27),tone.darkened(.09),yaw)
		for x in [-1.,1.]:
			stock59(t*Vector3(float(x)*(dim.x*.5-.09),1.53,0),Vector3(.24,3.13,dim.y),tone,yaw)
		for x in [-.5,-.172,.172,.5]:
			var p:=t*Vector3(dim.x*float(x),0,front+.10)
			p=p59(Vector2(p.x,p.z))
			stock59(p+Vector3.UP*1.52,Vector3(.33,3.10,.33),CHALK59,yaw)
			box(p+Vector3.UP*.28,Vector3(.55,.53,.55),tone.darkened(.29),yaw)
			box(p+Vector3.UP*2.83,Vector3(.51,.28,.50),CHALK59,yaw)
		box(t*Vector3(0,3.20,front+.12),Vector3(dim.x+.44,.41,.42),CHALK59,yaw)
		for dx in [-.337,.0,.337]:
			for j in 8:
				var a:=PI*float(j)/8.
				var b:=PI*float(j+1)/8.
				var o:=Vector3(dim.x*float(dx),2.15,front+.30)
				var width:=dim.x*.145
				rail(t*(o+Vector3(cos(a)*width,sin(a)*.84,0)),t*(o+Vector3(cos(b)*width,sin(b)*.84,0)),.19,CHALK59)
		for n in [-1.,1.]:
			var p:=t*Vector3(float(n)*dim.x*.27,.54,-.74)
			stock59(p,Vector3(1.38,1.08,1.3),DARK59,yaw)
			box(p+Vector3.UP*.61,Vector3(1.56,.14,1.43),CEDAR59(),yaw)
			for j in 3:
				barrel(p+Vector3((float(j)-1.)*.32,.88,0),Vector3(.30,.42,.31),OCHRE59)
	else:
		stock59(t*Vector3(0,h*.5-.20,0),Vector3(dim.x,h+.39,dim.y),tone,yaw)
		box(t*Vector3(0,.29,0),Vector3(dim.x+.14,.77,dim.y+.14),tone.darkened(.30),yaw)
		if kind==1:
			box(t*Vector3(0,h+.075,0),Vector3(dim.x+.55,.27,dim.y+.44),roof,yaw)
			box(t*Vector3(-dim.x*.18,h+.87,-.25),Vector3(dim.x*.53,1.58,dim.y*.65),tone.lightened(.11),yaw)
			box(t*Vector3(-dim.x*.18,h+1.73,-.25),Vector3(dim.x*.59,.20,dim.y*.70),roof,yaw)
		else:
			for f in [-1.,1.]:
				var k:=float(f)
				var pose:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,k*.23)
				make_cell("CordaiTilePitch",bevel,t*Vector3(0,h+.64,k*dim.y*.25),pose.scaled_local(Vector3(dim.x+.55,.20,dim.y*.55)),paint_batch(),true,150.,roof)
				for i in 5:
					box(t*Vector3(k*(dim.x*.50+.036),h+.11+float(i)*.172,0),Vector3(.13,.21,dim.y*(1.-float(i)*.20)),tone,yaw)
			box(t*Vector3(0,h+1.16,0),Vector3(dim.x+.62,.15,.25),roof.lightened(.18),yaw)
	for face in 4:
		var direction:=yaw+PI*.5*float(face)
		var width:=dim.x if face%2==0 else dim.y
		var deep:=dim.y if face%2==0 else dim.x
		var f:=Transform3D(Basis(Vector3.UP,direction),t.origin+Vector3(0,0,deep*.5).rotated(Vector3.UP,direction))
		for p in [-1,1]:
			box(f*Vector3(float(p)*(width*.5-.17),h*.49,.06),Vector3(.30,h*.985,.18),tone.lightened(.20),direction)
		for floor_index in range(1 if kind==0 else 0,3 if kind==1 else 2):
			var elevation:=1.74+float(floor_index)*2.77
			for n in [-1,0,1]:
				var x:=float(n)*width*.295
				var large:=1.33 if floor_index>0 else width*.22
				if face==0 and floor_index==0 and n==0:
					box(f*Vector3(0,1.22,.104),Vector3(1.47,2.44,.15),CHALK59,direction)
					box(f*Vector3(0,1.21,.194),Vector3(1.26,2.23,.075),SEA59.darkened(.30),direction)
					box(f*Vector3(.36,1.049,.241),Vector3(.068,.14,.075),OCHRE59,direction)
					continue
				glaze59(f,Vector3(x,elevation,.10),large,1.62,CHALK59,direction)
				if face==0 and floor_index>0 and kind==1 and n==0:
					balcony59(f,elevation-.93,2.88,direction)
				elif floor_index>0 and n!=0:
					box(f*Vector3(x,elevation-.81,.24),Vector3(1.40,.17,.42),TILE59,direction)
					for j in 3:
						prop("flowering_low",f*Vector3(x+(float(j)-1.)*.39,elevation-.70,.26),Vector3(.39,.25,.35),float(j)*.42)
		if kind!=0 and face==0:
			box(f*Vector3(0,3.0,.13),Vector3(width*.79,.42,.22),DARK59,direction)
			label(caption,f*Vector3(0,3.01,.26),.26,direction,CHALK59)
			for j in 12:
				var z:=(float(j)-5.5)*width*.063
				var basis:=Basis(Vector3.UP,direction)*Basis(Vector3.RIGHT,.16)
				make_cell("CanvasShade",bevel,f*Vector3(z,2.79,.65),basis.scaled_local(Vector3(width*.0631,.109,1.13)),paint_batch(),true,104.,SEA59 if j%2==0 else CHALK59)
			land.day_night_lamp_points.append(f*Vector3(0,2.89,1.02))
	if kind==0:
		box(t*Vector3(0,h+.095,0),Vector3(dim.x+.49,.28,dim.y+.49),roof,yaw)
		box(t*Vector3(0,3.83,front+.21),Vector3(dim.x*.77,.48,.23),SEA59,yaw)
		label(caption,t*Vector3(0,3.84,front+.362),.28,yaw,CHALK59)
		land.day_night_lamp_points.append(t*Vector3(0,2.65,front-.24))

func CEDAR59()->Color:
	return Color("#936b52")

func glaze59(f:Transform3D,p:Vector3,w:float,h:float,trim:Color,yaw:float)->void:
	box(f*p,Vector3(w,h,.18),trim,yaw)
	box(f*(p+Vector3(0,0,.108)),Vector3(w-.22,h-.21,.064),Color("#4c6c72"),yaw)
	box(f*(p+Vector3(0,0,.151)),Vector3(.075,h-.22,.055),trim,yaw)
	box(f*(p+Vector3(0,-h*.5-.043,.11)),Vector3(w+.17,.115,.30),trim,yaw)

func balcony59(f:Transform3D,y:float,w:float,yaw:float)->void:
	box(f*Vector3(0,y,.585),Vector3(w,.20,1.08),CHALK59,yaw)
	for n in 7:
		box(f*Vector3((float(n)-3.)*(w-.24)/6.,y+.51,1.068),Vector3(.071,.86,.075),SEA59,yaw)
	box(f*Vector3(0,y+.94,1.07),Vector3(w,.083,.086),SEA59,yaw)
	for side in [-1.,1.]:
		var x:=float(side)*(w*.5-.08)
		rail(f*Vector3(x,y+.94,1.07),f*Vector3(x,y+.94,.045),.077,SEA59)
		rail(f*Vector3(x,y-.15,.97),f*Vector3(x,y-.78,.09),.13,DARK59)

func courtyard59()->void:
	# Two planted dividers frame the dry land and keep old quay gardens intact.
	for row in [[Vector2(1347.5,1136.15),Vector2(4.25,2.65)],[Vector2(1358.15,1144.05),Vector2(4.30,2.26)],[Vector2(1345.4,1167.26),Vector2(4.45,2.28)]]:
		var q:Vector2=row[0]
		var size:Vector2=row[1]
		var p:=p59(q)
		stock59(p+Vector3.UP*.18,Vector3(size.x,.39,size.y),TILE59)
		box(p+Vector3.UP*.39,Vector3(size.x+.13,.12,size.y+.13),CHALK59)
		box(p+Vector3.UP*.459,Vector3(size.x-.33,.052,size.y-.30),Color("#776550"))
		for j in 4:
			var a:=(float(j)-1.5)*size.x*.206
			prop("evergreen_hedge" if j%2==0 else "flowering_low",p+Vector3(a,.47,0),Vector3(size.x*.206,.69,1.18),float(j)*.53)
	for q in [Vector2(1349.,1136.3),Vector2(1351.65,1147.7),Vector2(1354.15,1157.4),Vector2(1350.,1166.2),Vector2(1358.4,1171.26)]:
		var p:=p59(q)
		box(p+Vector3.UP*.018,Vector3(.58,.030,.38),DARK59,0.,false)
		for j in 5:
			box(p+Vector3((float(j)-2.)*.10,.040,0),Vector3(.037,.013,.32),OCHRE59.darkened(.26),0.,false)
