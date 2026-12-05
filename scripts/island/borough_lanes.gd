extends "res://scripts/island/marina_art_edge.gd"
## Secondary pedestrian link from the existing covered market to the
## residential yards. Stays on the same side of the district roads.
const STONE55 := preload("res://assets/environment/art_marina/court-stone.jpg")
const PATH55 := [
	Vector2(723.8,205.7),Vector2(728.7,210.7),Vector2(739.4,214.8),
	Vector2(748.8,219.6),Vector2(752.1,224.7),Vector2(752.8,232.3),
	Vector2(752.2,239.2),Vector2(751.7,247.1),Vector2(750.2,254.7),
	Vector2(749.0,261.2),Vector2(747.9,267.45),
]
const FLANK55 := [Vector2(752.2,239.2),Vector2(746.,242.0),Vector2(741.5,244.4),Vector2(737.35,244.5)]
const KIOSK55 := [Vector2(752.2,239.2),Vector2(746.,238.1),Vector2(742.35,236.8),Vector2(742.35,235.55)]
const BRICK55 := Color("#a96e57")
const VERDE55 := Color("#49695f")
const OCHRE55 := Color("#d3b17e")
const PALE55 := Color("#e1ceb0")
const IRON55 := Color("#4c5758")
var collars55:Array = []

static func attach(region:Node3D,mobile:bool) -> void:
	var work:=new()
	work.land=region
	region.add_child(work)
	work.begin("BoroughMarketLanes",mobile)
	work.setup_mats()
	work.install55()

func elevation55(q:Vector2) -> float:
	var p:Vector3=land.at(q)
	var terrace:=smoothstep(239.,244.,q.y)*(1.-smoothstep(252.2,257.35,q.y))
	return p.y+.144+terrace*.40*(1.-smoothstep(735.5,746.0,q.x))

func base55(q:Vector2)->Vector3:
	return Vector3(q.x,elevation55(q),q.y)

func near55(p:Vector2,trace:Array,half:float)->bool:
	for i in range(1,trace.size()):
		if Geometry2D.get_closest_point_to_segment(p,trace[i-1],trace[i]).distance_squared_to(p)<=half*half:
			return true
	return false

func lot55(center:Vector3,yaw:float,w:float,d:float)->void:
	var frame:=Transform3D(Basis(Vector3.UP,yaw),center)
	collars55.append([frame,Vector2(w*.5,d*.5)])

func install55()->void:
	lot55(land.at(Vector2(743.8016,230.1466)),-.28,11.6,8.8)
	for s:Dictionary in land.architecture_sites:
		var p:Vector3=s.position
		if Vector2(p.x,p.z).distance_to(Vector2(771.60,212.73))<.5 or Vector2(p.x,p.z).distance_to(Vector2(762.88,245.49))<.5:
			lot55(p,float(s.yaw),float(s.width),float(s.front)*2.)
	var foot:=batch_stream()
	var courts:=batch_stream()
	for zz in range(242,255):
		for xx in range(729,743):
			var q:=Vector2(xx,zz)
			tile55(courts,q,Color("#bc9a83").darkened(float(posmod(xx*13+zz*17,9))*.014))
	for row in collars55:
		var frame:Transform3D=row[0]
		var dim:Vector2=row[1]+Vector2(2.35,2.35)
		var columns:=ceili(dim.x*2.)
		var rows:=ceili(dim.y*2.)
		for i in columns:
			for j in rows:
				var a:=Vector2(lerpf(-dim.x,dim.x,float(i)/columns),lerpf(-dim.y,dim.y,float(j)/rows))
				var b:=Vector2(lerpf(-dim.x,dim.x,float(i+1)/columns),lerpf(-dim.y,dim.y,float(j+1)/rows))
				var corners55:=PackedVector3Array()
				var legal:=true
				for v in [a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]:
					var f:=frame*Vector3(v.x,0,v.y)
					var q:=Vector2(f.x,f.z)
					if land.is_road_lane(q,.08):legal=false
					corners55.append(base55(q))
				if legal:
					var tone:=Color("#ae9e89").darkened(float(posmod(i*13+j*17,9))*.010)
					put_quad(courts,corners55[0],corners55[1],corners55[2],corners55[3],a*.30,Vector2(b.x,a.y)*.30,b*.30,Vector2(a.x,b.y)*.30,tone)
	ribbon55(foot,PATH55,4.32)
	ribbon55(foot,FLANK55,3.8,.024)
	ribbon55(foot,KIOSK55,3.3,.039)
	var finish_mat:=finish_material(STONE55,Color("#eee9db"))
	node_mesh(foot,"Continuous market lane with ramp to the work court",finish_mat,true)
	node_mesh(courts,"Paved thresholds and full perimeter collars",finish_mat,true)
	court55()
	thresholds55()
	kiosk_rear55()
	var samples:=PackedVector3Array()
	for row in collars55:
		var t:Transform3D=row[0]
		var d:Vector2=row[1]
		for s in [-1,1]:
			for r in [-.58,0.,.58]:
				for axis in 2:
					var v:=Vector3(float(r)*d.x,0,(d.y+.88)*float(s)) if axis==0 else Vector3((d.x+.88)*float(s),0,float(r)*d.y)
					var p:=t*v
					samples.append(base55(Vector2(p.x,p.z)))
	set_meta("borough_cement",samples)
	for item in [["borough_lane",PATH55],["borough_ramp",FLANK55],["borough_store",KIOSK55]]:
		var route:=PackedVector3Array()
		var population_route:=PackedVector2Array()
		for q:Vector2 in item[1]:
			route.append(base55(q))
			population_route.append(q)
		set_meta(item[0],route)
		land.walking_routes.append(population_route)
	land.record("Corte del mercato",&"luogo",base55(Vector2(735,248.3)))
	land.flush()
	finish()

func ribbon55(stream:SurfaceTool,route:Array,width:float,lift:=.009)->void:
	var previous:=PackedVector3Array()
	var k:=0
	var trace:=PackedVector2Array()
	var first_anchor:Vector2=route[0]
	var second_anchor:Vector2=route[1]
	trace.append(first_anchor+second_anchor.direction_to(first_anchor)*.56)
	for i in range(1,route.size()):
		var first:Vector2=route[i-1]
		var last:Vector2=route[i]
		var steps:=ceili(first.distance_to(last)/1.0)
		for j in steps:
			trace.append(first.lerp(last,float(j)/steps))
	var tip:Vector2=route[-1]
	var previous_tip:Vector2=route[-2]
	trace.append(tip)
	trace.append(tip+previous_tip.direction_to(tip)*.56)
	for i in trace.size():
		var side:=trace[maxi(0,i-1)].direction_to(trace[mini(trace.size()-1,i+1)]).orthogonal()
		var now:=PackedVector3Array()
		for offset in [-.5,-.421,.421,.5]:
			now.append(base55(trace[i]+side*width*float(offset))+Vector3.UP*lift)
		if i>0:
			for j in 3:
				# Route order can turn, but winding remains upward as the side rotates.
				var a:=previous[j]
				var b:=previous[j+1]
				var c:=now[j+1]
				var d:=now[j]
				var color:=Color("#b9ad95") if j==1 else Color("#887d6a")
				color=color.lightened(float(posmod(k,5))*.011)
				put_quad(stream,a,b,c,d,Vector2(a.x,a.z)*.31,Vector2(b.x,b.z)*.31,Vector2(c.x,c.z)*.31,Vector2(d.x,d.z)*.31,color)
		previous=now
		k+=1

func tile55(stream:SurfaceTool,q:Vector2,tone:Color)->void:
	var a:=base55(q)
	var b:=base55(q+Vector2.RIGHT)
	var c:=base55(q+Vector2.ONE)
	var d:=base55(q+Vector2.DOWN)
	put_quad(stream,a,b,c,d,q*.31,(q+Vector2.RIGHT)*.31,(q+Vector2.ONE)*.31,(q+Vector2.DOWN)*.31,tone)

func solid55(p:Vector3,d:Vector3,tone:Color,yaw:=0.)->void:
	box(p,d,tone,yaw)
	solid(p,d,yaw)

func court55()->void:
	# Two bays: outdoor produce sorting at the market side, and a shaded
	# shared table. No facade or furniture intersects the signed approach.
	var p:=base55(Vector2(735.4,249.85))
	for x in [-4.47,.0,4.47]:
		for z in [-2.27,2.67]:
			var foot:=base55(Vector2(p.x+float(x),p.z+float(z)))
			solid55(foot+Vector3.UP*1.48,Vector3(.19,2.96,.21),VERDE55)
			box(foot+Vector3.UP*.21,Vector3(.39,.42,.41),IRON55)
	for x in [-4.56,0.,4.56]:
		box(p+Vector3(float(x),2.95,.19),Vector3(.26,.26,5.51),VERDE55)
	for j in 17:
		box(p+Vector3((float(j)-8.)*.55,3.10,.16),Vector3(.17,.18,5.34),WOOD)
	for z in [-1.77,-.98,-.19,.60,1.39,2.18]:
		box(p+Vector3(-2.31,3.218,float(z)),Vector3(4.66,.105,.76),[BRICK55,OCHRE55][posmod(roundi(float(z)*10.),2)])
	box(p+Vector3(-2.21,2.61,-2.39),Vector3(4.13,.37,.11),VERDE55)
	label("CORTE DEL MERCATO",p+Vector3(-2.20,2.61,-2.46),.23,PI,Color("#f1dcad"))
	for x in [-3.37,1.69]:
		var desk:=base55(Vector2(p.x+float(x),p.z+.77))
		solid55(desk+Vector3.UP*.44,Vector3(1.76,.88,1.04),WOOD)
		box(desk+Vector3.UP*.92,Vector3(1.99,.16,1.21),OCHRE55)
		for j in 4:
			box(desk+Vector3((float(j)-1.5)*.37,.17,-.55),Vector3(.28,.11,.09),IRON55)
		for j in 3:
			var q:=desk+Vector3((float(j)-1.)*.51,1.14,-.07)
			box(q,Vector3(.49,.24,.63),BRICK55 if x<0. else VERDE55)
			for k in 6:
				var off:=Vector3((float(k%3)-1.)*.13,.154,(float(k/3)-.5)*.16)
				barrel(q+off,Vector3(.14,.11,.14),OCHRE55 if x<0. else Color("#8da16c"),false)
		land.day_night_lamp_points.append(desk+Vector3.UP*2.88)
	# Terraced planted strip at the perimeter and a stone cheek under the
	# actual raised floor, not a hollow slab floating above the ground.
	for z in [245.25,249.6,252.95]:
		var q:=Vector2(729.24,float(z))
		var soil:Vector3=land.at(q)
		var upper:=elevation55(q)
		var h:=upper-soil.y+.24
		solid55(soil+Vector3.UP*h*.48,Vector3(.50,h,3.30),BRICK55)
		box(Vector3(q.x,upper+.16,q.y),Vector3(.64,.12,3.42),PALE55)
	for q in [Vector2(731.08,253.87),Vector2(734.6,253.87),Vector2(738.12,253.87)]:
		var b:=base55(q)
		solid55(b+Vector3.UP*.21,Vector3(3.21,.43,1.17),BRICK55)
		box(b+Vector3.UP*.45,Vector3(3.10,.085,1.10),PALE55)
		box(b+Vector3.UP*.50,Vector3(2.84,.041,.86),Color("#77654f"))
		for j in 3:
			prop("flowering_low",b+Vector3((float(j)-1.)*.86,.52,0),Vector3(.79,.52,.76),float(j)*.67)

func thresholds55()->void:
	var base:=base55(Vector2(746.45,220.))
	box(base+Vector3.UP*.95,Vector3(.15,1.90,.15),IRON55)
	box(base+Vector3.UP*1.65,Vector3(1.98,.44,.17),VERDE55)
	label("MERCATO / CASE",base+Vector3(0,1.65,-.10),.19,PI)
	for q in [Vector2(742.7,217.4),Vector2(754.15,227.7),Vector2(753.72,238.7),
			Vector2(750.62,245.7),Vector2(748.11,254.2),Vector2(749.49,263.3)]:
		var b:=base55(q)
		box(b+Vector3.UP*.019,Vector3(.64,.036,.35),IRON55,0.,false)
		for j in 5:
			box(b+Vector3((float(j)-2.)*.108,.039,.0),Vector3(.038,.011,.30),Color("#80807a"),0.,false)
	for q in [Vector2(749.15,221.75),Vector2(755.05,235.85),Vector2(749.25,257.05),Vector2(750.00,266.4)]:
		var b:=base55(q)
		box(b+Vector3.UP*.39,Vector3(.15,.80,.15),VERDE55)
		box(b+Vector3.UP*.72,Vector3(.167,.091,.168),OCHRE55)

func kiosk_rear55()->void:
	# There's already a playable shop here. Make its previously blank rear
	# read as the delivery side without building over the shop entrance.
	var p:=base55(Vector2(743.8016,230.1466))
	var t:=Transform3D(Basis(Vector3.UP,-.28),p)
	var wall:=Color("#aeac98")
	box(t*Vector3(0,.27,-4.485),Vector3(11.57,.47,.12),VERDE55,-.28)
	box(t*Vector3(0,2.52,-4.49),Vector3(11.58,.15,.13),PALE55,-.28)
	for x in [-3.6,.0,3.55]:
		var f:=float(x)
		box(t*Vector3(f,1.38,-4.495),Vector3(2.42,1.88,.15),PALE55,-.28)
		box(t*Vector3(f,1.38,-4.594),Vector3(2.16,1.66,.08),VERDE55 if absf(f)<1. else wall,-.28)
		for j in 6:
			box(t*Vector3(f,.71+float(j)*.26,-4.652),Vector3(2.04,.057,.044),IRON55 if absf(f)<1. else OCHRE55,-.28)
	box(t*Vector3(0,2.69,-5.005),Vector3(7.85,.18,1.07),BRICK55,-.28)
	for x in [-3.30,3.30]:
		rail(t*Vector3(float(x),2.04,-4.49),t*Vector3(float(x),2.60,-5.40),.095,IRON55)
	# Ribbed side skirt and utility rail under windows, so the passage
	# edge reads as a back lane rather than the back of a stage prop.
	for f in [-1,1]:
		var side:=float(f)
		box(t*Vector3(5.87*side,.29,.0),Vector3(.15,.55,8.93),VERDE55,-.28)
		box(t*Vector3(5.90*side,2.76,.0),Vector3(.13,.11,8.84),PALE55,-.28)
		for z in [-2.87,.0,2.85]:
			box(t*Vector3(5.90*side,.97,float(z)),Vector3(.17,1.97,.11),wall,-.28)
			box(t*Vector3(5.94*side,.14,float(z)),Vector3(.22,.27,.15),IRON55,-.28)
	land.day_night_lamp_points.append(t*Vector3(0,2.56,-5.26))
