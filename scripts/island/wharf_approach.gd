extends "res://scripts/island/marina_art_edge.gd"
## A continuous public way between the existing regional port streets and Banchina Nord.
## Keep the apron, roadway, original sidewalks and asset colliders in place.
const GRAIN := preload("res://assets/environment/art_marina/court-stone.jpg")
const PORT_FLOOR := Color("#aeaa99")
const VERGE := Color("#938879")
const STEEL65 := Color("#4f6566")
const BRASS65 := Color("#b89561")
const CONCRETE65 := Color("#c6bba5")
const WALK65 := [Vector2(-1414.3,-802.4), Vector2(-1424,-797), Vector2(-1438,-786), Vector2(-1451,-782), Vector2(-1465,-779), Vector2(-1473,-773), Vector2(-1480.37,-768.43)]
const EDGES65 := [[Vector2(-1418.2,-803.5),1.0], [Vector2(-1427.8,-789.3),0.68], [Vector2(-1439.4,-790.1),1.05], [Vector2(-1445.9,-775.9),1.22], [Vector2(-1456.6,-784.2),1.06], [Vector2(-1466.8,-774.5),0.89], [Vector2(-1471.7,-778.6),0.91], [Vector2(-1479.3,-772.0),0.81]]
const LANDING65 := Vector2(-1491.956543,-754.216614)
var route_tiles:=0
var verge_pieces:=0

static func attach(region:Node3D,mobile:bool) -> void:
	var work:=new()
	work.land=region
	region.add_child(work)
	work.begin("WharfApproach65",mobile)
	work.setup_mats()
	work.install_approach65()

func install_approach65() -> void:
	var walk:= land.smooth_route(WALK65,false) as PackedVector2Array
	var floor_mesh:=batch_stream()
	var joint_mesh:=batch_stream()
	var points:=PackedVector3Array([land.at(WALK65[0])+Vector3.UP*.18])
	var length:=0.0
	var linked:=0
	for i in range(1,walk.size()):
		var a:=walk[i-1]
		var b:=walk[i]
		var span:=a.distance_to(b)
		if span<.01: continue
		length+=span
		var tangent:=a.direction_to(b)
		var outer_a:=walk[maxi(i-2,0)].direction_to(b).orthogonal()
		var outer_b:=a.direction_to(walk[mini(i+1,walk.size()-1)]).orthogonal()
		var pieces:=ceili(span/.83)
		for j in pieces:
			var t0:=float(j)/float(pieces)
			var t1:=float(j+1)/float(pieces)
			var p0:=a.lerp(b,t0)
			var p1:=a.lerp(b,t1)
			var e0:=outer_a.lerp(outer_b,t0).normalized()
			var e1:=outer_a.lerp(outer_b,t1).normalized()
			var center:=p0.lerp(p1,.5)
			var k:=float(posmod((i*5+j*19),7))*.019
			var outer := 1.57
			var clear_band:bool=land.is_road_lane(center,outer+.065)
			if clear_band:continue
			for k0 in 4:
				var x0:float=[-outer,-1.23,.0,1.23][k0]
				var x1:float=[-1.23,.0,1.23,outer][k0]
				var dark_edge:=k0 in [0,3]
				var color:Color=(VERGE if dark_edge else PORT_FLOOR).darkened(k*(.55 if dark_edge else .29))
				if pave_quad65(floor_mesh,p0+e0*x0,p0+e0*x1,p1+e1*x1,p1+e1*x0,.163,color):
					route_tiles+=1
			for f:float in [-1.,1.]:
				pave_quad65(joint_mesh,p0+e0*f*1.255,p0+e0*f*1.316,p1+e1*f*1.316,p1+e1*f*1.255,
					.172,STEEL65.lightened(.09+float(posmod(i+j,3))*.03))
			if (j+i)%3==0:
				var start:=p0+tangent*.014
				var finish_at:=p0+tangent*.042
				var off:=.0 if (i+j)%2==0 else -.56
				pave_quad65(joint_mesh,start+e0*off,start+e0*1.20,finish_at+e0*1.20,finish_at+e0*off,.173,VERGE.darkened(.19))
		if not land.is_road_lane(b,.50):
			points.append(land.at(b)+Vector3.UP*.166)
			linked+=1
	node_mesh(floor_mesh,"Public passage gravel-pressed stone and granite edge",finish_material(GRAIN,Color("#eee9dd")))
	node_mesh(joint_mesh,"Traction seams and flush curb returns",finish_material(GRAIN,Color("#e2ddd1")))
	for i in EDGES65.size():
		var entry:Array=EDGES65[i]
		var spot:Vector2=entry[0]
		var yaw:float=entry[1]
		dressed_verge65(spot,yaw,i)
	var zebra:=crossing65(Vector2(-1480.37,-768.43),LANDING65)
	points.append(land.at(LANDING65)+Vector3.UP*.17)
	set_meta("wharf_crossing65",zebra)
	set_meta("wharf_route65",points)
	set_meta("wharf_length65",length)
	set_meta("wharf_paving65",route_tiles)
	set_meta("wharf_verge65",verge_pieces)
	set_meta("wharf_link65",linked)
	finish()

func pave_quad65(stream:SurfaceTool,a:Vector2,b:Vector2,c:Vector2,d:Vector2,y:float,tone:Color) -> bool:
	for q:Vector2 in [a,b,c,d]:
		if land.is_road_lane(q,.04) or land.ground(q)<-.80: return false
	put_quad(stream,land.at(a)+Vector3.UP*y,land.at(b)+Vector3.UP*y,land.at(c)+Vector3.UP*y,land.at(d)+Vector3.UP*y,
		a*.37,b*.37,c*.37,d*.37,tone)
	return true

func crossing65(a:Vector2,b:Vector2) -> int:
	var stripe_mesh:=batch_stream()
	var landing_mesh:=batch_stream()
	var cross:=a.direction_to(b)
	var road_heading:=cross.orthogonal()
	var length:=a.distance_to(b)
	var marked:=0
	for j in 19:
		var q:=a+cross*(.58+float(j)*.94)
		if q.distance_to(a)>length-.56: break
		var corners:=[q-cross*.23-road_heading*1.48,q-cross*.23+road_heading*1.48,
			q+cross*.23+road_heading*1.48,q+cross*.23-road_heading*1.48]
		var inside:=true
		for p:Vector2 in corners:
			if not land.is_road_lane(p,-.23): inside=false
		if not inside:continue
		var v:Array[Vector3]=[]
		for p:Vector2 in corners:
			v.append(Vector3(p.x,land.road_height(p,12.2)+.141,p.y))
		put_quad(stripe_mesh,v[0],v[1],v[2],v[3],Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,Color("#e0d5bf"))
		marked+=1
	node_mesh(stripe_mesh,"Flush painted crossing, existing carriageway",finish_material(GRAIN,Color("#f1e7d1")))
	# Connect to the asphalt edges on both ends of the zebra; no dirt or
	# abrupt stone height change at either of the former grass shoulders.
	for side in 2:
		var q0:=a if side==0 else b
		var dir:=cross if side==0 else -cross
		for i in 10:
			var q1:=q0+dir*float(i)*.42
			var q2:=q1+dir*.42
			for j in 4:
				var left:=road_heading*(-1.57+float(j)*.785)
				var right:=left+road_heading*.785
				pave_quad65(landing_mesh,q1+left,q1+right,q2+right,q2+left,.169-.004*float(i),PORT_FLOOR.darkened(.027*float((i+j)%3)))
	for side in 2:
		var q:=a if side==0 else b
		var toward:=cross if side==0 else -cross
		for j in 8:
			var c:=q+road_heading*(float(j)-3.5)*.312
			var x:=road_heading*.145
			var z:=toward*.28
			pave_quad65(landing_mesh,c-x-z,c+x-z,c+x+z,c-x+z,.174,BRASS65.lightened(.19 if j%2==0 else .11))
			for i in 2:
				var point:=c+toward*(float(i)-.5)*.21
				if not land.is_road_lane(point,.02):
					box(land.at(point)+Vector3.UP*.182,Vector3(.103,.014,.09),BRASS65.lightened(.32))
	node_mesh(landing_mesh,"Tactile stone on existing public sidewalk joins",finish_material(GRAIN,Color("#e9dbc6")))
	return marked

func dressed_verge65(q:Vector2,yaw:float,index:int) -> void:
	if land.is_road_lane(q,2.1) or land.ground(q)<-.80: return
	var t:=Transform3D(Basis(Vector3.UP,yaw),land.at(q))
	var width:=3.0+.38*float(index%4)
	var depth:=1.07+.32*float(index%2)
	var stone:=CONCRETE65.darkened(.09+.07*float(index%2))
	# Use planted areas, not untreated soil patches against buildings.
	for side:float in [-1.,1.]:
		fit65(t,Vector3(0,.23,side*depth*.5),Vector3(width+.10,.51,.198),stone.darkened(.16))
		fit65(t,Vector3(0,.49,side*depth*.5),Vector3(width+.19,.096,.267),stone)
		fit65(t,Vector3(width*.5*side,.23,0),Vector3(.198,.50,depth),stone.darkened(.13))
		fit65(t,Vector3(width*.5*side,.49,0),Vector3(.265,.10,depth+.11),stone)
	fit65(t,Vector3(0,.359,0),Vector3(width-.12,.15,depth-.11),Color("#746b58"))
	for j in (6 if low_power else 8):
		var side:float=-1. if j%2==0 else 1.
		var id:String=["shore_leaf","ground_bright","flowers_gold","flowers_wild","evergreen_hedge"][posmod(j+index,5)]
		var dim:=.67+float(posmod(index*9+j*2,4))*.101
		prop(id,t*Vector3((float(j)/6.-.38)*(width-.20),.441,side*.21),Vector3(dim,.57*dim,dim*.70),yaw+j*.62)
	if index%3==0:
		var post:=t*Vector3(0,.52,-depth*.35)
		fit65(t,Vector3(0,1.15,-depth*.35),Vector3(.10,1.32,.11),STEEL65)
		fit65(t,Vector3(0,1.83,-depth*.35),Vector3(1.31,.51,.102),STEEL65)
		fit65(t,Vector3(0,1.829,-depth*.35+.064),Vector3(1.20,.408,.027),BRASS65.darkened(.21))
		label(["BANCHINA NORD","PASSAGGIO MERCI","PORTO / QUARTIERE"][floori(index/3.0)%3],post+Vector3.UP*1.31+t.basis.z*.088,.16,yaw,Color("#f0e2c2"))
	verge_pieces+=1

func fit65(t:Transform3D,p:Vector3,d:Vector3,c:Color)->void:
	box(t*p,d,c,t.basis.get_euler().y)
