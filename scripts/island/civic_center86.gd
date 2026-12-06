extends "res://scripts/island/marina_basin82.gd"
## Strengthen the real Civic / Market street walls from surveyed legal voids.
## Protect the central fountain, existing market and the public foot link.
const FRAME86:=Rect2(-1440.,-581.,462.,412.)
const FOUNTAIN86:=Vector2(-1180.,-326.)
const STONE88:=preload("res://assets/environment/art_marina/civic_limestone88.gdshader")
const PRACTICAL88:=preload("res://assets/environment/art_marina/civic_practical88.gdshader")
const MARKET86:=Vector2(-1180.,-247.)
const CANDIDATES86:=[
	[Vector2(-1362,-292),Vector2(39.,19.),.19,10,3,"CORTI DELLA STAMPA",Color("#c1b4a1")],
	[Vector2(-1416,-490),Vector2(34.,17.),.19,13,4,"TORRE DELLE POSTE",Color("#b2bac2")],
	[Vector2(-1011,-238),Vector2(28.,15.),.41,8,3,"EMPORIO SAN PIERO",Color("#c8b095")],
	[Vector2(-1299,-526),Vector2(36.,19.),.44,11,0,"BIBLIOTECA DELLA CITTÀ",Color("#d4c2a9")],
	[Vector2(-1236,-247),Vector2(31.,14.),.52,5,4,"LOGGIA DEI LIBRAI",Color("#bca798")],
	[Vector2(-1029,-544),Vector2(37.,18.),.30,14,1,"PALAZZO NORD",Color("#aebfc2")],
	[Vector2(-1155,-562),Vector2(31.,17.),.16,15,3,"TORRE DELLA CARTA",Color("#b7bac8")],
	[Vector2(-1200,-490),Vector2(40.,21.),.54,9,4,"GRAND HOTEL CIVICO",Color("#d1b4a5")],
	[Vector2(-1389,-373),Vector2(35.,18.),.29,12,3,"CASE DEGLI ORAFI",Color("#bac2b6")],
	[Vector2(-1101,-517),Vector2(32.,18.),.41,15,2,"TORRE DEI VETRAI",Color("#9db2b6")],
	[Vector2(-1191,-436),Vector2(31.,15.),.31,8,4,"GALLERIA DEL TEATRO",Color("#d5be9e")],
	[Vector2(-1362,-238),Vector2(28.,16.),.18,7,3,"PIAZZA DELLE CORDE",Color("#b8c5bd")],
	[Vector2(-1074,-355),Vector2(33.,18.),.44,12,4,"PALAZZO DELLA FIERA",Color("#b8b8ba")],
	[Vector2(-1119,-229),Vector2(28.,14.),.31,5,3,"FORNO DEL MERCATO",Color("#d2ab92")],
	[Vector2(-1272,-382),Vector2(30.,16.),.39,8,0,"ARCHIVIO DELLA MUSICA",Color("#b3bfa8")],
	[Vector2(-1308,-274),Vector2(33.,17.),.32,10,4,"CORTILE DEL RAME",Color("#cfb09b")],
	[Vector2(-1389,-427),Vector2(24.,14.),.11,9,3,"PASSAGGIO DI GIADA",Color("#b0bbb2")],
	[Vector2(-1101,-454),Vector2(27.,15.),.30,10,4,"GALLERIA DELLE ARTI",Color("#cbc3ae")],
	[Vector2(-1065,-202),Vector2(25.,14.),.35,7,3,"TESSUTI DEL BORGO",Color("#bfab99")],
	[Vector2(-1344,-562),Vector2(28.,16.),.52,13,1,"TORRE DEL TEMPO",Color("#aebcce")],
	[Vector2(-1335,-436),Vector2(31.,17.),.53,8,4,"CORTI LOMBARDE",Color("#d0bfa5")],
	[Vector2(-1119,-310),Vector2(28.,13.),.33,6,3,"TEATRO DELLA LOGGIA",Color("#cea68d")],
	[Vector2(-1245,-544),Vector2(29.,16.),.35,12,4,"RESIDENZE CENTRALI",Color("#c2b9ae")],
	[Vector2(-1398,-553),Vector2(26.,15.),.32,8,3,"CINEMA MAESTRALE",Color("#b9a7ba")],
]
const LANDINGS86:=[
	[Vector2(-1244,-253),Vector2(35,21),-.16],
	[Vector2(-1119,-318),Vector2(32,19),.17],
	[Vector2(-1274,-386),Vector2(33,22),.02],
	[Vector2(-1369,-292),Vector2(40,25),-.09],
	[Vector2(-1122,-226),Vector2(30,18),.03],
	[Vector2(-1197,-440),Vector2(31,20),.00],
	[Vector2(-1074,-364),Vector2(38,23),.27],
]
const PLAZA_EDGES87 := [
	[Vector2(-1200.,-333.),Vector2(12.,5.6),.07,"LOGGIA DEI LIBRAI",Color("#507278")],
	[Vector2(-1199.,-308.),Vector2(13.2,5.4),.15,"LOGGIA DEI TESSUTI",Color("#b16e60")],
	[Vector2(-1160.,-341.),Vector2(12.3,5.6),.10,"CAFFÈ DEL MUNICIPIO",Color("#4f766b")],
	[Vector2(-1159.,-312.),Vector2(12.8,5.3),-.09,"LOGGIA DEL TEATRO",Color("#73728b")],
]
var rooms87:=0
var paving88:=0.
var planters88:=0
var square_paving87:=0.
var entrances87:=PackedVector3Array()
var lit_venues89:=0
var venue_lights89:=PackedVector3Array()
var surfaces86:=0.
var west_halls:=0
var market_halls:=0
var north_halls:=0

static func mount_civic86(terrain:Node3D,mobile:bool)->void:
	var quarter:=new()
	quarter.name="CivicCenter86"
	quarter.plan_bounds=FRAME86
	quarter.land=terrain
	terrain.add_child(quarter)
	await quarter.finish_layout86(mobile)

func heritage_clear86(q:Vector2,margin:float)->bool:
	return q.distance_to(FOUNTAIN86)>45.+margin and q.distance_to(MARKET86)>26.+margin

func finish_layout86(mobile:bool)->void:
	await land.world_slice()
	setup_mats()
	for route:PackedVector2Array in land.walking_routes:
		for q:Vector2 in route:
			if plan_bounds.grow(21).has_point(q):
				old_paths.append(route)
				break
	collect_solids(land)
	mesh77=batch_stream()
	lido_avenue_sidewalk81()
	for i in CANDIDATES86.size():
		await land.world_slice()
		var design:Array=CANDIDATES86[i].duplicate()
		var q:=fit_basin82(design)
		if not q.is_finite() or not heritage_clear86(q,Vector2(design[1]).length()*.53):continue
		attach_hall82(design,q,i,mobile)
		west_halls+=int(q.x<-1270.)
		market_halls+=int(q.y>-320.)
		north_halls+=int(q.y<-426.)
	await configure_paths()
	for i in parcels77.size():
		build_forecourt(parcels77[i],i)
	pave_floors86(mobile)
	stage_square87(mobile)
	var perimeter:=mesh77
	mesh77=batch_stream()
	compose_civic_floor88(mobile)
	if paving88>0.:
		var limestone:=ShaderMaterial.new()
		limestone.shader=STONE88
		node_mesh(mesh77,"Purpose-cut limestone of the civic plaza",limestone)
		var floor_surface:=get_child(-1) as MeshInstance3D
		floor_surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh77=perimeter
	if paving77>0:
		var surf:=ShaderMaterial.new()
		surf.shader=WEST_STONE74
		surf.set_shader_parameter("finish_detail",QUAY)
		node_mesh(mesh77,"Civic stone around existing public places",surf)
	land.flush()
	land.set_meta("civic_practical_lights89",venue_lights89)
	set_meta("civic_86",{"plots":parcels77,"paths":links77,"metres":paths77,"tiles":paving77,
		"area":surfaces86,"volumes":forms81,"shops":shops81,"west":west_halls,"market":market_halls,
		"north":north_halls,"arterial_walk":road_walk_metres81,"public_rooms":rooms87,"public_floor":square_paving87,"lot_entries":entrances87,"central_floor":paving88,"gardens":planters88,"open_venues":lit_venues89,"venue_lights":venue_lights89.size()})
	print("CIVIC86 plots=",parcels77," paths=",links77.size()," metres=",paths77," area=",surfaces86,
		" volumes=",forms81," frontage=",shops81," west=",west_halls," market=",market_halls," north=",north_halls)

func pave_floors86(mobile:bool)->void:
	for row in LANDINGS86.size():
		var entry:Array=LANDINGS86[row]
		var dim:Vector2=entry[1]
		var space:=Transform2D(entry[2],entry[0])
		var count:=Vector2i((dim/1.53).ceil())
		var unit:=dim/Vector2(count)
		for j in count.x:
			for k in count.y:
				var p:Vector2=-dim*.50+Vector2(j,k)*unit
				var center:=space*(p+unit*.50)
				if not heritage_clear86(center,4.) or not clear_path77(center,.40) or land.ground(center)<.87:continue
				var corners:=PackedVector2Array([space*p,space*(p+Vector2(unit.x,0)),space*(p+unit),space*(p+Vector2(0,unit.y))])
				var tint:=Color("#dac7a9").lerp(Color("#a9ac9d"),float(posmod(row+3*j+2*k,7))*.041)
				if j in [0,1,count.x-2,count.x-1] or k in [0,1,count.y-2,count.y-1]:tint=tint.lerp(Color("#837f79"),.25)
				if not tile_path(corners,tint,Vector2.INF,.167):continue
				surfaces86+=unit.x*unit.y
				if j%4==0 and k%3==0 and is_instance_valid(land.detail_dressing):
					land.detail_dressing.record_quad(land.at(corners[0])+Vector3.UP*.166,land.at(corners[1])+Vector3.UP*.166,
						land.at(corners[3])+Vector3.UP*.166,land.at(corners[2])+Vector3.UP*.166,1)
		for side in [-1,1]:
			var p:=space*Vector2(dim.x*.37*float(side),dim.y*.29)
			if not heritage_clear86(p,4.) or not clear_path77(p,2.) or land.point_reserved(p,.6):continue
			var foot:Vector3=land.at(p)+Vector3.UP*.167
			land.flower_box(foot,Vector2(2.66,1.28),-entry[2])
			if side>0:land.lamp(foot+Vector3(1.33,0,.81),-entry[2])
			else:land.bench(foot+Vector3(0,0,1.43),-entry[2])


## Change the primary eye-level view with occupied, usable edges, not a row
## of random props set in the middle of the square.
func square_space87(q:Vector2,trace:PackedVector3Array,margin:float)->bool:
	if q.distance_to(FOUNTAIN86)<11.+margin or absf(q.x-FOUNTAIN86.x)<5.+margin:return false
	if not clear_path77(q,margin) or land.ground(q)<1.:return false
	for i in range(1,trace.size()):
		var first:=Vector2(trace[i-1].x,trace[i-1].z)
		var last:=Vector2(trace[i].x,trace[i].z)
		if q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q,first,last))<pow(2.4+margin,2.):return false
	return true

func stage_square87(mobile:bool)->void:
	var link:=land.get_node_or_null("CivicMarketLink66")
	var trace:PackedVector3Array=link.get_meta("civic_link_route",PackedVector3Array()) if link else PackedVector3Array()
	for i in PLAZA_EDGES87.size():
		var design:Array=PLAZA_EDGES87[i]
		var dim:Vector2=design[1]
		var desired:Vector2=design[0]
		var angle:float=design[2]
		var foot:=Vector2.INF
		for radius:float in [0.,1.4,2.7,4.2,5.8,7.]:
			for j in (1 if radius==0. else 12):
				var q:=desired+Vector2.from_angle(float(j)*TAU/12.+.18)*radius
				var frame:=Transform2D(angle,q)
				var accepted:=true
				for z in [-.48,0.,.48]:
					for x in [-.48,-.25,0.,.25,.48]:
						var p:=frame*(dim*Vector2(x,z))
						if not square_space87(p,trace,.75) or absf(land.ground(p)-land.ground(q))>.33:
							accepted=false
							break
					if not accepted: break
				if accepted:
					foot=q
					break
			if foot.is_finite(): break
		if not foot.is_finite():continue
		build_plaza_room87(foot,dim,angle,design[3],design[4],i,trace,mobile)

func build_plaza_room87(foot:Vector2,dim:Vector2,angle:float,caption:String,accent:Color,i:int,trace:PackedVector3Array,mobile:bool)->void:
	var base:Vector3=land.at(foot)+Vector3.UP*.18
	var frame:=Transform3D(Basis(Vector3.UP,-angle),base)
	var stripe:=Color("#e1c8a9")
	var stone:=Color("#c8b7a3")
	var span:=dim.x*.5
	var deep:=dim.y*.5
	var kiosque:=new()
	add_child(kiosque)
	kiosque.setup_mats()
	kiosque.global_position=land.to_global(base)
	kiosque.begin("Civic_%02d_District_Atelier"%i,mobile)
	var t:=Transform3D(frame.basis,Vector3.ZERO)
	# Open café/bookseller room: columns are behind the circulation line;
	# braced awnings read from the piazza and shade real, usable walk space.
	var column_z:=deep*.66
	for sign_x in [-1.,1.]:
		for offset_z in [-1.,1.]:
			var p:=t*Vector3(sign_x*(span-.65),1.57,offset_z*column_z)
			kiosque.box(p,Vector3(.32,3.14,.33),stone,-angle,true,90.)
			kiosque.box(p-Vector3.UP*1.41,Vector3(.58,.32,.56),accent.darkened(.16),-angle,true,95.)
	kiosque.box(t*Vector3(0,3.17,0),Vector3(dim.x,.20,dim.y*.94),stone,-angle,false,130.)
	for n in ceili(dim.x/.72):
		var rib:float=-span+.39+float(n)*.72
		kiosque.box(t*Vector3(rib,3.29,-.03),Vector3(.48,.16,dim.y*.97),stripe.lerp(accent,.24 if n%2==0 else .58),-angle,false,130.)
	var front:=t*Vector3(0,2.97,deep-.24)
	kiosque.box(front,Vector3(dim.x*.72,.33,.13),accent.darkened(.18),-angle,false,120.)
	kiosque.label(caption,front+t.basis*Vector3(0,0,.088),.205,-angle,Color("#fff0d6"))
	fit_arcade_counters90(kiosque,t,dim,-angle,accent,stripe,i)
	# Publish a real striped walking apron in the same activity registry
	# as the rest of the city; these shops do not create extra residents.
	var scheduled:=false
	for sign_z in [1.,-1.]:
		var z:float=sign_z*(deep+.94)
		var walk:=true
		for u:float in [-3.6,-2.4,-1.2,0.,1.2,2.4,3.6]:
			var p:=frame*Vector3(u,0.,z)
			if not square_space87(Vector2(p.x,p.z),trace,.68):
				walk=false
				break
		if walk:
			var group:=13 if i in [0,1] else 0
			kiosque.people_route(group,caption,t*Vector3(-3.6,0,z),t*Vector3(3.6,0,z),.75,
				[1,2],[0,1,3,4,5,6,9,13,17],2)
			scheduled=true
			break
	lit_venues89+=int(scheduled)
	kiosque.finish()
	arcade_practicals88(t,base,span,deep,i)
	var t2:=Transform2D(angle,foot)
	for j in ceili(dim.x/.92):
		for k in ceili(dim.y/.92):
			var p:=Vector2(-span,-deep)+Vector2(j,k)*.92
			var center:=t2*(p+Vector2.ONE*.46)
			if not square_space87(center,trace,.16):continue
			var tile:=PackedVector2Array([t2*p,t2*(p+Vector2(.92,0)),t2*(p+Vector2.ONE*.92),t2*(p+Vector2(0,.92))])
			if tile_path(tile,stone.lerp(stripe,.47 if (j+k+i)%2==0 else .19),Vector2.INF,.180):
				square_paving87+=.8464
	var entry:=frame*Vector3(0,0,deep+.6)
	entrances87.append(entry)
	# Separate light pools at the two real porch edges. Day/night reuses
	# its existing four mobile lamps instead of spawning extra lights.
	for side:float in [-1.,1.]:
		var light_at:=frame*Vector3(side*span*.39,2.59,deep*.37)
		land.day_night_lamp_points.append(light_at)
		venue_lights89.append(light_at)
	rooms87+=1


## Let the civic plaza read as a designed public place from standing height:
## carved paving areas, distinct planted rooms and shaded edges around a
## clear fountain/market spine. All stone follows the real foot surface.
func compose_civic_floor88(mobile:bool)->void:
	var link:=land.get_node_or_null("CivicMarketLink66")
	var trace:PackedVector3Array=link.get_meta("civic_link_route",PackedVector3Array()) if link else PackedVector3Array()
	var center:=FOUNTAIN86
	var precinct:=Rect2(Vector2(-1208.,-354.),Vector2(56.,48.))
	for x in 56:
		for z in 48:
			var start:=precinct.position+Vector2(x,z)
			var q:=start+Vector2.ONE*.5
			var radius:=q.distance_to(center)
			# Preserve the actual fountain, fixtures, and existing at-grade
			# market and road surfaces. Inlays add no physical collision.
			if radius<7.7 or not clear_path77(q,.23):continue
			var axis:float=absf(q.x-center.x)
			var axial:float=absf(q.y-center.y)
			var edge:=minf(minf(x+.5,56.-x-.5),minf(z+.5,48.-z-.5))
			var walkway:=axis<2.8 or axial<2.3
			var ring:=radius>12.2 and radius<14.9
			var grid:=float(posmod(x*9+z*13,23))/22.
			var cream:=Color("#e9d8bd").lerp(Color("#c8c0ab"),grid*.39)
			var sand:=Color("#e1c4a4").lerp(Color("#c9a98b"),grid*.38)
			var border:=Color("#7f9b98").lerp(Color("#b0947f"),grid*.29)
			var floor_tone:=cream.lerp(sand,smoothstep(3.,16.,axis)*.74)
			if ring:
				floor_tone=floor_tone.lerp(border,.72 if radius<13.2 or radius>14.1 else .27)
			elif walkway or edge<1.6:
				floor_tone=floor_tone.lerp(Color("#a68f78"),.36 if edge>.9 else .64)
			elif (x+z)%8==0 or (x-z)%12==0:
				floor_tone=floor_tone.lerp(Color("#a5a08c"),.21)
			var tile:=PackedVector2Array([start,start+Vector2.RIGHT,start+Vector2.ONE,start+Vector2.DOWN])
			# Sit above the older plaza's decorative slab everywhere;
			# avoid the two visual layers flickering into each other.
			if tile_path(tile,floor_tone,Vector2.INF,.252):
				paving88+=1.
	for i in 6:
		var candidate:Vector2=[
			Vector2(-1194.9,-337.3),Vector2(-1193.1,-314.4),Vector2(-1166.3,-338.1),
			Vector2(-1169.2,-314.8),Vector2(-1200.1,-327.1),Vector2(-1160.2,-326.4)][i]
		sculpted_island88(candidate,i,trace,mobile)

func sculpted_island88(desired:Vector2,seed:int,trace:PackedVector3Array,mobile:bool)->void:
	var found:=Vector2.INF
	var heading:=0.
	for radius:float in [0.,1.4,2.4,3.8,5.1]:
		for i in (1 if radius==0. else 12):
			var q:=desired+Vector2.from_angle(float(i)*TAU/12.+.2)*radius
			var turn:=q.direction_to(FOUNTAIN86).angle()+PI*.5
			var matrix:=Transform2D(turn,q)
			var accept:=true
			for c:Vector2 in [Vector2.ZERO,Vector2(-3.1,-1.25),Vector2(-3.1,1.25),
				Vector2(3.1,-1.25),Vector2(3.1,1.25),Vector2(0.,2.05)]:
				if not square_space87(matrix*c,trace,1.14) or absf(land.ground(matrix*c)-land.ground(q))>.29:
					accept=false
					break
			if accept:
				found=q
				heading=turn
				break
		if found.is_finite():break
	if not found.is_finite():return
	var base:Vector3=land.at(found)+Vector3.UP*.252
	var t:=Transform3D(Basis(Vector3.UP,-heading),base)
	var grout:=Color("#9a795f")
	var lip:=Color("#e0c6a5")
	var inlay:=Color("#618482")
	# Tapered mineral retaining edges and a real inner bed, scaled below
	# head height so the visitor still sees the fountain from each room.
	land.flower_box(base,Vector2(5.5,2.03),-heading)
	for u in [-1.,1.]:
		var edge:=t*Vector3(0,.35,u*1.04)
		land.box(edge,Vector3(5.78,.107,.18),lip,false,-heading)
		land.box(edge-Vector3.UP*.18,Vector3(5.61,.14,.08),inlay,false,-heading)
		var corner:=t*Vector3(u*2.83,.24,0)
		land.box(corner,Vector3(.32,.43,1.94),grout,false,-heading)
		land.box(corner+Vector3.UP*.27,Vector3(.41,.10,2.11),lip,false,-heading)
		land.palm(t*Vector3(u*1.42,.34,.02),1.01 if mobile else 1.16)
	var seat:=t*Vector3(0,.13,1.47)
	land.bench(seat,-heading)
	# A readable practical at the outer edge, beside (not on) the
	# promenade. Match the shared ground spill to this real fixture.
	var fitted:=false
	for side:float in [1.,-1.]:
		var place:=t*Vector3(side*3.13,0,1.33)
		var location:=Vector2(place.x,place.z)
		if not square_space87(location,trace,.91):
			continue
		plant_sconce91(place,-heading,i_from_seed91(seed,side))
		fitted=true
		break
	if not fitted:
		land.day_night_lamp_points.append(t*Vector3(2.62,2.41,1.49))
	for j in 6:
		var p:=t*Vector3(-2.01+float(j)*.81,.41,.38)
		land.flower_box(p-Vector3.UP*.10,Vector2(.59,.43),-heading)
	var polygon:=outline74(found,Vector2(5.83,2.14),-heading,.26)
	var bounds:=Rect2(polygon[0],Vector2.ZERO)
	for p in polygon:bounds=bounds.expand(p)
	solid_quads74.append(polygon)
	obstacles.append(bounds)
	planters88+=1


func arcade_practicals88(t:Transform3D,base:Vector3,span:float,deep:float,index:int)->void:
	var glazing:=SphereMesh.new()
	glazing.radius=.057
	glazing.height=.115
	glazing.radial_segments=7
	glazing.rings=3
	var meter:=ceili((span*2.-.54)/.40)
	var strip:=MultiMesh.new()
	strip.transform_format=MultiMesh.TRANSFORM_3D
	strip.mesh=glazing
	strip.instance_count=meter*2
	for row in 2:
		for i in meter:
			var x:float=(float(i)/float(maxi(1,meter-1))-.5)*(span*2.-.55)
			var sag:=.10*(1.-pow(absf(x)/maxf(1.,span),2.))
			var z:float=deep*(.79 if row==0 else -.72)
			var p:=t*Vector3(x,2.88-sag,z)
			strip.set_instance_transform(row*meter+i,Transform3D(Basis.IDENTITY,p))
	var fixture:=MultiMeshInstance3D.new()
	fixture.name="Actual lit bulbs along the arcade_%d" % index
	fixture.multimesh=strip
	fixture.material_override=ShaderMaterial.new()
	(fixture.material_override as ShaderMaterial).shader=PRACTICAL88
	fixture.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fixture)
	fixture.global_position=land.to_global(base)


## Use the back third of the arcade rather than enclosing the public walk.
## Each roof houses one actual recognizable use, not three identical plinths.
func fit_arcade_counters90(k:Node3D,t:Transform3D,dim:Vector2,yaw:float,accent:Color,stone:Color,kind:int)->void:
	var depth:=dim.y*.5
	var back:=-depth*.58
	var unit:=dim.x*.228
	var framing:=accent.darkened(.29)
	var wood:=Color("#ae8263")
	var ceramic:=accent.lerp(Color("#ece2c0"),.41)
	var roof_tint:=accent.lerp(stone,.62)
	# Shading slats, two small outer seats and a distributed warm fascia.
	for i in 12:
		var x:float=(float(i)-5.5)*dim.x*.072
		k.box(t*Vector3(x,3.012,-depth*.31),Vector3(dim.x*.039,.10,dim.y*.67),
			roof_tint.lerp(wood,.12*(i%3)),yaw,false,110.)
	for bay in 3:
		var x:float=(float(bay)-1.)*dim.x*.255
		var center:=t*Vector3(x,.45,back)
		k.box(center,Vector3(unit,.90,1.20),framing,yaw,true,120.)
		k.box(center+Vector3.UP*.49,Vector3(unit+.14,.12,1.29),stone,yaw,false,120.)
		k.box(t*Vector3(x,.60,back+.616),Vector3(unit*.92,.29,.05),ceramic,yaw,false,120.)
		for side in [-1,1]:
			var pos:=t*Vector3(x+unit*.40*float(side),1.39,back-.447)
			k.box(pos,Vector3(.086,.95,.092),wood,yaw,false,120.)
		k.box(t*Vector3(x,1.47,back-.39),Vector3(unit,.076,.42),wood,yaw,false,120.)
		k.box(t*Vector3(x,1.92,back-.39),Vector3(unit,.071,.38),ceramic,yaw,false,120.)
		for j in 8:
			var u:float=(float(j)/7.-.5)*unit*.83
			match kind:
				0: # Bookseller: upright colored spines, plus folios stacked below.
					var tone:Color=[Color("#bd8879"),Color("#7f958c"),Color("#cba477"),Color("#8d7696")][(j+bay)%4]
					var rise:=.17+float(posmod(j*7+bay,5))*.045
					k.box(t*Vector3(x+u,1.51+rise*.5,back-.31),Vector3(unit*.102,rise,.24),tone,yaw,false,105.)
					if j%2==0:k.box(t*Vector3(x+u,1.01,back+.16),Vector3(.28,.11,.31),tone.lightened(.18),yaw+.10,false,85.)
				1: # Bolts of coloured fabric in two registers.
					var tone:Color=[Color("#bd7f65"),Color("#70918f"),Color("#ddba7d"),Color("#937491")][(j+2*bay)%4]
					k.box(t*Vector3(x+u,1.05,back+.22),Vector3(unit*.104,.17+float(j%2)*.07,.38),tone,yaw+.06*float(j%2),false,105.)
					k.box(t*Vector3(x+u,1.60,back-.25),Vector3(unit*.107,.183,.36),tone.darkened(.18),yaw,false,105.)
				2: # Café: shelf of cups and taller bottles, clear serving edge.
					var tone:Color=[Color("#b2bcba"),Color("#d3a772"),Color("#85a390"),Color("#b18871")][(j+bay)%4]
					k.box(t*Vector3(x+u,1.58+.04*float(j%3),back-.27),Vector3(.135,.15+.075*float(j%3),.15),tone,yaw,false,95.)
					if j%2==1:k.box(t*Vector3(x+u,1.05,back+.22),Vector3(.15,.16,.17),stone,yaw,false,85.)
				_:
					var tone:Color=[Color("#9ebbaa"),Color("#b78174"),Color("#cdab87"),Color("#8197b3")][(j+bay)%4]
					var h:=.22+.025*float(j%4)
					k.box(t*Vector3(x+u,1.52+h*.5,back-.25),Vector3(unit*.092,h,.08),tone,yaw,false,105.)
					if j%3==0:k.box(t*Vector3(x+u,1.03,back+.07),Vector3(.28,.14,.27),stone,yaw,false,85.)
	var face:=t*Vector3(0,2.50,back-.075)
	var texts:=["LIBRI USATI","TESSUTI E STOFFE","CAFFÈ · BAR","BIGLIETTERIA"]
	k.box(face,Vector3(dim.x*.51,.32,.11),framing,yaw,false,110.)
	k.label(texts[kind%4],face+t.basis*Vector3(0,0,.057),.154,yaw,Color("#fff0ce"))


func i_from_seed91(seed:int,side:float)->int:
	return seed*2+int(side>0.)

func plant_sconce91(foot:Vector3,yaw:float,index:int)->void:
	var ink:=Color("#4f6966")
	var trim:=Color("#ad8d70")
	var p:=foot
	land.box(p+Vector3.UP*.097,Vector3(.32,.19,.32),trim,false,yaw)
	land.box(p+Vector3.UP*.78,Vector3(.137,1.49,.137),ink,false,yaw)
	land.box(p+Vector3.UP*1.53,Vector3(.29,.084,.29),ink,false,yaw)
	land.box(p+Vector3.UP*1.86,Vector3(.285,.085,.285),ink,false,yaw)
	var lantern:=MeshInstance3D.new()
	lantern.name="Planted plaza lamp %d"%index
	var lens:=BoxMesh.new()
	lens.size=Vector3(.212,.293,.212)
	lantern.mesh=lens
	var glowing:=ShaderMaterial.new()
	glowing.shader=PRACTICAL88
	lantern.material_override=glowing
	lantern.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lantern)
	lantern.global_position=land.to_global(p+Vector3.UP*1.69)
	lantern.rotation.y=yaw
	var emitter:=p+Vector3.UP*1.65
	land.day_night_lamp_points.append(emitter)
	venue_lights89.append(emitter)
