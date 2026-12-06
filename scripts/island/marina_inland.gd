extends "res://scripts/island/marina_art_edge.gd"
## Landward Marina: two street walls with different uses and a civic court.
## Positions refer to existing roads; buildings never cover the lane.
const SITES := [
	[Vector2(1377,1100),Vector2(20,12),2.40,5,0,"PANIFICIO DELLA RIVA",Color("#dec2a1")],
	[Vector2(1398,1089),Vector2(16,11),2.51,7,1,"CASE DI VIA DEL SALE",Color("#ce8e7c")],
	[Vector2(1429,990),Vector2(18,11),-.14,4,2,"BIBLIOTECA DEL SALE",Color("#a8c9c0")],
	[Vector2(1486,1049),Vector2(22,10),3.49,5,1,"CORTE DELLE OFFICINE",Color("#d5ab7c")],
	[Vector2(1511,1043),Vector2(17,10),3.34,4,0,"CICLI E RIPARAZIONI",Color("#82b4a9")],
	[Vector2(1516,968),Vector2(16,10),.64,10,3,"LOGGE DELLA MARINA",Color("#96b8cb")],
	[Vector2(1358,987),Vector2(17,11),2.55,7,3,"CASE DEGLI OLMI",Color("#aa9db9")],
]
const QUAY_LINK := [
	Vector2(1414.3,1126.0),Vector2(1412.5,1123.3),Vector2(1410.9,1118.5),
	Vector2(1408.2,1114.1),Vector2(1405.0,1109.5),Vector2(1402.7,1105.3),Vector2(1400.8,1101.3),
]
const INLAND_GREEN := Color("#405f50")
const PORPHYRY := Color("#8e756a")
const PALE_MORTAR := Color("#cabdb0")
const ZINC := Color("#626d6e")

static func attach(region:Node3D,mobile:bool) -> void:
	var work:=new()
	work.name="MarinaInland"
	region.add_child(work)
	work.land=region
	work.mount_inland(mobile)

func mount_inland(mobile:bool) -> void:
	var profiles:Array[Dictionary]=[]
	for index in SITES.size():
		var spec:Array=SITES[index]
		if not footprint_clear(spec[0],spec[1],spec[2]):
			continue
		var b:=new()
		add_child(b)
		b.land=land
		b.setup_mats()
		b.global_position=land.to_global(land.at(spec[0]))
		b.begin("ViaDelSale_%02d" % index,mobile)
		b.glazing=b.batch_stream()
		if spec[4]==2:
			b.salt_library(spec[2])
		elif land.has_meta(&"marina_curated_basin82"):
			var replacements:Array=get_meta("inland_refit_specs82",[])
			replacements.append(spec)
			set_meta("inland_refit_specs82",replacements)
		else:
			if spec[4]==0:
				b.street_building(spec[1],spec[2],spec[3],spec[4],spec[5],spec[6])
			else:
				b.facades(spec[1],spec[2],spec[3],4 if spec[4]==3 else 1,spec[5],spec[6])
				var face:=Vector3(0,0,float(spec[1].y)*.5+1.12).rotated(Vector3.UP,float(spec[2]))
				land.day_night_lamp_points.append(land.to_local(b.to_global(face+Vector3.UP*2.83)))
		b.street_apron(spec[1],spec[2],spec[4])
		var laid:int=b.backstreet_concrete(spec[1],spec[2],index)
		b.node_mesh(b.glazing,"Lit facade windows",b.glass_mat)
		for key in b.surface_batches:
			var surface:Dictionary=b.surface_batches[key]
			b.node_mesh(surface.stream,surface.label,surface.material)
		b.finish()
		var base:Vector3=land.at(spec[0])
		profiles.append({"center":spec[0],"footprint":spec[1],"angle":spec[2],"family":spec[4],"floors":spec[3],"paving":laid})
		land.record(spec[5],&"edificio",base)
	build_civic_walk(mobile)
	build_through_block(profiles)
	land.flush()
	set_meta("inland_profiles",profiles)

# Join the quay to the second row, inside its existing legal pedestrian
# corridor. Keep the landward frontage out of the carriageway.
func build_through_block(profiles:Array[Dictionary]) -> void:
	var strip:=batch_stream()
	var trace:=PackedVector3Array()
	var count:=0
	var course:PackedVector2Array=land.smooth_route(QUAY_LINK,false)
	var travelled:=0.0
	var previous_distance:=0.0
	for i in course.size():
		var centre:Vector2=course[i]
		var side:=course[maxi(i-1,0)].direction_to(course[mini(i+1,course.size()-1)]).orthogonal()
		if i>0:
			previous_distance=travelled
			travelled+=course[i-1].distance_to(centre)
		var follow:=quay_join_height(centre,travelled)
		trace.append(follow)
		if i<1:continue
		var prev:Vector2=course[i-1]
		var prevside:=course[maxi(i-2,0)].direction_to(course[i]).orthogonal()
		for lane in 8:
			var f:float=(float(lane)-4.)*.52
			var ps:=[prev+prevside*f,centre+side*f,centre+side*(f+.52),prev+prevside*(f+.52)]
			var ok:=true
			var pts:=PackedVector3Array()
			for corner_index in ps.size():
				var q:Vector2=ps[corner_index]
				if land.is_road_lane(q,.25) or land.point_reserved(q,.03):
					ok=false
					break
				for d in profiles:
					var v:Vector2=(q-d.center).rotated(d.angle).abs()
					if v.x<float(d.footprint.x)*.5+.09 and v.y<float(d.footprint.y)*.5+.09:
						ok=false
						break
				if not ok:break
				var distance_here:=previous_distance if corner_index in [0,3] else travelled
				pts.append(quay_join_height(q,distance_here))
			if not ok: continue
			var tone:=Color("#e0cdb3").darkened(float(posmod(i+lane,7))*.023)
			if lane in [0,7]:tone=Color("#9dafab")
			put_quad(strip,pts[0],pts[3],pts[2],pts[1],Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,tone)
			count+=1
	if count>0:node_mesh(strip,"Through-block public pavement from the quay",quay_mat,true)
	set_meta("quay_link",trace)
	set_meta("quay_link_tiles",count)

func quay_join_height(q:Vector2,distance_along:float) -> Vector3:
	var h:float=float(land.ground(q))+.172
	# Meet the existing 1.53 m terrace above its landward edge, then
	# touch down gradually across the residual slope.
	var finish:=smoothstep(1.0,12.0,distance_along)
	return Vector3(q.x,lerpf(maxf(1.57,h),h,finish),q.y)


func footprint_clear(q:Vector2,dims:Vector2,yaw:float) -> bool:
	for i in 7:
		for j in 5:
			var p:=q+Vector2((float(i)/6.-.5)*(dims.x+1.6),(float(j)/4.-.5)*(dims.y+1.6)).rotated(-yaw)
			if land.point_reserved(p,.10) or land.is_road_lane(p,1.0) or land.ground(p)<.77:
				return false
	return true

# Each elevation is relative to the district's actual terrain. The east
# passage and the old square remain at their original level.
const COURT_ROWS := [
	Vector3(1427.1,1430.0,992.78),Vector3(1426.8,1430.8,995.8),
	Vector3(1411.5,1437.0,997.0),Vector3(1407.5,1437.0,1000.0),
	Vector3(1405.0,1437.2,1004.0),Vector3(1402.2,1436.5,1009.0),
	Vector3(1398.8,1428.8,1013.0),Vector3(1397.0,1419.2,1016.0),
	Vector3(1396.8,1411.6,1018.3)]
const GRADE_Z := [992.78,995.8,997.0,998.0,1002.0,1002.24,1006.0,1006.24,1010.0,1010.24,1013.0,1018.3]
const GRADE_H := [.235,.255,.34,.42,.42,.26,.26,.15,.15,.05,.05,.02]
const PAVING := Color("#e6d6bd")
const TRAVERTINE := Color("#e6cca7")
const SALT_TEAL := Color("#527b80")

func rise(x:float,z:float) -> float:
	var middle:=.021
	for i in range(1,GRADE_Z.size()):
		if z<=float(GRADE_Z[i]):
			middle=lerpf(GRADE_H[i-1],GRADE_H[i],inverse_lerp(GRADE_Z[i-1],GRADE_Z[i],z))
			break
	var ramp:=clampf(.42-(z-998.)*.0184,.025,.42) if z>=998. else middle
	var smooth_lane:=1.-smoothstep(1.05,2.1,absf(x-(1418.7+(1014.-z)*.24)))
	var grade:=lerpf(middle,ramp,smooth_lane)
	var row:=court_radius(z)
	var edge:=minf(x-row.x,row.y-x)
	var rim:=lerpf(1.0,2.8,smoothstep(995.7,997.2,z))
	return lerpf(.026,grade,smoothstep(0.,rim,edge))

func court_radius(z:float) -> Vector2:
	for i in range(1,COURT_ROWS.size()):
		var from:Vector3=COURT_ROWS[i-1]
		var to:Vector3=COURT_ROWS[i]
		if z<=to.z:
			return Vector2(from.x,from.y).lerp(Vector2(to.x,to.y),clampf(inverse_lerp(from.z,to.z,z),0.,1.))
	return Vector2(COURT_ROWS[-1].x,COURT_ROWS[-1].y)

func court_pt(x:float,z:float) -> Vector3:
	var p:Vector3=land.at(Vector2(x,z))
	return p+Vector3.UP*rise(x,z)

func palette_for(x:float,z:float) -> Color:
	var span:=court_radius(z)
	var edge:=minf(x-span.x,span.y-x)
	if edge<.46:return Color("#6a7c7c")
	var joint:=minf(absf(z-1002.14),minf(absf(z-1006.14),absf(z-1010.14)))
	if joint<.34:return Color("#ad8d72")
	if edge<1.17:return Color("#dfcdb1")
	if absf(x-(1418.7+(1014.-z)*.24))<1.05:return Color("#f0dec0")
	var index:=posmod(floori(x*1.65)*13+floori(z*1.17)*17,7)
	return PAVING.darkened(float(index)*.026)

func build_civic_walk(mobile:bool) -> void:
	setup_mats()
	begin("SaltLibrarySquare",mobile)
	name="MarinaInland"
	var fabric:=batch_stream()
	var zs:Array[float]=[]
	for i in range(1,GRADE_Z.size()):
		var s:float=GRADE_Z[i-1]
		var e:float=GRADE_Z[i]
		var parts:=ceili((e-s)/.64)
		for j in parts: zs.append(lerpf(s,e,float(j)/float(parts)))
	zs.append(1018.3)
	var triangles:=0
	var min_h:=INF
	var max_h:=-INF
	for j in range(1,zs.size()):
		var z:=zs[j-1]
		var nz:=zs[j]
		var near:=court_radius(z)
		var far:=court_radius(nz)
		for i in 58:
			var u:=float(i)/58.
			var v:=float(i+1)/58.
			var p:=court_pt(lerpf(near.x,near.y,u),z)
			var q:=court_pt(lerpf(near.x,near.y,v),z)
			var r:=court_pt(lerpf(far.x,far.y,v),nz)
			var s:=court_pt(lerpf(far.x,far.y,u),nz)
			var m:=(p+q+r+s)*.25
			# The exact survey is respected. No pavement reaches a driving lane.
			if land.is_road_lane(Vector2(m.x,m.z),.14):
				continue
			var tint:=palette_for(m.x,m.z)
			put_quad(fabric,p,q,r,s,Vector2(p.x,p.z)*.30,Vector2(q.x,q.z)*.30,
				Vector2(r.x,r.z)*.30,Vector2(s.x,s.z)*.30,tint)
			triangles+=2
			min_h=minf(min_h,m.y)
			max_h=maxf(max_h,m.y)
	var court_mat:=finish_material(preload("res://assets/environment/art_marina/court-stone.jpg"),Color("#e9e2d7"))
	node_mesh(fabric,"Continuous three-terrace stone court and gradual crossing",court_mat,true)
	set_meta("court_surface",{"triangles":triangles,"rise":max_h-min_h})
	add_civic_canopy(mobile)
	landscaped_court(Vector2(1377,996),Vector2(12.,6.2),-.46,0)
	landscaped_court(Vector2(1443,1024),Vector2(13.0,6.1),-.29,1)
	landscaped_court(Vector2(1470,1023),Vector2(13.6,6.3),-.19,2)
	var route:=PackedVector3Array()
	for q:Vector2 in [Vector2(1400.9,1016.4),Vector2(1407,1014.7),Vector2(1418.6,1013.5),
		Vector2(1420.1,1009.4),Vector2(1421.1,1004.3),Vector2(1422.3,999.5),
		Vector2(1427.9,998.1),Vector2(1432,1004),Vector2(1435,1014),Vector2(1440,1018),
		Vector2(1451,1021),Vector2(1457,1028)]:
		route.append(court_pt(q.x,q.y) if q.y<1018.3 and q.x<court_radius(q.y).y else land.at(q))
	add_old_sidewalk_join()
	land.record("PIAZZA DEL SALE",&"struttura",route[3])
	set_meta("inland_walk",route)
	finish()

func add_old_sidewalk_join() -> void:
	# Continue the terrace paving around the corner of the original market lot.
	var path:=[Vector2(1433.8,1009),Vector2(1435,1014),Vector2(1440,1018),
		Vector2(1451,1021),Vector2(1457,1028)]
	var join:=batch_stream()
	var rims:Array[Vector3]=[]
	for i in path.size():
		var a:Vector2=path[maxi(i-1,0)]
		var b:Vector2=path[mini(i+1,path.size()-1)]
		var d:=a.direction_to(b)
		rims.append(Vector3(-d.y,0,d.x)*1.27)
	for i in range(1,path.size()):
		var a:Vector3=land.at(path[i-1])+Vector3.UP*.021
		var b:Vector3=land.at(path[i])+Vector3.UP*.021
		for j in 3:
			var t:=float(j)/3.*2.-1.
			var u:=float(j+1)/3.*2.-1.
			put_quad(join,a+rims[i-1]*t,b+rims[i]*t,b+rims[i]*u,a+rims[i-1]*u,
				Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,
				PAVING if j==1 else PORPHYRY)
	node_mesh(join,"Existing market sidewalk approach",quay_mat)

func add_civic_canopy(_mobile:bool) -> void:
	# A shaded market/loggia on the side of the court, not on the through-line.
	var frame:=Transform3D(Basis(Vector3.UP,-.14),court_pt(1410.4,1003.0))
	for x in [-3.75,3.75]:
		for z in [-1.57,1.57]:
			var p:=frame*Vector3(x,0,z)
			var ground:=court_pt(p.x,p.z)
			var high:=frame.origin.y+3.16
			box(Vector3(p.x,(ground.y+high)*.5,p.z),Vector3(.34,high-ground.y,.34),SALT_TEAL,-.14)
			solid(Vector3(p.x,(ground.y+high)*.5,p.z),Vector3(.34,high-ground.y,.34),-.14)
			box(ground+Vector3.UP*.15,Vector3(.67,.33,.67),TRAVERTINE,-.14)
	for i in 13:
		var x:=(float(i)-6.)*.63
		box(frame*Vector3(x,3.17,0.),Vector3(.28,.29,4.0),Color("#a57f56"),-.14,true,197.)
	for z in [-1.62,1.62]:
		box(frame*Vector3(0,3.05,z),Vector3(8.22,.36,.25),SALT_TEAL,-.14,true,197.)
	var seat:=court_pt(1409.8,1002.17)
	box(seat+Vector3.UP*.43,Vector3(4.62,.16,.50),Color("#9a6748"),-.14,true)
	box(seat+Vector3(-1.72,.21,0),Vector3(.32,.44,.49),TRAVERTINE,-.14)
	box(seat+Vector3(1.72,.21,0),Vector3(.32,.44,.49),TRAVERTINE,-.14)
	solid(seat+Vector3.UP*.25,Vector3(4.62,.50,.52),-.14)
	land.day_night_lamp_points.append(Vector3(seat.x,frame.origin.y+2.80,seat.z+.10))
	var planter:=court_pt(1405.9,1009.0)
	var other:=court_pt(1427.2,1002.9)
	for spec in [[planter,Vector3(4.4,.62,2.25)],[other,Vector3(3.2,.40,1.90)]]:
		var loc:Vector3=spec[0]
		var size:Vector3=spec[1]
		box(loc+Vector3.UP*size.y*.5,size,TRAVERTINE,-.26,true)
		solid(loc+Vector3.UP*size.y*.5,size,-.26)
		box(loc+Vector3.UP*(size.y+.035),Vector3(size.x-.30,.07,size.z-.22),INLAND_GREEN,-.26)
		for z in [-.5,.51]:
			prop("flowering_low",loc+Vector3(.66,size.y,z),Vector3(1.1,.64,.70),0.)
		prop("maple_04" if size.x>4. else "birch_04",loc+Vector3.UP*size.y,Vector3(5.6,6.9,5.4),-.14,true,195.)
		solid(loc+Vector3.UP*(size.y+.80),Vector3(.37,1.60,.37))
		land.day_night_lamp_points.append(Vector3(loc.x-1.42,loc.y+3.38,loc.z+.65))

func landscaped_court(q:Vector2,dims:Vector2,yaw:float,pattern:int) -> void:
	if not footprint_clear(q,dims,yaw):
		return
	var bed:=batch_stream()
	var frame:=Transform3D(Basis(Vector3.UP,yaw),land.at(q))
	for step in 12:
		var s:=TAU*float(step)/12.
		var e:=TAU*float(step+1)/12.
		var a:=Vector3(cos(s)*dims.x*.5,0.,sin(s)*dims.y*.5)
		var b:=Vector3(cos(e)*dims.x*.5,0.,sin(e)*dims.y*.5)
		var inner_a:=a*.74
		var inner_b:=b*.74
		var low_a:=ground_court(frame,a,.06)
		var low_b:=ground_court(frame,b,.06)
		var high_a:=ground_court(frame,inner_a,.25)
		var high_b:=ground_court(frame,inner_b,.25)
		put_quad(bed,low_a,low_b,high_b,high_a,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,PALE_MORTAR)
		var center:=ground_court(frame,Vector3.ZERO,.21)
		put_quad(bed,high_a,high_b,center,center,Vector2.ZERO,Vector2.RIGHT,Vector2(.6,.65),Vector2(.6,.65),INLAND_GREEN)
	node_mesh(bed,"Planted crescent %s" % pattern,quay_mat,true)
	for j in 3:
		var loc:=Vector3(float(j-1)*dims.x*.225,0.,(.59 if j%2==0 else -.76))
		var p:=ground_court(frame,loc,.22)
		var key:String=["maple_04","birch_04","maple_05"][(pattern+j)%3]
		if pattern!=1:
			prop(key,p,Vector3(5.3+float(j)*.42,6.1+float(j)*.59,5.4),yaw+float(j),true,215.)
			solid(p+Vector3.UP*.89,Vector3(.34,1.78,.34),0.)
		for side in [-1,1]:
			var bush:=ground_court(frame,loc+Vector3(.32,0,float(side)*1.12),.20)
			prop("flowering_low" if (j+pattern)%3==0 else "hedge_broad",bush,Vector3(1.48,.63,1.05),yaw,false,94.)
	if pattern==1:
		for q0:Vector2 in [Vector2(1439.85,1025.18),Vector2(1446.42,1025.76)]:
			var trunk:Vector3=land.at(q0)+Vector3.UP*1.12
			solid(trunk,Vector3(.59,1.83,.59),0.)
	for j in [-1,1]:
		var place:=ground_court(frame,Vector3(float(j)*dims.x*.20,0.,dims.y*.37),.14)
		prop("street_seat",place,Vector3(2.15,.85,.58),yaw+PI,false,100.)
	land.record("GIARDINI DI VIA DEL SALE" if pattern==0 else "CORTE VERDE",&"struttura",frame.origin)

func ground_court(t:Transform3D,p:Vector3,offset:float) -> Vector3:
	var w:=t*p
	return land.at(Vector2(w.x,w.z))+Vector3.UP*offset

func street_apron(dim:Vector2,yaw:float,family:int) -> void:
	var paver:=batch_stream()
	var curb:=batch_stream()
	var walked:=0.0
	var pieces:=0
	for face in 4:
		var angle:=yaw+PI*.5*float(face)
		var basis:=Basis(Vector3.UP,angle)
		var width:float=dim.x if face%2==0 else dim.y
		var deep:float=dim.y if face%2==0 else dim.x
		var start:=deep*.5+.02
		var end:=start+(2.36 if face==0 else 1.68)
		for j in ceili((width+.8)/.76):
			var count:=float(ceili((width+.8)/.76))
			var x:=lerpf(-(width+.8)*.5,(width+.8)*.5,float(j)/count)
			var xx:=lerpf(-(width+.8)*.5,(width+.8)*.5,float(j+1)/count)
			var edge:=basis*Vector3((x+xx)*.5,0,end)
			var world_edge:=land.to_local(to_global(edge))
			var site:=Vector2(world_edge.x,world_edge.z)
			if land.is_road_lane(site,.24) or land.point_reserved(site,.10):
				continue
			# The library plaza is itself the sidewalk in front of this face.
			if family==2 and face==0:
				continue
			var height:=.124
			var out_height:=.106
			var a:=basis*Vector3(x,height,start)
			var b:=basis*Vector3(xx,height,start)
			var c:=basis*Vector3(xx,out_height,end)
			var d:=basis*Vector3(x,out_height,end)
			var tone:=PAVING.lightened(float(posmod(j*23+face*13,5))*.023)
			put_quad(paver,a,b,c,d,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,tone)
			put_quad(curb,d,c,c-Vector3.UP*.13,d-Vector3.UP*.13,
				Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,TRAVERTINE)
			pieces+=1
			if face==0: walked+=xx-x
	# Some side property lines are close to neighbouring buildings; a
	# clipped curb leaves the original circulation open rather than blocking it.
	if pieces>0: node_mesh(paver,"Frontage paving and tied thresholds",quay_mat,true)
	if pieces>0: node_mesh(curb,"Stone curb along the street edge",masonry)
	set_meta("walkable_front_m",walked)

# Wrap existing strips outwards towards the road, checking all four
# corners of each band. No sidewalk starts or ends inside a drive lane.
func backstreet_concrete(dim:Vector2,yaw:float,index:int) -> int:
	var surface_mesh:=batch_stream()
	var made:=0
	var radius:=.61
	for side in 4:
		if side==0 and index==2:continue
		var b:=Basis(Vector3.UP,yaw+float(side)*PI*.5)
		var width:=dim.x if side%2==0 else dim.y
		var depth:=dim.y if side%2==0 else dim.x
		var start:=depth*.5+(2.31 if side==0 else 1.63)
		var count:=ceili((width+.8)/1.13)
		for j in count:
			var x:=lerpf(-(width+.8)*.5,(width+.8)*.5,float(j)/count)
			var nx:=lerpf(-(width+.8)*.5,(width+.8)*.5,float(j+1)/count)
			for k in 6:
				var z:=start+float(k)*radius
				var pts:=PackedVector3Array()
				var legal:=true
				for corner in [Vector2(x,z),Vector2(nx,z),Vector2(nx,z+radius),Vector2(x,z+radius)]:
					var v:=b*Vector3(corner.x,0,corner.y)
					var w:=land.to_local(to_global(v))
					var q:=Vector2(w.x,w.z)
					if land.is_road_lane(q,.40) or land.point_reserved(q,.10) or land.ground(q)<.80:
						legal=false
						break
					var local:=to_local(land.to_global(land.at(q)))
					var lift:=lerpf(.113,.048,smoothstep(0.,3.0,float(k)*radius))
					pts.append(Vector3(local.x,local.y+lift,local.z))
				if not legal:break
				var tone:=Color("#d5c3a9").lerp(Color("#b4b1a3"),float(posmod(j*2+k+index,5))*.12)
				if k==5:tone=tone.darkened(.11)
				put_quad(surface_mesh,pts[0],pts[1],pts[2],pts[3],Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,tone)
				made+=1
	if made>0:node_mesh(surface_mesh,"Continuous municipal sidewalk beside the frontage",quay_mat)
	return made

func salt_library(yaw:float) -> void:
	var frame:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	# Two masonry wings beside a narrow glass stair tower. The real open
	# colonnade is south of the entrance and is not included in the box collider.
	var halls:Array=[
		[Vector3(-4.3,0.,-.45),Vector2(7.7,9.3),9.35,Color("#d8ab7d"),1],
		[Vector3(4.34,0.,-.70),Vector2(7.75,8.8),12.07,Color("#d3af88"),0],
		[Vector3(.0,0.,-1.10),Vector2(4.05,7.3),13.11,Color("#a3a89a"),2],
	]
	for hall in halls:
		library_hall(frame,hall[0],hall[1],hall[2],hall[3],hall[4],yaw)
	var side_pier:=frame*Vector3(-7.74,0,5.45)
	for x in [-7.65,-4.65,-1.65,1.35,4.35,7.35]:
		var place:=frame*Vector3(x,0.,6.21)
		var foot:=Vector3(place.x,.24,place.z)
		box(foot+Vector3.UP*1.50,Vector3(.26,3.0,.31),SALT_TEAL,yaw)
		solid(foot+Vector3.UP*1.50,Vector3(.26,3.0,.31),yaw)
		box(foot+Vector3.UP*.085,Vector3(.53,.19,.55),TRAVERTINE,yaw)
		box(foot+Vector3.UP*2.85,Vector3(.48,.16,.51),TRAVERTINE,yaw)
	land.day_night_lamp_points.append(land.to_local(to_global(side_pier+Vector3.UP*2.78)))
	land.day_night_lamp_points.append(land.to_local(to_global(frame*Vector3(6.7,2.77,5.68))))
	box(frame*Vector3(0,3.294,5.04),Vector3(16.0,.29,3.24),TRAVERTINE,yaw,true,245.)
	box(frame*Vector3(0,3.50,5.27),Vector3(16.10,.17,3.31),SALT_TEAL,yaw,true,245.)
	# Front face with an inset door and a lintel above the colonnade.
	var front:=Transform3D(frame.basis,frame*Vector3(0,0,2.63))
	pane(front*Vector3(0,1.66,.08),Vector2(2.42,2.59),yaw)
	box(front*Vector3(0,1.66,.145),Vector3(.085,2.60,.10),TRAVERTINE,yaw)
	box(front*Vector3(0,3.91,.083),Vector3(6.65,.53,.23),SALT_TEAL,yaw)
	label("BIBLIOTECA DEL SALE",front*Vector3(0,3.91,.21),.296,yaw)

func library_hall(frame:Transform3D,local:Vector3,dims:Vector2,h:float,tone:Color,kind:int,yaw:float) -> void:
	var origin:=frame*local
	# The two wings terminate before the taller, narrower stair lantern.
	solid(origin+Vector3.UP*(h*.5-.1),Vector3(dims.x,h+.2,dims.y),yaw)
	for side in 4:
		var ang:=yaw+PI*.5*side
		var b:=Basis(Vector3.UP,ang)
		var w:=dims.x if side%2==0 else dims.y
		var depth:=dims.y if side%2==0 else dims.x
		var f:=Transform3D(b,origin+b*Vector3(0,0,depth*.5))
		skin(f*Vector3(0,h*.5-.17,0),Vector2(w,h+.27),false,ang,masonry,
			"Salt plaster and warm stone",tone,Vector2(w/4.7,h/5.))
		box(f*Vector3(0,.27,.11),Vector3(w,.56,.23),ZINC,ang)
		if kind==2:
			if side in [0,2]:
				pane(f*Vector3(0,h*.57,.09),Vector2(w*.59,h*.62),ang)
				for k in range(1,7):
					box(f*Vector3(0,h*.27+float(k)*(h*.61/7.),.168),Vector3(w*.67,.076,.13),ZINC,ang,false)
				for x in [-w*.32,0.,w*.32]:
					box(f*Vector3(x,h*.58,.18),Vector3(.126,h*.63,.19),TRAVERTINE,ang)
			continue
		var floors:=3 if kind==1 else 4
		for i in floors:
			var yy:=1.77+float(i)*2.71
			var branches:=3 if w>8.0 else 2
			var pitch:=w/float(branches)
			for k in branches:
				var pos:float=(float(k)+.5)*pitch-w*.5
				# Distinct bands of deep timber and terracotta, not a repeated window picture.
				var pane_size:=Vector2(pitch*(.66 if kind==1 else .53),1.85 if i==0 else (1.34 if kind==1 else 1.53))
				var z0:=.18
				pane(f*Vector3(pos,yy,z0),pane_size,ang)
				for n in [-1,1]:
					box(f*Vector3(pos+float(n)*pane_size.x*.52,yy,.17),Vector3(.13,pane_size.y+.14,.24),
						ZINC if kind==1 else TRAVERTINE,ang)
				box(f*Vector3(pos,yy+pane_size.y*.53,.22),Vector3(pane_size.x+.21,.13,.43),TRAVERTINE,ang)
				box(f*Vector3(pos,yy-pane_size.y*.53,.21),Vector3(pane_size.x+.23,.11,.48),TRAVERTINE,ang)
				if kind==0 and i>0 and side in [0,3]:
					box(f*Vector3(pos-pitch*.39,yy,.245),Vector3(.19,2.20,.35),SALT_TEAL,ang)
			if i in [0,2]:
				box(f*Vector3(0,yy+1.17,.145),Vector3(w+.20,.16,.32),TRAVERTINE,ang,true,225.)
	box(origin+Vector3.UP*(h+.10),Vector3(dims.x+.42,.29,dims.y+.44),ZINC,yaw,true,260.)
	var rear:=frame.basis*Vector3(0,h+.66,-dims.y*.20)
	box(origin+rear,Vector3(dims.x*.75,.95,dims.y*.43),
		SALT_TEAL if kind==2 else tone.darkened(.17),yaw,true,251.)

func street_building(dim:Vector2,yaw:float,storeys:int,shape:int,copy:String,tone:Color) -> void:
	var frame:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	var lobby:=3.88
	var story:=2.91
	var height:=lobby+float(storeys-1)*story
	var crown:=dim*Vector2(.95,.90)
	var cap_color:Color=Color("#4c8890") if shape==0 else (Color("#916050") if shape==1 else ZINC)
	var top_deck:=height
	var top_floor:=storeys-1
	solid(frame*Vector3(0,lobby*.5-.24,0),Vector3(dim.x,lobby+.48,dim.y),yaw)
	if shape==3:
		solid(frame*Vector3(0.,lobby+float(storeys-2)*story*.5,-.35),Vector3(crown.x,float(storeys-2)*story,crown.y),yaw)
		solid(frame*Vector3(.34,height-story*.5,-.80),Vector3(crown.x*.69,story,crown.y*.78),yaw)
		box(frame*Vector3(0,height-story-.05,-.35),Vector3(crown.x+.25,.22,crown.y+.33),PALE_MORTAR,yaw,true,245.)
	else:
		solid(frame*Vector3(0.,lobby+float(storeys-1)*story*.5,-.35),Vector3(crown.x,float(storeys-1)*story,crown.y),yaw)
	for face in 4:
		var angle:=yaw+PI*.5*float(face)
		var basis:=Basis(Vector3.UP,angle)
		var w:=dim.x if face%2==0 else dim.y
		var d:=dim.y if face%2==0 else dim.x
		var facade:=Transform3D(basis,basis*Vector3(0,0,d*.5))
		skin(facade*Vector3(0,lobby*.5-.28,0),Vector2(w,lobby+.56),false,angle,masonry,"Workshop plinth",tone.darkened(.16),Vector2(w/4.5,1.25))
		box(facade*Vector3(0,.29,.12),Vector3(w,.56,.25),ZINC,angle)
		box(facade*Vector3(0,lobby-.12,.19),Vector3(w+.20,.22,.48),PALE_MORTAR,angle,true,190.)
		var bays:=maxi(2,roundi(w/(4.7 if shape==0 else 3.3)))
		var pitch:=w/float(bays)
		for j in bays:
			var xx:float=(float(j)+.5)*pitch-w*.5
			var door:=face==0 and j==bays/2
			fit_window(facade,xx,1.79,Vector2(pitch*.68,2.50 if door else 1.98),angle,true)
			if shape==1 and j%2==0:
				arc_trim(facade,xx,pitch*.34,2.22,angle)
			if door:
				box(facade*Vector3(xx,.14,.53),Vector3(pitch*.75,.25,1.08),PALE_MORTAR,angle)
		if face==0:
			var awning:Color=INLAND_GREEN if shape==0 else cap_color
			var canopy:=1.36
			box(facade*Vector3(0,2.97,canopy*.39),Vector3(w*.84,.20,canopy),awning,angle,true,180.)
			for j in [-1,1]:
				box(facade*Vector3(float(j)*w*.40,1.47,canopy*.85),Vector3(.13,2.95,.13),ZINC,angle)
			box(facade*Vector3(0,lobby-.55,.28),Vector3(w*.80,.39,.19),awning,angle)
			label(copy,facade*Vector3(0,lobby-.54,.39),.25,angle)
			land.day_night_lamp_points.append(land.to_local(to_global(facade*Vector3(w*.30,3.12,canopy*.78))))
		for floor_index in range(1,storeys):
			var loft:=shape==3 and floor_index==top_floor
			var dims:=crown*Vector2(.69,.78) if loft else crown
			var this_w:=dims.x if face%2==0 else dims.y
			var this_d:=dims.y if face%2==0 else dims.x
			var center:=frame*Vector3(.34 if loft else 0.,0,-.80 if loft else -.35)
			var upstairs:=Transform3D(basis,center+basis*Vector3(0,0,this_d*.5))
			var yy:=lobby+(float(floor_index)-.5)*story
			# One grounded skin per floor; neither glass nor trim is coplanar with it.
			skin(upstairs*Vector3(0,yy,0),Vector2(this_w,story),false,angle,
				terra_mat if shape==1 and face in [0,3] else masonry,
				"Painted masonry and old brick",tone.lightened(.20),Vector2(this_w/4.3,.86))
			var windows:=maxi(2,roundi(this_w/(2.8 if shape==1 else 3.6)))
			var rhythm:=this_w/float(windows)
			for bay in windows:
				var xx:=((float(bay)+.5)-float(windows)*.5)*rhythm
				var opening:=Vector2(rhythm*.49,1.63 if shape!=0 else 1.34)
				fit_window(upstairs,xx,yy,opening,angle,false)
				if shape==1:
					for side in [-1,1]:
						box(upstairs*Vector3(xx+float(side)*opening.x*.67,yy,.17),Vector3(.34,opening.y,.13),INLAND_GREEN,angle,false)
				elif shape==3 and face in [0,1] and (bay+floor_index)%2==0:
					box(upstairs*Vector3(xx,yy-1.05,.51),Vector3(opening.x+.51,.21,1.14),PALE_MORTAR,angle,true)
					box(upstairs*Vector3(xx,yy-.67,1.01),Vector3(opening.x+.39,.52,.09),ZINC,angle)
			if floor_index==top_floor:
				box(upstairs*Vector3(0,yy+story*.47,.11),Vector3(this_w+.17,.20,.27),PALE_MORTAR,angle,true,222.)
	var roof_dims:=crown*Vector2(.69,.78) if shape==3 else crown
	var rear:=-.80 if shape==3 else -.35
	var xoff:=.34 if shape==3 else 0.
	# Flat roof terraces and a different rooftop utility volume keep the
	# silhouette coastal-modern without erasing the workshop at grade.
	coast_slab(frame*Vector3(xoff,top_deck+.11,rear),Vector3(roof_dims.x+.76,.30,roof_dims.y+.79),yaw,PALE_MORTAR)
	for side in [-1,1]:
		box(frame*Vector3(xoff,top_deck+.38,rear+float(side)*roof_dims.y*.49),Vector3(roof_dims.x+.25,.38,.16),cap_color,yaw,true,232.)
	box(frame*Vector3(xoff-roof_dims.x*.23,top_deck+.62,rear-.93),Vector3(roof_dims.x*.33,1.04,roof_dims.y*.40),tone.darkened(.16),yaw,true,224.)
