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
	turnworkers_court(skin,painted)
	loading_shed_volume()
	sheetmetal64(painted)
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
			if i>29 and j<6:tint=tint.lerp(Color("#bcad99"),.46)
			if j in [2,8,15]:tint=tint.darkened(.065)
			add_quad(surface,pave(Vector2(x,z)),pave(Vector2(x+1.0,z)),
				pave(Vector2(x+1.,z+1.)),pave(Vector2(x,z+1.)),tint)
	node_mesh(surface,"Returns court with perimeter concrete",material,true)
	for x in [-625.0,-614.0,-603.0,-592.0]:
		mark(painted,Rect2(x,565.1,.13,4.41),YELLOW)
	mark(painted,Rect2(-625.0,569.55,33.13,.14),YELLOW)
	var rack:=pave(Vector2(-615.05,574.0))
	# A stepped pair of bays: tools under the taller roof, returns under
	# a shorter canopy. Leave the whole frontage open to the paved court.
	var rack_wall:=Color("#828671")
	var roof_finish:=Color("#607e7a")
	for spec in [[-2.95,6.20,3.98,.16],[3.00,5.62,3.32,.12]]:
		var x:float=spec[0]
		var w:float=spec[1]
		var h:float=spec[2]
		var tilt:float=spec[3]
		roof_panel(rack+Vector3(x,h,-1.43),Vector3(w+.24,.21,2.95),0.,-tilt,roof_finish)
		roof_panel(rack+Vector3(x,h,1.43),Vector3(w+.24,.21,2.95),0.,tilt,roof_finish.darkened(.13))
		box(rack+Vector3(x,h+.23,0),Vector3(w+.12,.18,.23),SLATE)
		piece_box(rack+Vector3(x,h*.46,2.53),Vector3(w,h*.95,.28),rack_wall)
		var upper:=rack+Vector3(x,h*.75,2.72)
		box(upper,Vector3(w*.66,.63,.11),Color("#c1bba4"))
		for j in 3:
			box(upper+Vector3((float(j)-1.)*w*.19,0,.074),Vector3(w*.163,.42,.072),Color("#527376"))
		for side in [-1.,1.]:
			var foot:=pave(Vector2(rack.x+x+float(side)*(w*.5-.16),rack.z-2.61))
			piece_box(foot+Vector3.UP*(h-.32)*.5,Vector3(.24,h-.27,.27),SLATE)
			box(foot+Vector3.UP*.43,Vector3(.41,.85,.39),Color("#bbb5a5"))
		var station:=pave(Vector2(rack.x+x,rack.z+.61))
		piece_box(station+Vector3.UP*.43,Vector3(3.47,.85,1.12),Color("#766e61"))
		box(station+Vector3.UP*.88,Vector3(3.60,.16,1.18),Color("#ba9971"))
		box(station+Vector3(0,1.65,1.02),Vector3(3.4,1.28,.13),Color("#a3a489"))
		for j in 4:
			box(station+Vector3((float(j)-1.5)*.69,1.2+(j%2)*.22,.93),Vector3(.11,.47,.12),SLATE)
		label("UTENSILI" if x<0. else "RESI",rack+Vector3(x,h-.63,-2.74),.265,PI,Color("#efdfba"))
		land.day_night_lamp_points.append(rack+Vector3(x,h-.45,-.75))
	var bed:=pave(Vector2(-594.4,574.9))
	piece_box(bed+Vector3.UP*.24,Vector3(8.7,.48,1.87),TRACK)
	box(bed+Vector3.UP*.49,Vector3(8.48,.06,1.64),Color("#686e54"))
	for i in 7:
		prop("flowering_low" if i%2==0 else "evergreen_hedge",
			bed+Vector3((float(i)-3.)*1.16,.52,0),Vector3(1.05,.68,1.53),i*.25)
	


func relief(q:Vector2) -> Vector3:
	var d:=minf(smoothstep(-587.,-582.9,q.x),1.-smoothstep(-574.9,-570.1,q.x))
	var approach:=smoothstep(563.2,567.4,q.y)*(1.-smoothstep(580.4,584.,q.y))
	return pave(q)+Vector3.UP*(d*approach*.16)

func turnworkers_court(material:StandardMaterial3D,painted:SurfaceTool) -> void:
	var concrete:=batch_stream()
	# The edge is shared with the existing yard, then folds from the public
	# walk to a slightly raised terrace and lowers again into the rear lane.
	for i in 18:
		var x:=-587.+float(i)
		for j in 21:
			var z:=562.+float(j)
			if (i>=16 and j>16) or (i<2 and j>19):continue
			# Shared edge follows the stepped outline of the old returns court.
			if i==0 and j<9:continue
			var tint:=Color("#b2a491").lightened(float(posmod(i*13+j*3,11))*.015)
			if i in [2,3,14,15]:tint=tint.lerp(Color("#777d70"),.51)
			if z>569.:tint=tint.lerp(Color("#bd9d81"),.29)
			add_quad(concrete,relief(Vector2(x,z)),relief(Vector2(x+1.,z)),
				relief(Vector2(x+1.,z+1.)),relief(Vector2(x,z+1.)),tint)
	node_mesh(concrete,"Mensa terrace and sloping concrete approaches",material,true)
	var origin:=relief(Vector2(-578.7,574.05))
	var plaster:=Color("#c1a17f")
	var base:=Color("#768270")
	var roof:=Color("#9a6856")
	# Low canteen with a stepped service wing, under a real gabled roof.
	piece_box(origin+Vector3.UP*1.57,Vector3(9.02,3.28,6.62),plaster)
	piece_box(origin+Vector3(4.65,1.28,1.55),Vector3(2.42,2.71,3.83),base)
	box(origin+Vector3(4.65,2.76,1.58),Vector3(2.69,.22,4.14),roof.darkened(.17))
	box(origin+Vector3(0,.27,-3.35),Vector3(9.12,.54,.15),base)
	for side in [-1.,1.]:
		var f:=float(side)
		roof_panel(origin+Vector3(0,3.64,f*1.73),Vector3(9.59,.23,3.84),0.,f*.22,roof if f<0 else roof.darkened(.12))
		for row in 4:
			var depth:=1.-float(row)/4.
			box(origin+Vector3(f*4.53,3.19+float(row)*.19,0),Vector3(.18,.21,6.51*depth),plaster)
	box(origin+Vector3(0,4.02,0),Vector3(9.70,.20,.25),roof.lightened(.13))
	# Three rational bays: entrance, serving hatch, fixed glass.
	for x in [-2.85,.05,2.98]:
		var f:=float(x)
		var t:=origin+Vector3(f,1.58,-3.36)
		var size:=Vector3(2.15,1.32,.20) if f>-1. else Vector3(1.40,2.49,.18)
		if f < -1.:t.y=origin.y+1.24
		box(t,size,Color("#ddcbac"))
		box(t-Vector3.BACK*.13,size-Vector3(.23,.24,.08),Color("#4f6966"))
		box(t+Vector3(0,.12,-.223),Vector3(.075,size.y-.20,.049),Color("#b0a182"))
		if f > -1.:box(t+Vector3(.0,-.69,-.27),Vector3(size.x+.22,.15,.57),Color("#978779"))
	label("MENSA DEI TURNISTI",origin+Vector3(0,2.72,-3.496),.255,PI,Color("#f5e1b8"))
	for side in [-1.,1.]:
		var t:=origin+Vector3(float(side)*4.57,1.82,.52)
		box(t,Vector3(.14,1.11,2.30),Color("#dfc5a5"))
		box(t+Vector3(float(side)*.09,.0,.0),Vector3(.09,.85,2.09),Color("#4f6966"))
	for x in [-4.18,-.90,4.18]:
		var foot:=relief(Vector2(origin.x+float(x),568.65))
		piece_box(foot+Vector3.UP*1.42,Vector3(.16,2.84,.18),SLATE)
	box(origin+Vector3(0,2.80,-4.47),Vector3(9.21,.17,2.47),Color("#547a70"))
	for x in [-583.2,-576.1]:
		var q:=relief(Vector2(float(x),566.45))
		box(q+Vector3.UP*.75,Vector3(1.69,.16,.76),Color("#a18563"))
		piece_box(q+Vector3.UP*.35,Vector3(.18,.70,.44),SLATE)
		for z in [-.67,.67]:
			var bench:=q+Vector3(0,.50,float(z))
			piece_box(bench,Vector3(1.67,.27,.25),Color("#a18563"))
	for z in [565.8,569.7,579.3]:
		var q:=relief(Vector2(-572.2,float(z)))
		piece_box(q+Vector3.UP*.22,Vector3(1.66,.47,1.77),TRACK)
		box(q+Vector3.UP*.47,Vector3(1.49,.045,1.60),Color("#73755b"))
		prop("flowering_low",q+Vector3.UP*.454,Vector3(1.30,.64,1.53),float(z))
	var points:=PackedVector3Array()
	for q:Vector2 in [Vector2(-588.5,558.85),Vector2(-588.5,562.6),Vector2(-585.7,565.0),Vector2(-581.8,565.0),
			Vector2(-578.6,566.20),Vector2(-577.9,569.15),Vector2(-577.6,570.18)]:
		points.append(relief(q))
	set_meta("mensa_walk",points)
	var checks:=PackedVector3Array()
	for q:Vector2 in [Vector2(-584.1,574.1),Vector2(-571.3,575.9),Vector2(-579.,568.4),Vector2(-578.7,579.1)]:
		checks.append(relief(q))
	set_meta("mensa_cement",checks)
	land.day_night_lamp_points.append(origin+Vector3(0,2.61,-4.46))
	land.record("MENSA DEI TURNISTI",&"edificio",origin)

# Seam returns are fitted to the retained capannoni, including their real yaw,
# from the approach camera. Do not overlay the original entrances or glazing.
func sheetmetal64(painted:SurfaceTool) -> void:
	var faced:=0
	var ground_marks:=0
	var applied_sites:=PackedVector3Array()
	for loc in [SHELL_POINTS[1],SHELL_POINTS[2]]:
		for site:Dictionary in land.architecture_sites:
			var p:Vector3=site.position
			if Vector2(p.x,p.z).distance_squared_to(loc)>.40 or int(site.family)!=6:continue
			var w:float=site.width
			var d:float=float(site.front)*2.
			var h:float=site.height
			var yaw:float=site.yaw
			var t:=Transform3D(Basis(Vector3.UP,yaw),p)
			var tone:=Color("#596b6a") if faced==0 else Color("#727169")
			far_shed_face64(t,w,d,h,tone,faced)
			var sign_ax:float=signf(t.basis.x.z)
			var axis:=Transform3D(t.basis*Basis(Vector3.UP,sign_ax*PI*.5),t*Vector3(sign_ax*w*.5,0,0))
			for j in 7:
				# Angled docking paint is kept off every underlying road cell.
				var stagger:=float(j)*.67
				var x:float=-2.52+stagger
				ground_marks+=int(depot_line64(painted,axis,Vector2(x,.79),Vector2(x+1.50,3.81),.105,YELLOW))
			for x:float in [-2.74,2.74]:
				ground_marks+=int(depot_line64(painted,axis,Vector2(x,.67),Vector2(x,4.13),.103,YELLOW))
			ground_marks+=int(depot_line64(painted,axis,Vector2(-2.70,4.13),Vector2(2.70,4.13),.103,YELLOW))
			for j in 13:
				var x:=float(j-6)*.39
				ground_marks+=int(depot_line64(painted,axis,Vector2(x,4.56),Vector2(x+.34,4.56),.13,TRACK.darkened(.40)))
			applied_sites.append(p)
			faced+=1
			break
	set_meta("sheeted_sheds64",applied_sites)
	set_meta("loading_paint64",ground_marks)

func fit_box64(t:Transform3D,p:Vector3,dim:Vector3,tint:Color) -> void:
	box(t*p,dim,tint,t.basis.get_euler().y)

func far_shed_face64(t:Transform3D,w:float,d:float,h:float,tone:Color,index:int) -> void:
	var sign_ax:float=signf(t.basis.x.z)
	var face:=Transform3D(t.basis*Basis(Vector3.UP,sign_ax*PI*.5),t*Vector3(sign_ax*w*.5,0,0))
	var thin_dark:=tone.darkened(.28)
	var zinc:=Color("#a7a89b")
	var graphite:=Color("#464e50")
	var glazing_tone:=Color("#537883")
	# Corrugated end panels and corner returns: don't cover the old side light
	# at local deck z=d*.30. The yellow rails stop above the actual apron.
	var lip:=d*.5-.35
	var door_w:=minf(4.7,d*.33)
	var door_h:=3.22
	var cap_y:=h-.29
	var return_side:float=-signf(t.basis.z.x) if index==0 else signf(t.basis.z.x)
	for x:float in [-lip,lip]:
		fit_box64(face,Vector3(x,h*.5,.26),Vector3(.193,h+.10,.405),zinc.darkened(.27))
		fit_box64(face,Vector3(x,.427,.31),Vector3(.37,.84,.443),zinc.darkened(.32))
	for j in ceili((d-.78)/.296):
		var x:float=-lip+.17+float(j)*.296
		if x>lip-.16:continue
		var top:=cap_y-.57
		var bottom:=.69
		if absf(x)<door_w*.5+.37:bottom=door_h+.56
		# The old return window is on the positive local z side of the wall.
		var win:= -sign_ax*d*.30
		if absf(x-win)<1.58:bottom=maxf(bottom,2.85)
		if top-bottom<.14:continue
		var steel:=tone.lightened(.03+float(posmod(j*13,5))*.023)
		fit_box64(face,Vector3(x,(top+bottom)*.5,.131),Vector3(.284,top-bottom,.102),steel)
		fit_box64(face,Vector3(x-.109,(top+bottom)*.5,.192),Vector3(.043,top-bottom,.046),thin_dark)
	fit_box64(face,Vector3(0,cap_y,.18),Vector3(d+.08,.193,.35),graphite)
	fit_box64(face,Vector3(0,cap_y-.57,.22),Vector3(d-.91,.096,.38),zinc.darkened(.31))
	if h>6.0:
		for j in 12:
			var x:float=(float(j)-5.5)*(d-.95)/12.
			fit_box64(face,Vector3(x,h-.88,.146),Vector3((d-.95)/12.-.047,.612,.151),glazing_tone.darkened(float(j%4)*.078))
			fit_box64(face,Vector3(x,h-1.14,.231),Vector3((d-.95)/12.-.059,.033,.044),zinc.lightened(.11))
	var shutter:=Color("#4b4e48") if index==0 else Color("#666355")
	fit_box64(face,Vector3(0,door_h*.50,.225),Vector3(door_w+.45,door_h+.24,.198),graphite)
	for j in 15:
		var y:=.16+float(j)*.211
		fit_box64(face,Vector3(0,y,.345),Vector3(door_w,.188,.106),shutter.lightened(.021*float(j%5)))
	for x:float in [-door_w*.5-.12,door_w*.5+.12]:
		fit_box64(face,Vector3(x,door_h*.53,.39),Vector3(.17,door_h+.19,.27),zinc.darkened(.25))
		for j in 7:
			fit_box64(face,Vector3(x,.194+float(j)*.137,.539),Vector3(.111,.070,.018),YELLOW if j%2==0 else graphite)
	fit_box64(face,Vector3(.0,door_h+.27,.36),Vector3(door_w+.58,.253,.534),thin_dark)
	fit_box64(face,Vector3(.0,door_h+.134,.456),Vector3(.86,.033,.122),Color("#f0d28f"))
	label("RIMESSA MATERIALE" if index==0 else "RICONSEGNE",face*Vector3(0,door_h+.533,.213),.20,face.basis.get_euler().y,Color("#ded2ae"))
	var end_open:=Transform3D(t.basis*Basis(Vector3.UP,PI if return_side<0 else .0),t*Vector3(0,0,return_side*d*.5))
	# One tall fascia and flashed roof-facing wall edge, no change to existing
	# rollup doors and pedestrian opening on that perpendicular face.
	fit_box64(end_open,Vector3(0,h-.26,.183),Vector3(w-.11,.227,.32),graphite)
	for x:float in [-w*.5+.21,w*.5-.21]:
		rail(end_open*Vector3(x,.28,.194),end_open*Vector3(x,h-.14,.194),.086,zinc.darkened(.11))
		rail(end_open*Vector3(x,.28,.194),end_open*Vector3(x,.14,.43),.086,zinc.darkened(.11))
	# Full returns are read while approaching from a distance. On the side
	# with cargo doors keep ribs high and preserve the operating openings.
	var return_depth_top:=h-.41
	for j in floori((w-1.1)/.47):
		var x:float=-w*.5+.57+float(j)*.47
		var bottom:float=3.95 if return_side>0. else .83
		var rear_entry:float=-w*.23
		if return_side<0. and (absf(x-rear_entry)<1.12 or absf(x)<2.32):
			bottom=3.05
		if absf(x)>w*.453: continue
		var p:Vector3=Vector3(x,(return_depth_top+bottom)*.5,.122)
		var steel:=tone.lightened(.017+float(posmod(j*13,9))*.011)
		fit_box64(end_open,p,Vector3(.447,return_depth_top-bottom,.090),steel)
		fit_box64(end_open,p+Vector3(-.20,0,.055),Vector3(.057,return_depth_top-bottom,.041),thin_dark)
		if j%8==0:
			fit_box64(end_open,p+Vector3(.244,0,.043),Vector3(.093,return_depth_top-bottom,.067),zinc.darkened(.22))
	if return_side<0.:
		# Keep the original rear threshold and put its strip between the panels.
		var top:=h-1.01
		fit_box64(end_open,Vector3(0,top,.221),Vector3(w*.71,.108,.162),zinc.darkened(.30))
		var louver_y:=h-1.67
		for x:float in [-w*.27,0.,w*.27]:
			fit_box64(end_open,Vector3(x,louver_y,.234),Vector3(1.30,.65,.176),thin_dark)
			for j in 4:
				fit_box64(end_open,Vector3(x,louver_y-.20+float(j)*.137,.328),Vector3(1.12,.054,.082),zinc.darkened(.16))

func depot_line64(stream:SurfaceTool,t:Transform3D,a:Vector2,b:Vector2,width:float,tint:Color) -> bool:
	var n:=a.direction_to(b).orthogonal()*width*.5
	var ps:=PackedVector3Array()
	for point:Vector2 in [a-n,b-n,b+n,a+n]:
		var w:=t*Vector3(point.x,0,point.y)
		var q:=Vector2(w.x,w.z)
		if q.x< -633. or q.x> -529. or q.y>562.6 or q.y<552.2 or land.is_road_lane(q,.28):return false
		ps.append(pave(q)+Vector3.UP*.023)
	if land.is_road_lane(Vector2((ps[0].x+ps[2].x)*.5,(ps[0].z+ps[2].z)*.5),.40):return false
	add_quad(stream,ps[0],ps[1],ps[2],ps[3],tint)
	return true

func loading_shed_volume() -> void:
	# A high daylight monitor breaks the slab silhouette of DEP.15 without
	# replacing the existing gate or its silhouette-facing brick walls.
	var roof_base:Vector3=land.at(Vector2(-618.,544.))+Vector3.UP*(.11+6.78)
	var clay:=Color("#ab806a")
	var steel:=Color("#537071")
	box(roof_base+Vector3(0,.65,0),Vector3(13.45,1.36,3.67),clay)
	roof_panel(roof_base+Vector3(0,1.41,.03),Vector3(13.92,.18,4.06),0.,.11,Color("#586f68"))
	for side in [-1.,1.]:
		for j in 6:
			var p:=roof_base+Vector3((float(j)-2.5)*2.12,.77,float(side)*1.87)
			box(p,Vector3(1.73,.69,.12),Color("#c7b9a2"))
			box(p+Vector3(0,0,float(side)*.083),Vector3(1.48,.46,.082),steel)
			box(p+Vector3(0,0,float(side)*.13),Vector3(.06,.48,.06),Color("#c7b9a2"))
	var canopy:=pave(Vector2(-618.,555.15))
	label("15  /  RICEVIMENTO MERCI",canopy+Vector3(0,4.57,1.795),.34,0.,Color("#f4deaa"))
	for side in [-1.,1.]:
		var p:=canopy+Vector3(float(side)*5.50,.035,.94)
		piece_box(p+Vector3.UP*.43,Vector3(.24,.86,.27),Color("#8b795f"))

func roof_panel(p:Vector3,dim:Vector3,yaw:float,pitch:float,tone:Color) -> void:
	var basis:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	make_cell("MountedRoofPanel",bevel,p,basis.scaled_local(dim),paint_batch(),true,150.,tone)

func piece_box(p:Vector3,d:Vector3,tint:Color) -> void:
	box(p,d,tint)
	solid(p,d)
