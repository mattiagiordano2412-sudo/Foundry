extends "res://scripts/island/marina_art_edge.gd"
## Carries the western quay inland. All dimensions in actual playable metres.
const AIM74 := [
	[Vector2(1214,1128),Vector2(17,12),2.82,5,0,"CASA AZZURRA",Color("#abd6ce")],
	[Vector2(1236,1118),Vector2(19,13),2.96,9,3,"TORRE DEL SOLE",Color("#c5dadb")],
	[Vector2(1240,1141),Vector2(15,10),2.82,4,0,"VIA DELLE BOE",Color("#e0a389")],
	[Vector2(1270,1106),Vector2(14,11),.67,7,1,"HOTEL GIADA",Color("#e5c7a2")],
	[Vector2(1284,1133),Vector2(16,12),2.75,4,2,"MERCATO DELLE BARCHE",Color("#8fbfba")],
	[Vector2(1289,1129),Vector2(14,10),.59,10,4,"TORRE CONCHIGLIA",Color("#a6c8c9")],
	[Vector2(1320,1124),Vector2(16,11),.88,5,0,"CORTE AMBRA",Color("#dfa287")],
	[Vector2(1343,1118),Vector2(16,12),1.82,7,1,"PALAZZO ELIO",Color("#e6cca2")],
	[Vector2(1358,1134),Vector2(15,10),.88,9,3,"VETRI DELLA BAIA",Color("#8bb8c8")],
	[Vector2(1355,1154),Vector2(15,10),2.99,4,2,"PORTICI DEL SOLE",Color("#88b8b2")],
	[Vector2(1342,1167),Vector2(16,10),2.84,5,0,"LA PERLA",Color("#dfac99")],
	[Vector2(1268,1185),Vector2(13,10),2.70,4,2,"OFFICINE DEL VENTO",Color("#a7c7bc")],
	[Vector2(1321,1107),Vector2(13,10),.28,7,3,"TORRE RAME",Color("#d4bb9e")],
	[Vector2(1367,1107),Vector2(12,9),.48,5,0,"CASA DEI PINI",Color("#baada1")],
	[Vector2(1241,1130),Vector2(12,9),-.11,5,2,"GALLERIA DELLE VELE",Color("#88b6b9")],
	[Vector2(1224,1185),Vector2(12,9),2.78,4,1,"CASA DELLE RETI",Color("#e7ad89")],
]
const INFILL76 := [
	[Vector2(1172,1145),Vector2(23,13),.10,6,2,"MERCATO DEL SALE",Color("#d0a08d")],
	[Vector2(1197,1159),Vector2(17,14),.65,11,4,"RESIDENZE CORALLO",Color("#d1c2a8")],
	[Vector2(1210,1175),Vector2(21,11),.18,5,0,"CORTE DEL PORTO",Color("#81b8bb")],
	[Vector2(1236,1191),Vector2(20,14),.17,8,1,"HOTEL AURORA",Color("#dbab90")],
	[Vector2(1256,1204),Vector2(25,11),.22,5,2,"GALLERIA PACIFICO",Color("#a3c6b7")],
	[Vector2(1283,1197),Vector2(16,12),2.88,10,3,"TORRE DEL FARO",Color("#a2bfc9")],
	[Vector2(1299,1212),Vector2(21,12),2.87,6,0,"CORTE DEL MARE",Color("#e9c9ae")],
	[Vector2(1317,1199),Vector2(22,12),.04,7,1,"CINEMA MIRAMAR",Color("#bea498")],
]
const Terrace74 := preload("res://scripts/island/audit_ground_fix.gd")
const WEST_BOUNDS74 := Rect2(1127.,1098.,266.,133.)
const LINK_GALLERIES76 := [Vector2(1188.,1151.),Vector2(1227.,1168.),Vector2(1268.,1179.),Vector2(1309.,1186.),Vector2(1331.,1182.)]
const CourtWalk74 := [[Vector2(1241,1140),Vector2(1270,1140),Vector2(1295,1145),Vector2(1309,1150),Vector2(1324,1158),Vector2(1343,1165),Vector2(1362,1174)],
	[Vector2(1284,1119),Vector2(1297,1114),Vector2(1310,1117),Vector2(1322,1127)]]
const GLOBE74 := preload("res://assets/environment/art_marina/quay_globe74.gdshader")
const WEST_STONE74 := preload("res://assets/environment/art_marina/quay_court74.gdshader")
var solid_quads74:Array[PackedVector2Array]=[]
var old_walks74:Array[PackedVector2Array]=[]
var links74:Array[Dictionary]=[]
var access74:Array[PackedVector3Array]=[]
var pieces74:=0
var public_length74:=0.0
var routes_surface74:SurfaceTool
var lamps74:=0
static var globe_shape74:=SphereMesh.new()
static var globe_material74:ShaderMaterial

static func attach(region:Node3D,mobile:bool) -> void:
	var cell:=new()
	cell.name="MarinaWestQuarter74"
	region.add_child(cell)
	cell.land=region
	await cell.mount_west74(mobile)

func mount_west74(mobile:bool) -> void:
	await land.world_slice()
	setup_mats()
	for route in land.walking_routes:
		var near:=false
		for point:Vector2 in route:
			if WEST_BOUNDS74.grow(20.).has_point(point):
				near=true
				break
		if near:old_walks74.append(route)
	collect_west_solids74(land)
	var apron:=batch_stream()
	routes_surface74=batch_stream()
	var catalogue:=AIM74+INFILL76
	for i in catalogue.size():
		await land.world_slice()
		var design:Array=catalogue[i].duplicate()
		var accepted:=find_west_lot74(design)
		if not accepted.is_finite():continue
		design[0]=accepted
		var render_cell:=new()
		add_child(render_cell)
		render_cell.setup_mats()
		render_cell.global_position=land.to_global(land.at(accepted))
		render_cell.begin("QuaiWest_%02d" % i,mobile)
		render_cell.glazing=render_cell.batch_stream()
		render_cell.glass_mat.set_shader_parameter("glass",Color("#459ab2").lerp(Color("#9bcdd2"),.19*float(i%3)))
		render_cell.glass_mat.set_shader_parameter("warm",Color("#ffc276"))
		render_cell.facades(design[1],design[2],design[3],design[4],design[5],design[6])
		render_cell.node_mesh(render_cell.glazing,"Tall cyan glazing",render_cell.glass_mat)
		for key in render_cell.surface_batches:
			var layer:Dictionary=render_cell.surface_batches[key]
			render_cell.node_mesh(layer.stream,layer.label,layer.material)
		render_cell.finish()
		var shape:=outline74(accepted,design[1],design[2],0.)
		solid_quads74.append(shape)
		var bounds:=Rect2(shape[0],Vector2.ZERO)
		for q in shape:bounds=bounds.expand(q)
		land.reserved_lots.append(bounds)
		land.record(design[5],&"edificio",land.at(accepted))
		links74.append({"location":accepted,"size":design[1],"yaw":design[2],"floors":design[3],"infill76":i>=AIM74.size()})
	for i in links74.size():
		build_lot_court74(apron,links74[i],i)
	widen_court_walk74(apron)
	gallery_links76(apron)
	var mat:=ShaderMaterial.new()
	mat.shader=WEST_STONE74
	mat.set_shader_parameter("finish_detail",QUAY)
	if pieces74>0:
		node_mesh(apron,"Continuous west-quay pavements and streetside courts",mat)
	if not access74.is_empty():
		node_mesh(routes_surface74,"Gentle ramps and continuous access into the quay",mat,true)
	land.flush()
	set_meta("west_plots74",links74)
	set_meta("west_routes74",access74)
	set_meta("west_panels74",pieces74)
	set_meta("west_lamps74",lamps74)
	set_meta("west_new_front74",public_length74)
	print("WEST_QUAY74 plots=",links74.size()," routes=",access74.size()," pavement=",pieces74," lamps=",lamps74)

# Paved forecourts between the new frontages. A usable aisle stays
# ground-following; existing through streets and collision geometry are not overwritten.
func gallery_links76(stream:SurfaceTool) -> void:
	var painted:=0.
	for i in range(1,LINK_GALLERIES76.size()):
		var first:Vector2=LINK_GALLERIES76[i-1]
		var last:Vector2=LINK_GALLERIES76[i]
		var normal:=first.direction_to(last).orthogonal()
		var subdivisions:=ceili(first.distance_to(last)/1.8)
		for j in subdivisions:
			var a:=first.lerp(last,float(j)/subdivisions)
			var b:=first.lerp(last,float(j+1)/subdivisions)
			for k in range(-3,4):
				var u:=normal*(float(k)*1.48-.74)
				var v:=u+normal*1.48
				var polygon:=PackedVector2Array([a+u,b+u,b+v,a+v])
				if ground_panel74(stream,polygon,Vector2.INF,i+j+k):
					if k==0:painted+=a.distance_to(b)
	set_meta("west_gallery_m76",painted)

func collect_west_solids74(n:Node) -> void:
	if n is CollisionShape3D and not n.disabled and n.shape is BoxShape3D:
		var dims:Vector3=n.shape.size
		var pose:Transform3D=n.global_transform
		var p:Vector3=land.to_local(pose.origin)
		var q:=Vector2(p.x,p.z)
		if dims.x>1.23 and dims.z>1.23 and dims.y>1.06 and WEST_BOUNDS74.grow(19.).has_point(q):
			if p.y-dims.y*.5<float(land.ground(q))+1.1:
				solid_quads74.append(outline74(q,Vector2(dims.x,dims.z),pose.basis.get_euler().y,.67))
	for child in n.get_children():collect_west_solids74(child)

func outline74(q:Vector2,dims:Vector2,yaw:float,expand:float) -> PackedVector2Array:
	var span:=dims*.5+Vector2.ONE*expand
	var f:=Transform2D(-yaw,q)
	return PackedVector2Array([f*Vector2(-span.x,-span.y),f*Vector2(span.x,-span.y),f*span,f*Vector2(-span.x,span.y)])

func find_west_lot74(design:Array) -> Vector2:
	var from:Vector2=design[0]
	var dim:Vector2=design[1]
	var yaw:=float(design[2])
	var observed:Dictionary={}
	for ring:float in [0.,5.,8.,12.,16.,20.,24.,29.,34.,40.,46.,53.]:
		var tries:=1 if ring==0. else 16
		for n in tries:
			var point:=from+Vector2.from_angle(float(n)*TAU/tries+.24)*ring
			if not WEST_BOUNDS74.has_point(point):continue
			var ground:float=land.ground(point)
			if ground<.81:continue
			if point.distance_to(nearest_path74(point))>36.:continue
			for turn:float in [yaw,yaw+.28,yaw-.31,yaw+PI*.5]:
				var scaled:=dim if ring<16. else dim*Vector2(maxf(.68,1.-ring*.0065),maxf(.69,1.-ring*.006))
				var envelope:=outline74(point,scaled,turn,1.35)
				var accepted:=true
				for c in [envelope[0],envelope[1],envelope[2],envelope[3],point,
						envelope[0].lerp(envelope[1],.5),envelope[2].lerp(envelope[3],.5)]:
					var reason:=""
					if absf(land.ground(c)-ground)>.82:reason="grade"
					elif land.is_road_lane(c,.68):reason="road"
					elif land.point_reserved(c,.23):reason="reserved"
					elif near_path74(c,2.52):reason="path"
					if not reason.is_empty():
						observed[reason]=int(observed.get(reason,0))+1
						accepted=false
						break
				if not accepted:continue
				var candidate_bounds:=polygon_bounds74(envelope).grow(.01)
				extend_solid_bounds74()
				for index in solid_quads74.size():
					if not candidate_bounds.intersects(solid_bounds74[index],true): continue
					if not Geometry2D.intersect_polygons(solid_quads74[index],envelope).is_empty():
						observed["solid"]=int(observed.get("solid",0))+1
						accepted=false
						break
				if accepted:
					design[1]=scaled
					design[2]=turn
					return point
	print("WEST_REJECT ",design[5]," ",observed)
	return Vector2.INF

var west_walk_search:=preload("res://scripts/island/walk_search.gd").new()
var solid_bounds74: Array[Rect2] = []

func polygon_bounds74(polygon: PackedVector2Array) -> Rect2:
	var bounds:=Rect2(polygon[0],Vector2.ZERO)
	for point in polygon: bounds=bounds.expand(point)
	return bounds

func extend_solid_bounds74() -> void:
	while solid_bounds74.size()<solid_quads74.size():
		solid_bounds74.append(polygon_bounds74(solid_quads74[solid_bounds74.size()]))

func near_path74(q:Vector2,radius:float) -> bool:
	return west_walk_search.search(old_walks74,q,radius*radius,true).is_finite()

func obstructed74(q:Vector2,own:Vector2,margin:=0.) -> bool:
	if land.is_road_lane(q,margin) or land.ground(q)<.54:return true
	for quad:PackedVector2Array in solid_quads74:
		if Geometry2D.is_point_in_polygon(own,quad):continue
		if Geometry2D.is_point_in_polygon(q,quad): return true
	return false

func nearest_path74(from:Vector2) -> Vector2:
	return west_walk_search.search(old_walks74,from)

func ground_panel74(mesh:SurfaceTool,polygon:PackedVector2Array,own:Vector2,seed:int) -> bool:
	var vertices:=PackedVector3Array()
	for q in polygon:
		if obstructed74(q,own,.19):return false
		vertices.append(Vector3(q.x,float(land.ground(q))+.113,q.y))
	var pigment:=Color("#ceb48a").lerp(Color("#d4c8ae"),float(posmod(seed*7,11))*.079)
	put_quad(mesh,vertices[0],vertices[1],vertices[2],vertices[3],
		polygon[0]*.39,polygon[1]*.39,polygon[2]*.39,polygon[3]*.39,pigment)
	pieces74+=1
	return true

func build_lot_court74(mesh:SurfaceTool,row:Dictionary,index:int) -> void:
	var q:Vector2=row.location
	var dim:Vector2=row.size
	var yaw:float=row.yaw
	var f:=Transform2D(-yaw,q)
	var h:=dim*.5
	var rects:=[
		[Vector2(-h.x-2.7,h.y-.08),Vector2(h.x+2.7,h.y+5.25)],
		[Vector2(-h.x-2.7,-h.y-2.1),Vector2(h.x+2.7,-h.y+.05)],
		[Vector2(-h.x-2.7,-h.y),Vector2(-h.x+.05,h.y)],
		[Vector2(h.x-.05,-h.y),Vector2(h.x+2.7,h.y)],
	]
	for slab in rects:
		var lo:Vector2=slab[0]
		var hi:Vector2=slab[1]
		var count:=Vector2i(ceili((hi.x-lo.x)/1.44),ceili((hi.y-lo.y)/1.44))
		var step:Vector2=(hi-lo)/Vector2(count)
		for i in count.x:
			for j in count.y:
				var p:=lo+step*Vector2(i,j)
				ground_panel74(mesh,PackedVector2Array([f*p,f*(p+Vector2(step.x,0.)),f*(p+step),f*(p+Vector2(0.,step.y))]),q,index+i+j)
	for side in [-1,1]:
		var side_point:=f*Vector2(float(side)*(h.x-.57),h.y+3.46)
		if not obstructed74(side_point,q,1.10):
			dress_court74(side_point,yaw,index,side)
	# Try the front and both return walls; accept only a continuous route
	# to the existing promenade, not a row of isolated slabs in the grass.
	for start_value in [f*Vector2(0.,h.y+3.25),f*Vector2(h.x+2.,0.),f*Vector2(-h.x-2.,0.),f*Vector2(0.,-h.y-1.6)]:
		var start:Vector2=start_value
		var goal:=nearest_path74(start)
		if not goal.is_finite() or start.distance_to(goal)>35.0:continue
		var axis:=start.direction_to(goal).orthogonal()*1.14
		var steps:=maxi(3,ceili(start.distance_to(goal)/1.38))
		var route:=PackedVector3Array()
		var candidate:Array[PackedVector2Array]=[]
		var good:=true
		for k in steps:
			var a:=start.lerp(goal,float(k)/steps)
			var b:=start.lerp(goal,float(k+1)/steps)
			var p:=PackedVector2Array([a-axis,b-axis,b+axis,a+axis])
			for point in p:
				if obstructed74(point,q,.25) or Geometry2D.is_point_in_polygon(point,outline74(q,dim,yaw,.12)):
					good=false
					break
			if not good:break
			candidate.append(p)
			route.append(ramp_grade74(a))
		if good:
			for p in candidate: ramp_panel74(p,index)
			route.append(ramp_grade74(goal))
			access74.append(route)
			break

func widen_court_walk74(mesh:SurfaceTool) -> void:
	# Quiet grass stays inside planted pockets. Between the shops, a widened
	# band keeps both sides of the street visually connected all the way round.
	for chain in CourtWalk74:
		var route:PackedVector2Array=land.smooth_route(chain,false)
		var metres:=0.
		var next_light:=12.5
		for i in range(1,route.size()):
			var a:=route[i-1]
			var b:=route[i]
			var span:=a.distance_to(b)
			var forward:=a.direction_to(b)
			var across:=forward.orthogonal()
			metres+=span
			var blocks:=0
			for side in [-1,1]:
				for lane in 2:
					var v0:=across*(1.9+float(lane)*1.17)*float(side)
					var v1:=across*(3.08+float(lane)*1.17)*float(side)
					var m:Vector2=a.lerp(b,.5)+(v0+v1)*.5
					# Keep the beds, market halls and intentionally open garden.
					if m.distance_to(Vector2(1331,1135))<12.5 or m.distance_to(Vector2(1309,1151.25))<9.0:
						continue
					if ground_panel74(mesh,PackedVector2Array([a+v0,b+v0,b+v1,a+v1]),Vector2(-9000.,-9000.),i+lane):
						blocks+=1
			if blocks>0:
				public_length74+=span
				if metres>=next_light:
					var q:=a+across*4.13
					if not obstructed74(q,Vector2(-9000.,-9000.),.65) and q.distance_to(Vector2(1331,1135))>15.:
						dress_court74(q,atan2(forward.x,forward.y),i,1)
					next_light+=17.5

func ramp_grade74(q:Vector2) -> Vector3:
	var border:=PackedVector2Array(Terrace74.TERRACE)
	var distance:=0. if Geometry2D.is_point_in_polygon(q,border) else 999.
	for i in border.size():
		if distance<.001:break
		distance=minf(distance,q.distance_to(Geometry2D.get_closest_point_to_segment(q,border[i],border[(i+1)%border.size()])))
	var lift:=.124+.125*(1.-smoothstep(0.,3.8,distance))
	return Vector3(q.x,float(land.ground(q))+lift,q.y)

func ramp_panel74(p:PackedVector2Array,seed:int) -> void:
	var a:=ramp_grade74(p[0])
	var b:=ramp_grade74(p[1])
	var c:=ramp_grade74(p[2])
	var d:=ramp_grade74(p[3])
	var stone:=Color("#e7cfac").lerp(Color("#bfb7a4"),float(posmod(seed,5))*.073)
	if (c-a).cross(b-a).y>0.:
		put_quad(routes_surface74,a,b,c,d,p[0]*.39,p[1]*.39,p[2]*.39,p[3]*.39,stone)
	else:
		put_quad(routes_surface74,a,d,c,b,p[0]*.39,p[3]*.39,p[2]*.39,p[1]*.39,stone)
	pieces74+=1

func dress_court74(q:Vector2,yaw:float,index:int,side:int) -> void:
	var decor:=new()
	add_child(decor)
	decor.global_position=land.to_global(land.at(q))
	decor.begin("QuaiWestGarden_%d_%d" % [index,side],true)
	var t:=Basis(Vector3.UP,yaw)
	var finish:=Color("#404f55")
	decor.box(Vector3.UP*.15,Vector3(.32,.30,.34),Color("#364f55"),yaw)
	decor.box(Vector3.UP*1.53,Vector3(.082,3.06,.082),finish,yaw,false,230.)
	if globe_material74==null:
		globe_material74=ShaderMaterial.new()
		globe_material74.shader=GLOBE74
		globe_shape74.radial_segments=12
		globe_shape74.rings=6
	decor.make_cell("QuayLightGlobe",globe_shape74,Vector3.UP*3.13,
		t.scaled_local(Vector3(.32,.32,.32)),globe_material74,false,390.,Color("#ffcc7c"))
	if index%3==0:
		decor.prop("flowers_gold",Vector3(0,.27,1.20),Vector3(1.48,.57,.60),yaw,false,115.)
		decor.box(Vector3(0,.16,1.20),Vector3(1.66,.35,.76),Color("#ddd3bb"),yaw)
	elif index%3==1:
		land.bench(land.at(q+Vector2(t.z.x,t.z.z)*1.28),yaw)
	land.day_night_lamp_points.append(land.at(q)+Vector3.UP*2.85)
	lamps74+=1
	decor.finish()
