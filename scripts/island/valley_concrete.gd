extends "res://scripts/island/marina_art_edge.gd"
## First ordinary frontage when arriving from the county road.
## Buildings sit in a single hardscape connected to the existing road edge.
const Front := preload("res://scripts/island/marina_links.gd")
const CEMENT := preload("res://assets/environment/art_marina/court-stone.jpg")
const SITES := [
	[Vector2(146.1,362.9),Vector2(12.4,10.0),2,"UFFICI DEL RACCORDO",Color("#b7b2a1"),0],
	[Vector2(146.6,380.4),Vector2(15.1,11.3),1,"OFFICINA DELLA VALLE",Color("#a38575"),2],
	[Vector2(147.9,399.1),Vector2(13.9,11.1),2,"CAFFÈ DEL RACCORDO",Color("#93a8a2"),1]]
const EAST := PI*.5
const CREAM_CONCRETE := Color("#d2cdc4")
const SEAMS := Color("#ada59b")
const DARK_TEAL := Color("#517778")
const DRY_CLAY := Color("#aa8c74")

static func attach(region:Node3D,mobile:bool) -> void:
	var work:=new()
	work.land=region
	region.add_child(work)
	work.begin("ValleCityApproach",mobile)
	work.setup_mats()
	work.assemble_valley(mobile)

func assemble_valley(mobile:bool) -> void:
	var pads:=batch_stream()
	var curb:=batch_stream()
	var samples:=PackedVector3Array()
	var built:Array[Dictionary]=[]
	var slab_material:=finish_material(CEMENT,Color("#eee9e2"))
	# Full paved lot, not a few isolated tiles. Shallow graded slopes within
	# the concrete bring the frontage and transit landing up from the shoulder.
	for zi in 33:
		var z:=355.15+float(zi)*1.62
		var zz:=z+1.62
		for xi in 17:
			var x:=137.3+float(xi)*1.47
			var xx:=x+1.47
			var color:=CREAM_CONCRETE.darkened(float(posmod(zi*23+xi*11,7))*.021)
			if xi in [0,16]: color=SEAMS
			if zi in [9,20,29]:color=Color("#b7b1a8")
			quad49(pads,on_grade(x,z),on_grade(xx,z),on_grade(xx,zz),on_grade(x,zz),color)
	for zi in range(33,48):
		var z:=355.15+float(zi)*1.62
		var zz:=z+1.62
		for j in 3:
			var x:=157.75+1.38*float(j)
			quad49(pads,on_grade(x,z),on_grade(x+1.38,z),on_grade(x+1.38,zz),
				on_grade(x,zz),CREAM_CONCRETE if j==1 else SEAMS)
	for z in range(356,432):
		var width:=162.28 if z<409 else 161.89
		var a:=on_grade(width,float(z))
		var b:=on_grade(width,float(z+1))
		quad49(curb,a,b,b-Vector3.UP*.15,a-Vector3.UP*.15,SEAMS)
	node_mesh(pads,"Concrete forecourts and continuous west sidewalk",slab_material,true)
	node_mesh(curb,"Stone verge separating the footway from the boulevard",masonry)
	close_road_gutter(slab_material)
	for index in SITES.size():
		var spec:Array=SITES[index]
		if not viable(spec[0],spec[1]):continue
		var house:=Front.new()
		add_child(house)
		house.land=land
		var site:Vector2=spec[0]
		house.global_position=land.to_global(on_grade(site.x,site.y)+Vector3.UP*.034)
		house.begin("ValleFront_%02d" % index,mobile)
		house.frontage(spec[1],EAST,spec[2],spec[3],spec[4],spec[5])
		house.finish()
		var dim:Vector2=spec[1]
		for edge in [Vector2(0,-dim.x*.5-1.10),Vector2(0,dim.x*.5+1.10),
				Vector2(dim.y*.5+1.10,0),Vector2(-dim.y*.5-1.10,0)]:
			var q:Vector2=site+edge
			samples.append(on_grade(q.x,q.y))
		built.append({"point":site,"style":spec[5]})
		land.record(spec[3],&"edificio",on_grade(site.x,site.y))
		land.day_night_lamp_points.append(on_grade(site.x+dim.y*.5+1.45,site.y+1.9)+Vector3.UP*3.13)
	front_edge_details()
	var route:=PackedVector3Array()
	for q:Vector2 in [Vector2(160.02,356.3),Vector2(160.2,361.0),Vector2(160.12,371.0),
		Vector2(160.05,382.1),Vector2(160.24,391.7),Vector2(160.52,405.9),Vector2(160.20,417.3),Vector2(160.22,430.2)]:
		route.append(on_grade(q.x,q.y))
	set_meta("valle_route",route)
	set_meta("cement_checks",samples)
	set_meta("built_fronts",built)
	land.record("VIA DEL RACCORDO",&"struttura",route[3])
	land.flush()
	finish()

func close_road_gutter(material:StandardMaterial3D) -> void:
	var concrete:=batch_stream()
	for i in range(356,432):
		var z:=float(i)
		var xx:=162.23 if i<409 else 161.84
		var edge:=curb_stop(xx,z)
		var next:=curb_stop(xx,z+1.)
		if minf(edge,next)<xx+.10:continue
		var a:=on_grade(xx,z)+Vector3.UP*.007
		var b:Vector3=land.at(Vector2(edge,z))+Vector3.UP*.025
		var c:Vector3=land.at(Vector2(next,z+1.))+Vector3.UP*.025
		var d:=on_grade(xx,z+1.)+Vector3.UP*.007
		quad49(concrete,a,b,c,d,CREAM_CONCRETE.darkened(.075))
	node_mesh(concrete,"Concrete gutter meets the edge of the carriageway",material)

func curb_stop(x:float,z:float) -> float:
	var p:=x
	for i in 14:
		var next:=p+.16
		if land.is_road_lane(Vector2(next,z),.06):break
		p=next
	return p

func on_grade(x:float,z:float) -> Vector3:
	var tone:=.086+.083*smoothstep(355.1,360.5,z)*(1.-smoothstep(402.3,412.0,z))
	var end:=smoothstep(355.1,357.2,z)*(1.-smoothstep(430.0,433.0,z))
	var perimeter:=minf(clampf((x-137.30)*.60,0.,1.),clampf((162.30-x)*.70,0.,1.))
	return land.at(Vector2(x,z))+Vector3.UP*lerpf(.027,tone,perimeter*end)

func quad49(stream:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color) -> void:
	put_quad(stream,a,b,c,d,Vector2(a.x,a.z)*.35,Vector2(b.x,b.z)*.35,
		Vector2(c.x,c.z)*.35,Vector2(d.x,d.z)*.35,tint)

func viable(q:Vector2,dim:Vector2) -> bool:
	for i in 6:
		for j in 6:
			var p:=q+Vector2((float(j)/5.-.5)*(dim.y+2.7),(float(i)/5.-.5)*(dim.x+2.7))
			if land.point_reserved(p,.10) or land.is_road_lane(p,.45):
				return false
	return true

func front_edge_details() -> void:
	# Two planted islands sit inside the paved forecourt, leaving a clear
	# line behind the curb and a second line to each set of doors.
	for z in [371.95,391.09]:
		var origin:=on_grade(156.31,float(z))
		box(origin+Vector3.UP*.23,Vector3(1.38,.47,3.8),DRY_CLAY,0.)
		solid(origin+Vector3.UP*.23,Vector3(1.36,.46,3.78))
		box(origin+Vector3.UP*.45,Vector3(1.18,.075,3.60),Color("#6b805c"))
		for j in 4:
			prop("evergreen_hedge" if j%2==0 else "flowering_low",
				origin+Vector3(.0,.48,(float(j)-1.5)*.84),Vector3(1.05,.70,.79),float(j)*.41)
	# A withdrawn stop seat under a real roof; posts land outside the
	# through route rather than being clipped into the curb.
	var p:=on_grade(155.22,404.95)
	for z in [-2.30,2.30]:
		var foot:=p+Vector3(-1.06,0,z)
		box(foot+Vector3.UP*1.41,Vector3(.135,2.83,.16),DARK_TEAL)
		solid(foot+Vector3.UP*1.41,Vector3(.137,2.82,.16))
	box(p+Vector3.UP*2.83,Vector3(3.21,.19,4.92),DARK_TEAL)
	box(p+Vector3(-.84,.45,0),Vector3(.43,.17,3.21),DRY_CLAY)
	solid(p+Vector3(-.84,.27,0),Vector3(.46,.51,3.23))
	label("VALLE / RACCORDO",p+Vector3(1.67,2.86,0.),.23,PI*.5)
	land.day_night_lamp_points.append(p+Vector3.UP*2.77)
