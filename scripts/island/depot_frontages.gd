extends "res://scripts/island/marina_art_edge.gd"
## Reconnect the working sheds to the existing public route toward the studios.
const CONCRETE_ATLAS := preload("res://assets/environment/art_marina/court-stone.jpg")
const COLD := Color("#b2b1aa")
const WARM := Color("#bca995")
const TRACK := Color("#818784")
const YELLOW := Color("#dcb26e")
const SLATE := Color("#46595c")
const TILES := Color("#9f6b56")
const SHELL_POINTS := [Vector2(-618,544),Vector2(-579.1226,544.6296),Vector2(-544.7937,541.9349)]
const CERTIFY := [
	Vector2(-632.2,544),Vector2(-604.1,544),Vector2(-618,532.9),Vector2(-618,555.1),
	Vector2(-592.7,545),Vector2(-569.25,545),Vector2(-579,532.8),Vector2(-579,556.95),
	Vector2(-552.8,540),Vector2(-531.0,541.2),Vector2(-543.7,531.4),Vector2(-544.6,554.2),
]
const ROUTE := [
	Vector2(-633.3,559.4),Vector2(-623.2,559.4),Vector2(-610.2,559.4),
	Vector2(-599.7,559.1),Vector2(-588.5,558.85),Vector2(-574.5,558.75),
	Vector2(-568.4,558.75),Vector2(-554.5,558.75),Vector2(-552.1,556.72),
	Vector2(-542.9,556.71),Vector2(-535.6,556.80),
	Vector2(-530,559),Vector2(-524,554.9),Vector2(-517.5,550.45),
]
static func attach(region:Node3D,mobile:bool) -> void:
	var work:=new()
	work.land=region
	region.add_child(work)
	work.begin("DepotFrontages",mobile)
	work.setup_mats()
	work.install_depot()

func pave(q:Vector2) -> Vector3:
	var z:=q.y
	var foot:=smoothstep(554.0,557.2,z)*(1.-smoothstep(560.5,564.5,z))
	var end:=smoothstep(-636.,-632.0,q.x)*(1.-smoothstep(-529.,-524.5,q.x))
	# Slope down to the road on both sides, rather than a curb the player
	# cannot step onto on the way back from the painted crossing.
	var road_center:=-561.15-.075*(z-559.0)
	var ramp:=smoothstep(4.8,8.1,absf(q.x-road_center))
	var influence:=smoothstep(553.55,557.0,z)
	return land.at(q)+Vector3.UP*(.012+(.108+foot*.087)*end*lerpf(1.,ramp,influence))

func install_depot() -> void:
	var skin:=finish_material(CONCRETE_ATLAS,Color("#e4e0d9"))
	var cement_mesh:=batch_stream()
	var pedestrian_mesh:=batch_stream()
	var painted:=batch_stream()
	for i in 112:
		var x:=-636.+float(i)
		for j in 35:
			var z:=528.0+float(j)
			# One apron with functional bays, leaving the intersecting asphalt intact.
			# Reduce the back footprint near the joint with the old east approach.
			if x>-535. and z<535.:continue
			if x>-529. and z<547.:continue
			if land.is_road_lane(Vector2(x+.5,z+.5),-.13):continue
			var a:=pave(Vector2(x,z))
			var b:=pave(Vector2(x+1.,z))
			var c:=pave(Vector2(x+1.,z+1.))
			var d:=pave(Vector2(x,z+1.))
			if j>=29:
				var tint:=WARM.darkened(float(posmod(i+11*j,9))*.015)
				if j in [29,33]: tint=TRACK.lightened(.11)
				add_quad(pedestrian_mesh,a,b,c,d,tint)
			else:
				var bay:=i<34 or (i>52 and i<70)
				var tint:Color=(COLD if bay else TRACK.lightened(.04)).darkened(float(posmod(i*2+(j/3)*3,7))*.014)
				if j%7==0 or i%11==0: tint=tint.darkened(.055)
				add_quad(cement_mesh,a,b,c,d,tint)
	node_mesh(cement_mesh,"Concrete around front rear and sides",skin,true)
	node_mesh(pedestrian_mesh,"Separate workers sidewalk",skin,true)
	# Paint stays on asphalt: no barrier or raised curb in either lane.
	for i in 10:
		var x:=-568.8+1.41*float(i)
		if not land.is_road_lane(Vector2(x+.27,558.74),-.22):continue
		mark(painted,Rect2(x,557.51,.64,2.50),Color("#ddd5bb"),true)
	landmarks(painted)
	transfer_yard(skin,painted)
	node_mesh(painted,"Crossing and marked loading areas",skin)
	var good:=PackedVector3Array()
	var people:=PackedVector2Array()
	for q:Vector2 in ROUTE:
		var p:=pave(q)
		if q.x>=-530.:p=land.at(q)+Vector3.UP*.19
		good.append(p)
		people.append(q)
	land.walking_routes.append(people)
	set_meta("depot_route",good)
	var floor_samples:=PackedVector3Array()
	for q:Vector2 in CERTIFY: floor_samples.append(pave(q))
	set_meta("depot_floor",floor_samples)
	set_meta("shed_centres",SHELL_POINTS)
	land.record("MARCIAPIEDE DEI CAPANNONI",&"struttura",good[4])
	land.flush()
	finish()

func add_quad(stream:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color) -> void:
	put_quad(stream,a,b,c,d,Vector2(a.x,a.z)*.36,Vector2(b.x,b.z)*.36,
		Vector2(c.x,c.z)*.36,Vector2(d.x,d.z)*.36,tint)

func mark(stream:SurfaceTool,bounds:Rect2,tint:Color,road:=false) -> void:
	var corners:=PackedVector3Array()
	for q:Vector2 in [bounds.position,Vector2(bounds.end.x,bounds.position.y),bounds.end,Vector2(bounds.position.x,bounds.end.y)]:
		corners.append(land.at(q)+Vector3.UP*.125 if road else pave(q)+Vector3.UP*.008)
	add_quad(stream,corners[0],corners[1],corners[2],corners[3],tint)

func landmarks(painted:SurfaceTool) -> void:
	# Two distinct kinds of working frontage: the west dock still takes deliveries;
	# further east the existing shed gets a narrow carts-and-returns frontage.
	for dock in [-618.,-579.0]:
		var x:=float(dock)
		for side in [-1.,1.]:
			mark(painted,Rect2(x+float(side)*5.05,551.3,.14,4.2),YELLOW)
		mark(painted,Rect2(x-5.0,555.20,10.15,.16),YELLOW)
	var start:=pave(Vector2(-618.,555.15))
	box(start+Vector3.UP*4.63,Vector3(10.91,.29,3.52),SLATE)
	for side in [-1.,1.]:
		var foot:=pave(Vector2(-618.+float(side)*5.12,556.18))
		box(foot+Vector3.UP*2.35,Vector3(.22,4.69,.25),SLATE)
		solid(foot+Vector3.UP*2.35,Vector3(.22,4.69,.25))
		box(foot+Vector3.UP*.61,Vector3(.32,.23,.33),YELLOW)
	land.day_night_lamp_points.append(start+Vector3.UP*4.34)
	# A small freight office sits in the gap rather than in a dock or walkway.
	var desk:=pave(Vector2(-600.2,552.0))
	piece_box(desk+Vector3.UP*1.35,Vector3(5.35,2.76,3.44),Color("#bb9e82"))
	box(desk+Vector3.UP*2.85,Vector3(5.84,.32,4.02),TILES)
	box(desk+Vector3(-.25,1.64,1.78),Vector3(3.43,1.23,.17),Color("#d0c4aa"))
	box(desk+Vector3(-.25,1.63,1.88),Vector3(3.13,.97,.12),Color("#49636a"))
	box(desk+Vector3(-.25,1.64,1.966),Vector3(.10,1.07,.05),Color("#d0c4aa"))
	box(desk+Vector3(-.26,1.01,2.09),Vector3(3.53,.14,.53),TRACK)
	label("BOLLE DI CONSEGNA",desk+Vector3(0,2.49,1.80),.20,0.,Color("#f9e3b0"))
	for side in [-1.,1.]:
		var stop:=pave(Vector2(-600.2+float(side)*2.1,555.85))
		piece_box(stop+Vector3.UP*.38,Vector3(.21,.76,.21),SLATE)
		box(stop+Vector3.UP*.5,Vector3(.24,.18,.24),YELLOW)
	var cage:=pave(Vector2(-585.6,554.25))
	piece_box(cage+Vector3.UP*.38,Vector3(1.81,.76,1.33),Color("#897a60"))
	for i in 4:
		box(cage+Vector3((float(i)-1.5)*.39,.82,0),Vector3(.16,.092,1.38),Color("#b09a78"))
	# Short, contained bed separates the waiting area from an existing building.
	var bed:=pave(Vector2(-539.2,555.05))
	piece_box(bed+Vector3.UP*.21,Vector3(4.21,.43,1.05),TRACK)
	box(bed+Vector3.UP*.43,Vector3(4.04,.05,.92),Color("#6b6d59"))
	for i in 4:
		prop("flowering_low",bed+Vector3((float(i)-1.5)*.97,.45,0),Vector3(.93,.53,.72),i*.25)

func transfer_yard(material:StandardMaterial3D,painted:SurfaceTool) -> void:
	# Bounded return yard across the walk; connect the block to work on both sides.
	var surface:=batch_stream()
	for i in 41:
		var x:=-627.0+float(i)
		for j in 17:
			var z:=562.0+float(j)
			if (i<3 and j>13) or (i>37 and j>8):continue
			var tint:=Color("#939692").lightened(float(posmod(i*3+j*5,7))*.014)
			if i in [3,20,36]:tint=tint.darkened(.05)
			add_quad(surface,pave(Vector2(x,z)),pave(Vector2(x+1.0,z)),
				pave(Vector2(x+1.,z+1.)),pave(Vector2(x,z+1.)),tint)
	node_mesh(surface,"Returns court with perimeter concrete",material,true)
	for x in [-625.0,-614.0,-603.0,-592.0]:
		mark(painted,Rect2(x,565.1,.13,4.41),YELLOW)
	mark(painted,Rect2(-625.0,569.55,33.13,.14),YELLOW)
	var rack:=pave(Vector2(-615.05,574.0))
	# Roof, structure and two work bays are visibly separate from the sidewalk.
	box(rack+Vector3.UP*2.85,Vector3(10.98,.23,5.08),Color("#6a776c"))
	for x in [-5.12,0.,5.12]:
		for z in [-2.32,2.32]:
			var foot:=pave(Vector2(rack.x+float(x),rack.z+float(z)))
			piece_box(foot+Vector3.UP*1.41,Vector3(.18,2.83,.21),SLATE)
	box(rack+Vector3(0,1.3,2.28),Vector3(10.6,2.43,.17),Color("#8e8171"))
	for x in [-2.58,2.57]:
		var station:=pave(Vector2(rack.x+float(x),rack.z+.55))
		piece_box(station+Vector3.UP*.43,Vector3(3.47,.85,1.12),Color("#766e61"))
		box(station+Vector3.UP*.88,Vector3(3.60,.16,1.18),Color("#9a866a"))
	label("RESI E ATTREZZI",rack+Vector3(0,2.72,-2.62),.26,PI,Color("#efdfba"))
	var bed:=pave(Vector2(-594.4,574.9))
	piece_box(bed+Vector3.UP*.24,Vector3(8.7,.48,1.87),TRACK)
	box(bed+Vector3.UP*.49,Vector3(8.48,.06,1.64),Color("#686e54"))
	for i in 7:
		prop("flowering_low" if i%2==0 else "evergreen_hedge",
			bed+Vector3((float(i)-3.)*1.16,.52,0),Vector3(1.05,.68,1.53),i*.25)
	land.day_night_lamp_points.append(rack+Vector3.UP*2.69)


func piece_box(p:Vector3,d:Vector3,tint:Color) -> void:
	box(p,d,tint)
	solid(p,d)
