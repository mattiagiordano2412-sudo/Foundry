extends "res://scripts/island/marina_art_edge.gd"
## East frontage of the same approach: civic rooms, work court and housing.
## Geometry is laid to the road edge and each building is seated in hardscape.
const FRONT := preload("res://scripts/island/marina_links.gd")
const FINISH := preload("res://assets/environment/art_marina/court-stone.jpg")
const LOTS := [
	[Vector2(192.0,427.7),Vector2(16.2,11.8),2,"AMBULATORIO DELLA VALLE",Color("#cfbe9f"),1],
	[Vector2(193.0,510.2),Vector2(15.7,12.4),3,"CASE DEL PORTICO",Color("#849996"),0],
]
# Existing houses retain their original meshes; the court now meets their walls.
const EXISTING_CHECKS := [
	Vector2(197.4,445.9),Vector2(197.4,465.8),Vector2(185.6,455.2),Vector2(207.2,455.2),
	Vector2(194.7,471.8),Vector2(194.7,493.2),Vector2(185.4,483.0),Vector2(203.0,483.0),
]
const START := 417.1
const END := 531.0
const PLAIN := Color("#cdc4b9")
const SERVICE := Color("#a5a29b")
const WALL := Color("#8d8982")
const SHADE := Color("#536764")

static func attach(region:Node3D,mobile:bool) -> void:
	var work:=new()
	work.land=region
	region.add_child(work)
	work.begin("ValleEastFrontages",mobile)
	work.setup_mats()
	work.assemble_east(mobile)

func road_edge(z:float) -> float:
	var p:=171.0
	for i in 106:
		if not land.is_road_lane(Vector2(p,z),.065):return p
		p+=.14
	return p

func depth(z:float) -> float:
	# A wider common court around the two existing addresses; green stays beyond it.
	return 5.2+24.0*smoothstep(417.1,419.5,z)*(1.-smoothstep(520.0,531.,z)) 		+ 6.0*smoothstep(442.,448.,z)*(1.-smoothstep(465.,472.,z))

func paving(p:Vector2,edge:float) -> Vector3:
	var d:=p.x-edge
	var taper:=smoothstep(START,START+3.4,p.y)*(1.-smoothstep(END-3.,END,p.y))
	var sidewalk:=.102*smoothstep(.03,.95,d)
	var plinth:=.072*smoothstep(4.5,8.0,d)*taper
	return land.at(p)+Vector3.UP*(.032+sidewalk*taper+plinth)

func seat(p:Vector2) -> Vector3:
	return paving(p,road_edge(p.y))

func assemble_east(mobile:bool) -> void:
	var concrete:=batch_stream()
	var border:=batch_stream()
	var gutter:=batch_stream()
	var stone:=finish_material(FINISH,Color("#efebe5"))
	var samples:=PackedVector3Array()
	var built:=PackedVector2Array()
	var start_edge:=road_edge(START)
	for i in 88:
		var az:=lerpf(START,END,float(i)/88.)
		var bz:=lerpf(START,END,float(i+1)/88.)
		var ea:=start_edge
		var eb:=road_edge(bz)
		# The road mesh and lane-query outline are not quite the same width.
		# A narrow sloping gutter closes the seam, without raising the asphalt.
		var la:Vector3=land.at(Vector2(ea-.76,az))+Vector3.UP*.021
		var lb:Vector3=land.at(Vector2(eb-.76,bz))+Vector3.UP*.021
		floor_quad(gutter,la,paving(Vector2(ea,az),ea)+Vector3.UP*.011,
			paving(Vector2(eb,bz),eb)+Vector3.UP*.011,lb,Color("#9a9287"))
		var total_a:=depth(az)
		var total_b:=depth(bz)
		# Distinct bands: stone curb, walking strip, then forecourt slabs.
		var ca:=[0.,.38,1.04,2.60,4.14,4.65]
		var cb:=ca.duplicate()
		for j in range(1,14):
			ca.append(lerpf(4.65,total_a,float(j)/13.))
			cb.append(lerpf(4.65,total_b,float(j)/13.))
		for j in ca.size()-1:
			var a:=paving(Vector2(ea+ca[j],az),ea)
			var b:=paving(Vector2(ea+ca[j+1],az),ea)
			var c:=paving(Vector2(eb+cb[j+1],bz),eb)
			var d:=paving(Vector2(eb+cb[j],bz),eb)
			var color:=PLAIN.darkened(float(posmod(i*23+j*7,8))*.014)
			if j in [0,4]: color=WALL.lightened(.11)
			if j>4 and az>446.0 and az<469.0:color=SERVICE.darkened(float((j*7+i)%6)*.021)
			if j>4 and az>476.0 and az<496.0:color=color.lerp(Color("#aeb6af"),.29)
			floor_quad(concrete,a,b,c,d,color)
		if az>420. and az<521.:
			var a:=paving(Vector2(ea+total_a,az),ea)
			var b:=paving(Vector2(eb+total_b,bz),eb)
			floor_quad(border,b,a,a-Vector3.UP*.15,b-Vector3.UP*.15,WALL)
		start_edge=eb
	node_mesh(concrete,"Continuous east sidewalk and concrete forecourts",stone,true)
	node_mesh(gutter,"Gutter from road edge to curb",stone)
	node_mesh(border,"Recessed edge where green begins",masonry)
	for index in LOTS.size():
		var spec:Array=LOTS[index]
		var site:Vector2=spec[0]
		var dim:Vector2=spec[1]
		var origin:=seat(site)
		var front:=FRONT.new()
		add_child(front)
		front.land=land
		front.global_position=land.to_global(origin+Vector3.UP*.025)
		front.begin("ValleEast_%02d" % index,mobile)
		front.frontage(dim,-PI*.5,2,spec[3],spec[4],spec[5])
		front.finish()
		fit_front(index,site,dim)
		land.record(spec[3],&"edificio",origin)
		built.append(site)
		# Samples sit around the wall, not just at the visible entrance.
		for dx:float in [-1.,1.]:
			for dz:float in [-.29,.29]:
				samples.append(seat(site+Vector2(dx*(dim.y*.5+.85),dz*dim.x)))
		for dz:float in [-1.,1.]:
			for dx:float in [-.29,.29]:
				samples.append(seat(site+Vector2(dx*dim.y,dz*(dim.x*.5+.85))))
	# Midblock space: a small place to stop between the two legacy houses, off the through route.
	var corner:=seat(Vector2(191.05,467.85))
	rest(corner,Color("#847364"))
	planter_east(seat(Vector2(199.2,468.7)),3.1)
	planter_east(seat(Vector2(203.6,440.75)),4.4)
	planter_east(seat(Vector2(188.0,440.4)),3.6)
	# A pair of sheltered stopping places beyond the frontage, not in the gutter.
	rest(seat(Vector2(202.12,496.0)),SHADE)
	planter_east(seat(Vector2(207.2,498.4)),4.85)
	# Integrate the paved court into the existing detail system before it streams.
	land.reserved_lots.append(Rect2(Vector2(180.5,420.),Vector2(27.5,101.)))
	for point:Vector2 in EXISTING_CHECKS:samples.append(seat(point))
	var route:=PackedVector3Array()
	var npc_route:=PackedVector2Array()
	for i in 63:
		var z:=lerpf(418.1,528.2,float(i)/62.)
		var q:=Vector2(road_edge(z)+2.75,z)
		route.append(seat(q))
		npc_route.append(q)
	land.walking_routes.append(npc_route)
	land.record("MARCIAPIEDE EST DEL RACCORDO",&"struttura",route[16])
	set_meta("east_route",route)
	set_meta("east_cement",samples)
	set_meta("east_fronts",built)
	land.flush()
	finish()

func floor_quad(stream:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color) -> void:
	put_quad(stream,a,b,c,d,Vector2(a.x,a.z)*.36,Vector2(b.x,b.z)*.36,
		Vector2(c.x,c.z)*.36,Vector2(d.x,d.z)*.36,tint)

func fit_front(index:int,site:Vector2,dim:Vector2) -> void:
	var edge:=site.x-dim.y*.5
	var p:=seat(Vector2(edge,site.y))
	if index==0:
		# Clinic entry with independent canopy and two benches out of the sidewalk.
		box(p+Vector3(-1.35,2.91,0),Vector3(2.94,.26,6.35),SHADE)
		for z in [-2.64,2.64]:
			var foot:=seat(Vector2(edge-2.46,site.y+float(z)))
			box(foot+Vector3.UP*1.41,Vector3(.16,2.8,.16),SHADE)
			solid(foot+Vector3.UP*1.41,Vector3(.16,2.8,.16))
		rest(seat(Vector2(edge-1.48,site.y+9.50)),SHADE)
	else:
		# A deeper residential loggia with ground-level supports, not floating trim.
		# Top floor steps back on three sides and uses a different, vertical bay rhythm.
		var top:=seat(site)+Vector3(.80,6.18,1.10)
		var upper:=Color("#7e8f84")
		var terrace:=Color("#d0c0a3")
		box(top+Vector3.UP*1.35,Vector3(8.9,2.77,11.1),upper)
		solid(top+Vector3.UP*1.35,Vector3(8.9,2.77,11.1))
		box(top+Vector3.UP*2.83,Vector3(9.24,.27,11.44),Color("#8f6853"))
		for j in 3:
			var opening:=top+Vector3(-4.52,1.45,-3.56+float(j)*3.34)
			box(opening,Vector3(.20,1.76,1.72),terrace)
			box(opening-Vector3.RIGHT*.13,Vector3(.12,1.50,1.41),Color("#426369"))
		for j in 2:
			var opening:=top+Vector3(-2.24+float(j)*4.11,1.45,-5.62)
			box(opening,Vector3(1.54,1.65,.20),terrace)
			box(opening-Vector3.BACK*.13,Vector3(1.29,1.38,.13),Color("#426369"))
		box(top+Vector3(-5.43,.57,.10),Vector3(.18,.70,14.4),terrace)
		box(p+Vector3(-1.07,3.59,0),Vector3(2.44,.24,dim.x-.82),Color("#ddd0b6"))
		for z in [-6.65,-4.42,4.40,6.65]:
			var pier:=seat(Vector2(edge-1.97,site.y+float(z)))
			box(pier+Vector3.UP*1.73,Vector3(.31,3.48,.46),Color("#c9baa5"))
			solid(pier+Vector3.UP*1.73,Vector3(.31,3.48,.46))
		rest(seat(Vector2(site.x+dim.y*.5+1.42,site.y-.75)),SHADE)
		planter_east(seat(Vector2(site.x+dim.y*.5+2.95,site.y+1.3)),5.9)
	land.day_night_lamp_points.append(seat(Vector2(edge-1.2,site.y+2.3))+Vector3.UP*2.83)

func rest(p:Vector3,tint:Color) -> void:
	box(p+Vector3.UP*.495,Vector3(.57,.16,2.18),tint)
	box(p+Vector3(.235,.72,0),Vector3(.105,.43,2.18),tint)
	for z in [-.81,.81]:
		box(p+Vector3(.03,.22,float(z)),Vector3(.36,.44,.17),WALL)
	solid(p+Vector3.UP*.324,Vector3(.58,.65,2.18))

func planter_east(p:Vector3,long:float) -> void:
	box(p+Vector3.UP*.25,Vector3(1.50,.50,long),WALL)
	solid(p+Vector3.UP*.24,Vector3(1.48,.48,long))
	box(p+Vector3.UP*.51,Vector3(1.28,.045,long-.25),Color("#77715e"))
	for i in 5:
		prop("flowering_low" if i%2==0 else "evergreen_hedge",
			p+Vector3(0,.49,(float(i)/4.-.5)*(long-1.04)),Vector3(1.12,.66,1.08),i*.25)
