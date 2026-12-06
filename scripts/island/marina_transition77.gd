extends "res://scripts/island/marina_west_quarter.gd"
## Riva Ovest perimeter streets. Selects real free parcels and ties each
## new frontage to both the courts and the pre-existing pedestrian network.
const DISTRICT := Rect2(1072,1092,293,151)
var plan_bounds:=DISTRICT
const DESIGNS := [
	[Vector2(1127,1147),Vector2(27,13),.44,4,0,"CASA MARE",Color("#cba8a4")],
	[Vector2(1151,1186),Vector2(24,16),-.04,6,1,"HOTEL LUCERO",Color("#afd2cb")],
	[Vector2(1181,1193),Vector2(30,14),.28,3,2,"MERCATO PALMA",Color("#e0bb8f")],
	[Vector2(1221,1209),Vector2(26,16),.21,8,3,"RESIDENZE TIDELINE",Color("#c6d9d3")],
	[Vector2(1249,1221),Vector2(23,12),2.88,5,0,"CAFFE MIRASOL",Color("#e4a998")],
	[Vector2(1283,1216),Vector2(26,15),2.88,9,4,"ARCO DEL GOLFO",Color("#9db9c9")],
	[Vector2(1138,1128),Vector2(19,12),.55,3,1,"BIBLIOTECA DEL MARE",Color("#c6baac")],
	[Vector2(1188,1108),Vector2(22,12),.51,5,2,"GALLERIA DEL SOLE",Color("#b2ceb4")],
]
const CELL := 2.4
const CANOPY := [Color("#8b435b"),Color("#3a8b8b"),Color("#3f696f"),Color("#92734b")]
var obstacles:Array[Rect2]=[]
var old_paths:Array[PackedVector2Array]=[]
var links77:Array[PackedVector3Array]=[]
var parcels77:Array[Dictionary]=[]
var paving77:=0
var paths77:=0.
var mesh77:SurfaceTool
var graph:=AStarGrid2D.new()

static func install_transition(region:Node3D,mobile:bool) -> void:
	var cell:=new()
	cell.name="MarinaTransition77"
	region.add_child(cell)
	cell.land=region
	await cell.mount_transition(mobile)

func mount_transition(mobile:bool) -> void:
	setup_mats()
	for route:PackedVector2Array in land.walking_routes:
		for q:Vector2 in route:
			if plan_bounds.grow(34).has_point(q):
				old_paths.append(route)
				break
	collect_solids(land)
	mesh77=batch_stream()
	for i in DESIGNS.size():
		await land.world_slice()
		var design:Array=DESIGNS[i].duplicate()
		var p:=find_parcel(design)
		if not p.is_finite(): continue
		design[0]=p
		var dims:Vector2=design[1]
		var yaw:float=design[2]
		var footprint:=outline74(p,dims,yaw,1.)
		var b:=Rect2(footprint[0],Vector2.ZERO)
		for point in footprint:b=b.expand(point)
		solid_quads74.append(footprint)
		obstacles.append(b)
		var hall:=new()
		add_child(hall)
		hall.setup_mats()
		hall.global_position=land.to_global(land.at(p))
		hall.begin("Ocean District | "+design[5],mobile)
		hall.glazing=hall.batch_stream()
		hall.glass_mat.set_shader_parameter("glass",Color("#527f96").lerp(Color("#91c6c2"),float(i%3)*.21))
		hall.glass_mat.set_shader_parameter("warm",Color("#ffc985"))
		hall.facades(dims,yaw,design[3],design[4],design[5],design[6])
		hall.storefront(dims,yaw,i)
		hall.node_mesh(hall.glazing,"Ground floor display glazing",hall.glass_mat)
		for key in hall.surface_batches:
			var layer:Dictionary=hall.surface_batches[key]
			hall.node_mesh(layer.stream,layer.label,layer.material)
		hall.finish()
		land.reserved_lots.append(b)
		land.record(design[5],&"edificio",land.at(p))
		parcels77.append({"location":p,"size":dims,"yaw":yaw,"floors":design[3],"name":design[5]})
	await configure_paths()
	for i in parcels77.size():
		await land.world_slice()
		build_forecourt(parcels77[i],i)
	if paving77>0:
		var mat:=ShaderMaterial.new()
		mat.shader=WEST_STONE74
		mat.set_shader_parameter("finish_detail",QUAY)
		node_mesh(mesh77,"Ocean District public pavement",mat)
	land.flush()
	set_meta("transition_plots77",parcels77)
	set_meta("transition_routes77",links77)
	set_meta("transition_tiles77",paving77)
	set_meta("transition_metres77",paths77)
	print("MARINA_TRANSITION77 parcels=",parcels77," routes=",links77.size()," tiles=",paving77," metres=",paths77)

func collect_solids(n:Node) -> void:
	if n is CollisionShape3D and not n.disabled and n.shape:
		var p:=land.to_local(n.global_position) as Vector3
		var pt:=Vector2(p.x,p.z)
		if plan_bounds.grow(22.).has_point(pt):
			var sz:=Vector2.ZERO
			var h:=0.
			if n.shape is BoxShape3D:
				sz=Vector2(n.shape.size.x,n.shape.size.z)
				h=n.shape.size.y
			elif n.shape is CylinderShape3D:
				sz=Vector2.ONE*n.shape.radius*2.
				h=n.shape.height
			if sz.x>.30 and sz.y>.30 and h>.56 and p.y-h*.5<float(land.ground(pt))+2.15:
				var outline:=outline74(pt,sz,n.global_basis.get_euler().y,.53)
				var bounds:=Rect2(outline[0],Vector2.ZERO)
				for q in outline:bounds=bounds.expand(q)
				solid_quads74.append(outline)
				obstacles.append(bounds)
	for child in n.get_children():collect_solids(child)

var walk_search77:=preload("res://scripts/island/walk_search.gd").new()

func nearest_walk(q:Vector2) -> Vector2:
	return walk_search77.search(old_paths,q)

func find_parcel(design:Array) -> Vector2:
	var desired:Vector2=design[0]
	var dim:Vector2=design[1]
	for radius:float in [0.,5.,10.,15.,20.,26.,34.,42.,53.,64.]:
		for i in (1 if radius==0. else 21):
			var q:=desired+Vector2.from_angle(float(i)*TAU/21.+.17)*radius
			if not plan_bounds.has_point(q):continue
			var start_y:float=land.ground(q)
			if start_y<.82:continue
			var path:=nearest_walk(q)
			if not path.is_finite() or path.distance_squared_to(q)>4225.:continue
			var direction:=q.direction_to(path)
			var yaw:=atan2(direction.x,direction.y)
			for angle in [yaw,yaw+.33,yaw-.32]:
				var dims:=dim*(1. if radius<22. else .87)
				var quad:=outline74(q,dims,angle,2.0)
				var test:Array[Vector2]=[q,quad[0],quad[1],quad[2],quad[3]]
				for ix in 4:
					test.append(quad[ix].lerp(quad[(ix+1)%4],.5))
				var valid:=true
				for point in test:
					if absf(land.ground(point)-start_y)>.74 or land.is_road_lane(point,.65) or land.point_reserved(point,.16) or nearest_walk(point).distance_squared_to(point)<5.45:
						valid=false
						break
				if not valid:continue
				var candidate_bounds:=polygon_bounds74(quad).grow(.01)
				for n in solid_quads74.size():
					if obstacles[n].grow(1.).has_point(q) or (candidate_bounds.intersects(obstacles[n],true)
							and not Geometry2D.intersect_polygons(solid_quads74[n],quad).is_empty()):
						valid=false
						break
				if not valid:continue
				design[1]=dims
				design[2]=angle
				return q
	return Vector2.INF

func storefront(dims:Vector2,yaw:float,k:int) -> void:
	var t:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	var front:=dims.y*.5
	var entries:=4 if dims.x>21. else 3
	var module:=dims.x/float(entries)
	var accent:Color=CANOPY[k%CANOPY.size()]
	for ix in entries:
		var x:float=(float(ix)+.5-entries*.5)*module
		# Distinct registers: pleated textile, Art Deco pilasters, ceramic
		# retail piers and a shallow cantilevered hotel vestibule.
		match k%4:
			0:
				for n in 7:
					var pale:=accent.lerp(Color("#eaccab"),.48 if n%2==0 else .03)
					box(t*Vector3(x+(float(n)-3.)*module*.115,2.66,front+.91),Vector3(module*.118,.14,1.10),pale,yaw,false,95.)
				box(t*Vector3(x,2.54,front+1.47),Vector3(module*.82,.20,.12),accent,yaw,false,110.)
			1:
				box(t*Vector3(x-module*.49,1.63,front+.34),Vector3(.34,3.21,.65),Color("#d1beb0"),yaw,false,130.)
				box(t*Vector3(x,2.98,front+.66),Vector3(module*.93,.25,.78),accent,yaw,false,130.)
			2:
				for n in 4:
					box(t*Vector3(x+(float(n)-1.5)*.11,.96,front+.46),Vector3(.079,1.90,.34),Color("#b9a79c"),yaw,false,85.)
				box(t*Vector3(x,2.74,front+1.0),Vector3(module*.95,.18,1.62),accent,yaw,false,135.)
			_:
				box(t*Vector3(x,2.66,front+1.05),Vector3(module*.91,.22,1.70),accent,yaw,false,130.)
				box(t*Vector3(x,2.53,front+1.02),Vector3(module*.74,.035,.16),Color("#edc187"),yaw,false,130.)
		var left:=x-module*.27
		box(t*Vector3(left,.15,front+.62),Vector3(.69,.28,.46),Color("#93705c"),yaw,false,75.)
		box(t*Vector3(left,.34,front+.62),Vector3(.58,.12,.43),Color("#678067"),yaw,false,75.)
		box(t*Vector3(x+module*.27,2.12,front+.435),Vector3(.11,.29,.15),Color("#c8a47f"),yaw,false,100.)

func clear_path77(q:Vector2,radius:float) -> bool:
	if not plan_bounds.grow(4.).has_point(q) or land.ground(q)<.67 or land.is_road_lane(q,radius):return false
	for i in obstacles.size():
		if not obstacles[i].grow(radius).has_point(q):continue
		var footprint:PackedVector2Array=solid_quads74[i]
		if Geometry2D.is_point_in_polygon(q,footprint):return false
		for k in footprint.size():
			var boundary:=Geometry2D.get_closest_point_to_segment(q,footprint[k],footprint[(k+1)%footprint.size()])
			if q.distance_squared_to(boundary)<radius*radius:return false
	return true

func configure_paths() -> void:
	var span:=Vector2i((plan_bounds.size/CELL).floor())
	graph.region=Rect2i(Vector2i.ZERO,span)
	graph.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	graph.cell_size=Vector2.ONE*CELL
	graph.offset=plan_bounds.position+Vector2.ONE*CELL*.5
	graph.update()
	for z in span.y:
		await land.world_slice()
		for x in span.x:
			var c:=Vector2i(x,z)
			var q:=graph.get_point_position(c)
			graph.set_point_solid(c,not clear_path77(q,1.67))

func grid_cell(q:Vector2) -> Vector2i:
	return Vector2i(((q-plan_bounds.position)/CELL).floor())

func nearby_cell(q:Vector2) -> Vector2i:
	var c:=grid_cell(q)
	var closest:=Vector2i(-1,-1)
	var best:=INF
	for x in range(-2,3):
		for z in range(-2,3):
			var n:=c+Vector2i(x,z)
			if not graph.region.has_point(n) or graph.is_point_solid(n):continue
			var d:=q.distance_squared_to(graph.get_point_position(n))
			if d<best:
				best=d
				closest=n
	return closest

func build_forecourt(row:Dictionary,k:int) -> void:
	var q:Vector2=row.location
	var dims:Vector2=row.size
	var yaw:float=row.yaw
	var tw:=Transform2D(-yaw,q)
	var front:=tw*Vector2(0.,dims.y*.5+4.0)
	var tone:=Color("#cebea1").lerp(Color("#9fa7a3"),float(k%3)*.17)
	var width:=ceili(dims.x+5.)
	for i in width:
		for j in 10:
			var x:=float(i)-float(width)*.5
			var z:=dims.y*.5-.09+float(j)*.67
			var corners:=PackedVector2Array([tw*Vector2(x,z),tw*Vector2(x+1.04,z),tw*Vector2(x+1.04,z+.71),tw*Vector2(x,z+.71)])
			tile_path(corners,tone.lightened(.025*float((i+j)%3)),q,.114)
	var a:=nearby_cell(front)
	if a.x<0:return
	var target:=nearest_walk(front)
	if not target.is_finite():return
	var b:=nearby_cell(target)
	if b.x<0:return
	var route:=graph.get_point_path(a,b)
	if route.size()<2:return
	if route.size()>38:return
	var points:=PackedVector3Array()
	for i in route.size():
		var p:=route[i]
		var grad:float=land.ground(p)
		if i>0 and absf(grad-land.ground(route[i-1]))>.52:return
		points.append(Vector3(p.x,grad+.11,p.y))
	var walk_anchor:=nearest_walk(route[-1])
	if walk_anchor.distance_to(route[-1])>4.5 or not clear_path77(walk_anchor,.67):return
	var tip:=Vector3(walk_anchor.x,float(land.ground(walk_anchor))+.114,walk_anchor.y)
	if tip.distance_to(points[-1])>.3:
		if absf(tip.y-points[-1].y)>.37:return
		points.append(tip)
		route.append(walk_anchor)
	for i in range(1,route.size()):
		var p:=route[i-1]
		var next:=route[i]
		var v:=p.direction_to(next).orthogonal()*1.42
		if tile_path(PackedVector2Array([p-v,next-v,next+v,p+v]),tone,q,.124):
			paths77+=p.distance_to(next)
		else:
			return
	links77.append(points)
	land.walking_routes.append(route)

func tile_path(corners:PackedVector2Array,tone:Color,own:Vector2,lift:float) -> bool:
	var a:=PackedVector3Array()
	for point in corners:
		if obstructed74(point,own,.19):return false
		a.append(Vector3(point.x,float(land.ground(point))+lift,point.y))
	var cross:Vector3=(a[2]-a[0]).cross(a[1]-a[0])
	if cross.y>0.:
		put_quad(mesh77,a[0],a[1],a[2],a[3],corners[0]*.37,corners[1]*.37,corners[2]*.37,corners[3]*.37,tone)
	else:
		put_quad(mesh77,a[0],a[3],a[2],a[1],corners[0]*.37,corners[3]*.37,corners[2]*.37,corners[1]*.37,tone)
	paving77+=1
	return true
