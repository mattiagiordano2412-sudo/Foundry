extends "res://scripts/island/marina_transition77.gd"
## Landings between the main road, public pavement and existing businesses.
## Visitor space never borrows a driving lane, a loading pad or a fleet spawn.
const LAYOUT80 := [
	{"name":"Valle","child":"ValleExchange80","bounds":Rect2(177.5,351.,116.,161.),"tiles":[
		[Vector2(197.4,371.8),Vector2(22.,15.),-.10],[Vector2(210.8,380.4),Vector2(16.2,21.7),.12],
		[Vector2(201.8,395.2),Vector2(23.,17.),.03],[Vector2(210.2,417.0),Vector2(15.,18.),.08],
		[Vector2(219.0,427.4),Vector2(21.,15.),.09],[Vector2(214.8,406.0),Vector2(20.,18.5),-.11],
		[Vector2(198.8,385.5),Vector2(27.,15.),-.12],
	],"halls":[
		[Vector2(220.0,374.0),Vector2(18.5,12.5),-.11,3,0,"EMPORIO DELLA VALLE",Color("#cfad92")],
		[Vector2(219.0,401.0),Vector2(19.0,13.3),-.05,4,1,"PIAZZA DEL MERCATO",Color("#a3b6a8")],
		[Vector2(222.0,425.5),Vector2(20.0,12.4),.15,3,2,"LABORATORIO CICLI",Color("#bf967c")],
		[Vector2(199.0,369.0),Vector2(15.8,10.8),-.20,2,0,"CASA DELL'OROLOGIO",Color("#d4bb9b")],
		[Vector2(230.0,452.0),Vector2(14.1,10.1),-.15,3,1,"LOGGIA DEGLI ARTIGIANI",Color("#caba97")],
		[Vector2(238.5,421.0),Vector2(11.9,8.35),.06,2,0,"ARCHIVIO CIVICO",Color("#b1c6b3")],
		[Vector2(230.0,474.0),Vector2(13.6,8.4),.06,2,2,"PICCOLO TEATRO",Color("#c5968c")],
	],"shelters":[Vector2(197.8,378.1),Vector2(206.0,388.0),Vector2(199.3,414.7)],
	"tint":Color("#c1b09c"),"detail":Color("#5e8383"),"port":false},
	{"name":"Porto","child":"PortoExchange80","bounds":Rect2(-1715.,-978.,220.,127.),"tiles":[
		[Vector2(-1640.6,-914.0),Vector2(26.,15.),.02],[Vector2(-1643.3,-895.0),Vector2(21.,15.),-.02],
		[Vector2(-1636.3,-877.7),Vector2(23.,16.),.02],[Vector2(-1608.2,-907.0),Vector2(27.,17.),.05],
		[Vector2(-1585.4,-874.0),Vector2(23.3,17.1),-.24],
	],"halls":[
		[Vector2(-1635.0,-875.0),Vector2(18.4,11.3),.15,3,0,"CAPITANERIA OVEST",Color("#a8b8b2")],
		[Vector2(-1642.0,-912.5),Vector2(18.1,10.4),.05,2,1,"IMBARCO E VIVERI",Color("#ba9781")],
		[Vector2(-1610.0,-884.4),Vector2(19.,11.),.1,2,2,"PONTILE SERVIZI",Color("#b7ad9a")],
		[Vector2(-1591.0,-917.8),Vector2(16.,10.4),.05,3,1,"RETI E ATTREZZI",Color("#a4b8ac")],
	],"shelters":[Vector2(-1645.5,-905.5),Vector2(-1631.2,-893.9),Vector2(-1616.7,-906.1),Vector2(-1589.0,-875.0),Vector2(-1563.5,-889.0),Vector2(-1550.2,-891.9)],
	"tint":Color("#aaa79c"),"detail":Color("#466e72"),"port":true},
]
var landings80:=0
var area80:=0.
var plaza_probes80:=PackedVector3Array()
var pavilions80:=PackedVector3Array()
var cover_world80:Array[Dictionary]=[]
var design80:Dictionary={}
var stream80:SurfaceTool
var ramps80:SurfaceTool

static func install_arrivals(region:Node3D,mobile:bool) -> void:
	for kit:Dictionary in LAYOUT80:
		var site:=new()
		site.name=kit.child
		site.land=region
		site.design80=kit
		site.plan_bounds=kit.bounds
		region.add_child(site)
		await site.assemble_arrival(mobile)

func assemble_arrival(mobile:bool) -> void:
	await land.world_slice()
	setup_mats()
	for route:PackedVector2Array in land.walking_routes:
		for q:Vector2 in route:
			if plan_bounds.grow(34).has_point(q):
				old_paths.append(route)
				break
	collect_solids(land)
	if not design80.port:
		# Raised garden edges in the inherited east landing are present
		# even where the very old reserve registry only records the lot.
		index_arrival_border80(Vector2(188.,440.4),Vector2(1.48,3.6))
		index_arrival_border80(Vector2(203.6,440.75),Vector2(1.48,4.4))
		index_arrival_border80(Vector2(183.64,425.06),Vector2(.16,.16))
		index_arrival_border80(Vector2(183.64,430.34),Vector2(.16,.16))
		index_arrival_border80(Vector2(184.62,437.2),Vector2(.58,2.18))
	mesh77=batch_stream()
	stream80=batch_stream()
	ramps80=batch_stream()
	if design80.port:
		fill_harbor_routes80()
	else:
		fill_valle_routes80()
	for offered in design80.halls:
		await land.world_slice()
		var spec:Array=offered.duplicate()
		var p:=find_parcel(spec)
		if not p.is_finite(): continue
		var dims:Vector2=spec[1]
		var yaw:float=spec[2]
		var polygon:=outline74(p,dims,yaw,.84)
		var b:=Rect2(polygon[0],Vector2.ZERO)
		for point in polygon:b=b.expand(point)
		solid_quads74.append(polygon)
		obstacles.append(b)
		var hall:=new()
		add_child(hall)
		hall.setup_mats()
		hall.design80=design80
		hall.global_position=land.to_global(land.at(p))
		hall.begin(design80.name+" | "+str(spec[6]),mobile)
		hall.glazing=hall.batch_stream()
		hall.glass_mat.set_shader_parameter("glass",Color("#5e9d9c") if not design80.port else Color("#528798"))
		hall.glass_mat.set_shader_parameter("warm",Color("#ffd69c"))
		hall.occupied_row80(dims,yaw,spec[3],spec[4],spec[5],spec[6])
		landings80+=hall.landings80
		hall.node_mesh(hall.glazing,"Lit entrances and upper-floor glazing",hall.glass_mat)
		for key in hall.surface_batches:
			var layer:Dictionary=hall.surface_batches[key]
			hall.node_mesh(layer.stream,layer.label,layer.material)
		hall.finish()
		land.reserved_lots.append(b)
		land.record(spec[5],&"edificio",land.at(p))
		parcels77.append({"location":p,"size":dims,"yaw":yaw,"floors":spec[3],"name":spec[5]})
	await configure_paths()
	for i in parcels77.size():
		build_forecourt(parcels77[i],i)
	build_transitions80()
	bay_plazas80()
	build_shelters80(mobile)
	street_contact80()
	var mat:=ShaderMaterial.new()
	mat.shader=WEST_STONE74
	mat.set_shader_parameter("finish_detail",CEMENT80)
	if paving77>0:node_mesh(mesh77,"Forecourts with walked building thresholds",mat)
	if area80>0.:node_mesh(stream80,"Patterned public landing set into the existing sidewalk",mat)
	if not links77.is_empty():
		node_mesh(ramps80,"Walkable ramps over existing curbs and loading pads",mat,true)
		var walk:=get_node_or_null("Walkable ramps over existing curbs and loading pads")
		if walk:
			for n in walk.find_children("*","CollisionShape3D",true,false):
				if n.shape is ConcavePolygonShape3D:
					n.shape.backface_collision=true
	land.flush()
	set_meta("arrival80",{"sites":parcels77,"paths":links77,"area":area80,"probes":plaza_probes80,
		"pavilions":pavilions80,"cover":cover_world80,"frontage":landings80,"metres":paths77})
	print("ARRIVAL80 ",design80.name," lots=",parcels77," paths=",links77.size()," area=",area80,
		" probes=",plaza_probes80.size()," covers=",pavilions80.size()," frontage=",landings80," metres=",paths77)
const CEMENT80 := preload("res://assets/environment/art_marina/court-stone.jpg")

func index_arrival_border80(center:Vector2,dims:Vector2)->void:
	var outline:=outline74(center,dims,0.,.75)
	var b:=Rect2(outline[0],Vector2.ZERO)
	for p in outline:b=b.expand(p)
	obstacles.append(b)
	solid_quads74.append(outline)

func nearest_walk(q:Vector2) -> Vector2:
	var chosen:=Vector2.INF
	var best:=INF
	for trace:PackedVector2Array in old_paths:
		for i in range(1,trace.size()):
			var a:=trace[i-1]
			var b:=trace[i]
			if minf(a.distance_squared_to(q),b.distance_squared_to(q))>10000. and a.distance_to(b)<20.:continue
			var projected:=Geometry2D.get_closest_point_to_segment(q,a,b)
			for p in [projected,a.lerp(b,.25),a.lerp(b,.75)]:
				var d:float=p.distance_squared_to(q)
				if d>=best:continue
				if clear_path77(p,.77):
					best=d
					chosen=p
	return chosen

func fill_valle_routes80() -> void:
	# Register the existing widened width, positioning the ties on the
	# far side of the travelled lane instead of inventing a parallel road.
	var side:=PackedVector2Array()
	for i in range(365,443,3):
		var z:=float(i)
		for n in range(0,125):
			var x:=171.+float(n)*.13
			var q:=Vector2(x,z)
			if not land.is_road_lane(q,1.9) and land.ground(q)>.74:
				side.append(q+Vector2(2.2,0))
				break
	if side.size()>6:old_paths.append(side)

func fill_harbor_routes80() -> void:
	# The original port walk along the inlet is geometry, not all its
	# vertices are in walking_routes. Sample its true shoulders.
	for x in [-1646.1,-1639.2,-1619.5]:
		var side:=PackedVector2Array()
		for iz in range(-927,-872,3):
			var q:=Vector2(float(x),float(iz))
			if not land.is_road_lane(q,1.8) and land.ground(q)>.79:
				side.append(q)
			elif side.size()>4:
				old_paths.append(side)
				side=PackedVector2Array()
			else:
				side=PackedVector2Array()
		if side.size()>4:old_paths.append(side)

func occupied_row80(dim:Vector2,yaw:float,levels:int,mode:int,caption:String,tone:Color) -> void:
	var basis:=Basis(Vector3.UP,yaw)
	var t:=Transform3D(basis,Vector3.ZERO)
	var high:=4.17+float(levels-1)*2.65
	var edge:=tone.lerp(Color("#e1d8c0"),.45)
	var ink:Color=design80.detail
	solid(t*Vector3(0,high*.5-.025,0),Vector3(dim.x,high+.05,dim.y),yaw)
	if design80.port and mode!=2:
		var roof_span:=dim.x/(3. if mode==1 else 2.)
		for k in (3 if mode==1 else 2):
			var x:float=(float(k)+.5)*roof_span-dim.x*.5
			box(t*Vector3(x,high+.54,0),Vector3(roof_span*.91,.42,dim.y+.82),ink.darkened(.21),yaw,true,250.)
			box(t*Vector3(x,high+.88,-.36),Vector3(roof_span*.32,.34,dim.y*.72),edge,yaw,true,260.)
	else:
		coast_slab(t*Vector3(0,high+.08,0),Vector3(dim.x+.6,.27,dim.y+.49),yaw,edge)
		var shade:=ink.lerp(Color("#d8b7a0"),.31)
		box(t*Vector3(-dim.x*.17,high+.75,-dim.y*.10),Vector3(dim.x*.43,1.30,dim.y*.36),shade,yaw,true,200.)
	for i in 4:
		var angle:=yaw+PI*.5*float(i)
		var b:=Basis(Vector3.UP,angle)
		var w:=dim.x if i%2==0 else dim.y
		var d:=dim.y if i%2==0 else dim.x
		var face:=Transform3D(b,b*Vector3(0,0,d*.5))
		skin(face*Vector3(0,high*.50,.044),Vector2(w,high),false,angle,ceramic_wall(mode),
			"Textured wall beside upper floors",tone,Vector2(w*.26,high*.26))
		var bays:=maxi(2,roundi(w/3.3))
		var step:=w/float(bays)
		for j in bays:
			var u:float=(float(j)+.5)*step-w*.5
			for floor_i in range(1,levels):
				var z:=4.16+(float(floor_i)-.5)*2.62
				pane(face*Vector3(u,z,.104),Vector2(step*.72,1.56 if design80.port else 1.88),angle)
				if not design80.port:
					box(face*Vector3(u,z-.91,.27),Vector3(step*.80,.15,.46),edge,angle,false,145.)
			if i in [0,1] and j%2==0 or i==0 and not design80.port:
				var tall_g:=2.17 if design80.port else 2.66
				var shade:=ink.lightened(.11+float(j%2)*.08)
				pane(face*Vector3(u,tall_g*.5+.17,.20),Vector2(step*.82,tall_g),angle)
				box(face*Vector3(u-step*.43,1.78,.52),Vector3(.28,3.54,.56),shade,angle,false,140.)
				box(face*Vector3(u,2.95 if design80.port else 2.82,.81),Vector3(step*.92,.17,1.32),shade,angle,false,190.)
				for y in [1.32,2.11]:
					box(face*Vector3(u,float(y),.25),Vector3(step*.79,.083,.15),edge,angle,false)
				landings80+=1
			elif j%2==1 and i!=0:
				box(face*Vector3(u,1.32,.154),Vector3(step*.69,2.59,.23),ink.darkened(.18),angle,false)
	box(t*Vector3(0,3.73,dim.y*.5+.145),Vector3(dim.x*.82,.42,.18),ink.darkened(.27),yaw,false,260.)
	label(caption,t*Vector3(0,3.73,dim.y*.5+.256),.25 if design80.port else .29,yaw,Color("#fff0cf"))

func bay_plazas80() -> void:
	for row in design80.tiles:
		var center:Vector2=row[0]
		var dim:Vector2=row[1]
		var yaw:float=row[2]
		var rot:=Transform2D(yaw,center)
		var cells:=Vector2i((dim/1.49).ceil())
		var span:=dim/Vector2(cells)
		for i in cells.x:
			for j in cells.y:
				var a:Vector2=-dim*.50+span*Vector2(i,j)
				if ((a+span*.5)/(dim*.50)).length_squared()>1.62:continue
				var pts:=PackedVector2Array([rot*a,rot*(a+Vector2(span.x,0)),rot*(a+span),rot*(a+Vector2(0,span.y))])
				var accepted:=true
				for p in pts:
					if land.is_road_lane(p,.22) or land.ground(p)<.77 or land.ground(p)>19.:
						accepted=false
						break
					for q in solid_quads74:
						if Geometry2D.is_point_in_polygon(p,q):
							accepted=false
							break
					if not accepted:break
				if design80.port and Rect2(-1654.5,-901.66,4.14,4.14).grow(.60).has_point((pts[0]+pts[2])*.50):
					# Keep the inherited raised quay furniture unmodified;
					# this inset shows its actual material instead of
					# painting across its uneven platform and bollards.
					continue
				if not accepted or not clear_path77((pts[0]+pts[2])*.50,.63):continue
				var arms:=PackedVector3Array()
				var border:Color=design80.detail
				var tint:Color=design80.tint
				for p in pts:arms.append(land.at(p)+Vector3.UP*(.153 if design80.port else .173))
				if i in [2,cells.x-3] or j in [1,cells.y-2]:
					tint=tint.lerp(border,.48)
				elif (i+j)%8 in [1,2]:
					tint=tint.lerp(Color("#e1cb9e"),.26)
				put_quad(stream80,arms[0],arms[1],arms[2],arms[3],pts[0]*.39,pts[1]*.39,pts[2]*.39,pts[3]*.39,tint)
				area80+=span.x*span.y
				if (i+j)%13==2:plaza_probes80.append((arms[0]+arms[2])*.50)
				if i%6==1 and j%3==1 and is_instance_valid(land.detail_dressing):
					land.detail_dressing.record_quad(arms[0],arms[1],arms[3],arms[2],1)

func build_transitions80() -> void:
	# The inherited sidewalks can sit a few inches above ground. A visual
	# ribbon alone cannot bridge that collider edge: add a gradual real
	# walkable ramp, wide enough for a controller-driven character.
	for i in links77.size():
		var route:PackedVector3Array=links77[i]
		var lifted:=PackedVector3Array()
		var edges:Array[PackedVector3Array]=[]
		var offset:=0.
		var cumulative:=PackedFloat32Array([0.])
		for j in range(1,route.size()):
			offset+=route[j].distance_to(route[j-1])
			cumulative.append(offset)
		for j in route.size():
			var p:=route[j]
			var a:=route[maxi(0,j-1)]
			var b:=route[mini(route.size()-1,j+1)]
			var axis:=Vector2(b.x-a.x,b.z-a.z).normalized()
			if axis.is_zero_approx():axis=Vector2.RIGHT
			var normal:=axis.orthogonal()
			var ease:=smoothstep(0.,3.8,cumulative[j])
			# Stay just above the old city sidewalk all the way to its tie.
			var lift:=lerpf(-.021,.312,ease)
			var q:=Vector2(p.x,p.z)
			lifted.append(land.at(q)+Vector3.UP*lift)
			var span:=1.29
			var left:=q+normal*span
			var right:=q-normal*span
			edges.append(PackedVector3Array([land.at(left)+Vector3.UP*lift,land.at(right)+Vector3.UP*lift]))
		for j in range(1,edges.size()):
			var c:PackedVector3Array=edges[j-1]
			var d:PackedVector3Array=edges[j]
			var q0:=Vector2(c[0].x,c[0].z)
			var q1:=Vector2(c[1].x,c[1].z)
			var q2:=Vector2(d[1].x,d[1].z)
			var q3:=Vector2(d[0].x,d[0].z)
			var stone:Color=design80.tint
			var normal:Vector3=(d[1]-c[0]).cross(c[1]-c[0])
			var tone:=stone.darkened(.012*float(j%4))
			if normal.y>=0.:
				put_quad(ramps80,c[0],c[1],d[1],d[0],q0*.35,q1*.35,q2*.35,q3*.35,tone)
			else:
				put_quad(ramps80,c[0],d[0],d[1],c[1],q0*.35,q3*.35,q2*.35,q1*.35,tone)
		links77[i]=lifted

func street_contact80() -> void:
	if not design80.port:
		# Give the remaining green a low shaped edge and a reason to exist,
		# instead of letting the lawn run straight into the walking line.
		for q:Vector2 in [Vector2(196.5,382.4),Vector2(205.9,387.2),Vector2(210.7,396.1)]:
			if not clear_path77(q,2.1) or land.point_reserved(q,.35):continue
			var p:Vector3=land.at(q)+Vector3.UP*.174
			land.flower_box(p,Vector2(3.43,1.31),-.14)
			land.bench(p+Vector3(.0,0,1.23),-.14)
			if q.x>200.:land.lamp(p+Vector3(1.37,0,1.04),PI*.5)
		return
	# Working harbour promenade, just outside the already used cargo lane.
	# Its roof and footings stay clear of both road cells and the berth.
	var ink:=Color("#466d72")
	for q:Vector2 in [Vector2(-1650.,-907.),Vector2(-1649.0,-899.),Vector2(-1648.4,-889.),Vector2(-1645.0,-898.),Vector2(-1644.5,-885.)]:
		var accepted:=true
		for delta:Vector2 in [Vector2.ZERO,Vector2(-1.43,-4.55),Vector2(-1.43,4.55),Vector2(1.43,4.55),Vector2(1.43,-4.55)]:
			if not clear_path77(q+delta,.32):
				accepted=false
				break
		for car:Vector2 in land.road_keep_clear:
			if car.distance_squared_to(q)<35.:accepted=false
		for other:Vector3 in pavilions80:
			if Vector2(other.x,other.z).distance_squared_to(q)<55.:accepted=false
		if not accepted:continue
		var p:Vector3=land.at(q)+Vector3.UP*.151
		var a:=p-Vector3(0,0,4.31)
		var b:=p+Vector3(0,0,4.31)
		for edge:Vector3 in [a,b]:
			for side in [-1,1]:
				var foot:=edge+Vector3(float(side)*1.30,0,0)
				land.box(foot+Vector3.UP*1.50,Vector3(.21,3.0,.22),ink.darkened(.22),false)
				land.box(foot+Vector3.UP*.19,Vector3(.34,.38,.35),ink.lightened(.13),false)
		land.box(p+Vector3.UP*3.04,Vector3(2.98,.16,9.12),ink,false)
		land.box(p+Vector3.UP*2.88,Vector3(3.16,.19,9.34),Color("#cba981"),false)
		for n in 12:
			var u:float=(float(n)-5.5)*.72
			var color:=ink.lerp(Color("#9bb6af"),.24*float(n%2))
			land.box(p+Vector3(0,3.13,u),Vector3(3.05,.10,.53),color,false)
			if n%3==0:
				land.box(p+Vector3(-1.48,2.79,u),Vector3(.041,.032,.42),Color("#ffcf83"),false)
		land.lettering("BANCHINA OVEST",p+Vector3(-1.57,2.88,0),.32,Color("#fff0bd"),-PI*.5)
		land.bench(p+Vector3(.74,0,1.2),PI*.5)
		land.bench(p+Vector3(.74,0,-1.2),PI*.5)
		land.day_night_lamp_points.append(p+Vector3(-.72,2.61,2.44))
		land.day_night_lamp_points.append(p+Vector3(-.72,2.61,-2.44))
		cover_world80.append({"center":p,"roof_y":p.y+3.03})
		pavilions80.append(p)
		break

func build_shelters80(mobile:bool) -> void:
	var tint:Color=design80.detail
	var offerings:Array=design80.shelters.duplicate()
	for route:PackedVector3Array in links77:
		if route.size()<4:continue
		var point:=route[route.size()/2]
		var ahead:=route[route.size()/2+1]
		var lateral:=Vector2(point.z-ahead.z,ahead.x-point.x).normalized()*4.1
		var q:=Vector2(point.x,point.z)
		offerings.append(q+lateral)
		offerings.append(q-lateral)
	var compact:=.76 if design80.port else 1.0
	for location in offerings:
		if pavilions80.size()>=4:break
		var try_place:=Vector2.INF
		for distance_value:float in [0.,3.5,5.5,7.8,10.4,13.5,17.4,22.0]:
			for i in (1 if distance_value==0. else 12):
				var q:Vector2=location+Vector2.from_angle(float(i)*TAU/12.+.32)*distance_value
				var clear:=true
				for v in [Vector2.ZERO,Vector2(-1.6,-3.3),Vector2(1.6,-3.3),Vector2(-1.6,3.3),Vector2(1.6,3.3)]:
					if not clear_path77(q+v*compact,.37) or land.point_reserved(q+v*compact,.15):
						clear=false
						break
				if clear:
					for old in pavilions80:
						if Vector2(old.x,old.z).distance_squared_to(q)<82.:clear=false
				if clear:
					try_place=q
					break
			if try_place.is_finite():break
		if not try_place.is_finite():continue
		var p:Vector3=land.at(try_place)+Vector3.UP*.15
		for x in [-1.4,1.4]:
			for z in [-3.02,3.02]:
				var footing:=p+Vector3(x*compact,0,z*compact)
				land.box(footing+Vector3.UP*1.39,Vector3(.17,2.78,.17),tint.darkened(.20),false)
				land.box(footing+Vector3.UP*.14,Vector3(.38,.28,.38),tint.lightened(.12),false)
		land.box(p+Vector3.UP*2.85,Vector3(3.43*compact,.17,6.43*compact),tint,false)
		land.box(p+Vector3.UP*2.72,Vector3(3.52*compact,.097,6.51*compact),tint.lightened(.37),false)
		for n in 5:
			land.box(p+Vector3((-1.24+float(n)*.62)*compact,2.98,0),Vector3(.10,.12,6.08*compact),tint.lightened(.16),false)
		land.lettering("IMBARCHI  /  SERVIZI" if design80.port else "VALLE  /  FERMATA",p+Vector3(-1.75*compact,2.71,0),.21,Color("#fff3d4"),-PI*.5)
		land.bench(p+Vector3(1.05,.014,.1),PI*.5)
		land.day_night_lamp_points.append(p+Vector3.UP*2.59)
		pavilions80.append(p)
		cover_world80.append({"center":p,"roof_y":p.y+2.86})
