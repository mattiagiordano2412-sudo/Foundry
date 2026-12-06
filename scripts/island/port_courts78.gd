extends "res://scripts/island/port_inland.gd"
## Short industrial public edge in front of working lots, not warehouses
## across the freight lanes. New halls reuse the real harbour floor.
const SITES := [
	[Vector2(-1495,-935),Vector2(15,9),Color("#adb2a0"),"RETIFICIO DEL GOLFO",0],
	[Vector2(-1499,-958),Vector2(17,11),Color("#bd9d85"),"OFFICINA MARINA",1],
	[Vector2(-1514,-987),Vector2(13,10),Color("#8daba8"),"DEPOSITO DELLE VELE",2],
	[Vector2(-1593,-972),Vector2(18,9),Color("#b9ab9d"),"DARSENA CARGO",1],
]
var obstacles78:Array[Dictionary]=[]
var installed78:Array[Dictionary]=[]
var front_stream:SurfaceTool

static func install_courts(region:Node3D,mobile:bool) -> void:
	var maker:=new()
	maker.land=region
	region.add_child(maker)
	maker.begin("PortCourts78",mobile)
	maker.setup_mats()
	await maker.make_courts(mobile)

func make_courts(mobile:bool) -> void:
	scan_solids(land)
	front_stream=batch_stream()
	for spec in SITES:
		await land.world_slice()
		add_court(spec,mobile)
	if not installed78.is_empty():
		var surf:=ShaderMaterial.new()
		surf.shader=WEST_STONE
		surf.set_shader_parameter("finish_detail",STONE52)
		node_mesh(front_stream,"Service court slabs and sidewalk connections",surf)
	set_meta("port_courts78",installed78)
	print("PORT_COURTS78 count=",installed78.size()," sites=",installed78)
	land.flush()
	finish()

const WEST_STONE := preload("res://assets/environment/art_marina/quay_court74.gdshader")

func scan_solids(n:Node) -> void:
	if n is CollisionShape3D and not n.disabled and n.shape is BoxShape3D:
		var sz:Vector3=n.shape.size
		var point:Vector3=land.to_local(n.global_position)
		var q:=Vector2(point.x,point.z)
		if Rect2(-1700,-1035,260,175).has_point(q) and sz.y>.69 and point.y-sz.y*.5<land.ground(q)+1.4:
			var yaw:float=n.global_basis.get_euler().y
			obstacles78.append({"p":q,"half":Vector2(sz.x,sz.z)*.5,"yaw":yaw})
	for child in n.get_children():scan_solids(child)

func open(q:Vector2,margin:float,allow_reserved:=false) -> bool:
	if land.ground(q)<.80 or land.ground(q)>7.8 or land.is_road_lane(q,margin):return false
	if not allow_reserved and land.point_reserved(q,margin):return false
	for item:Dictionary in obstacles78:
		var p:Vector2=item.p
		var h:Vector2=item.half
		if absf(p.x-q.x)>h.length()+margin or absf(p.y-q.y)>h.length()+margin:continue
		var local:Vector2=(q-p).rotated(float(item.yaw)).abs()
		if local.x<h.x+margin and local.y<h.y+margin:return false
	return true

func anchor(q:Vector2) -> Vector2:
	var candidate:=Vector2.INF
	var best:=INF
	for trace:PackedVector2Array in land.walking_routes:
		for i in range(1,trace.size()):
			var c:=Geometry2D.get_closest_point_to_segment(q,trace[i-1],trace[i])
			var d:=c.distance_squared_to(q)
			if d<best:
				best=d
				candidate=c
	return candidate

func add_court(spec:Array,mobile:bool) -> void:
	var from:Vector2=spec[0]
	var dim:Vector2=spec[1]
	for distance_value:float in [0.,5.,9.,14.,20.,28.,36.,43.]:
		for i in (1 if distance_value==0. else 16):
			var q:=from+Vector2.from_angle(float(i)*TAU/16.+.21)*distance_value
			if not Rect2(-1670,-1017,185,129).has_point(q):continue
			var goal:=anchor(q)
			if goal.distance_to(q)>36. or goal.distance_to(q)<dim.y*.5+4.:continue
			var axis:=q.direction_to(goal)
			var yaw:=atan2(axis.x,axis.y)
			var f:=Transform2D(-yaw,q)
			var grade:float=land.ground(q)
			var h:=dim*.5+Vector2.ONE*1.25
			var fits:=true
			for dx in [-1.,0.,1.]:
				for dz in [-1.,0.,1.]:
					var p:=f*(Vector2(dx,dz)*h)
					if not open(p,.53) or absf(land.ground(p)-grade)>.64:
						fits=false
			if not fits:continue
			var entrance:=f*Vector2(0.,dim.y*.5+1.35)
			var width:=axis.orthogonal()*1.34
			var steps:=maxi(2,ceili(entrance.distance_to(goal)/1.52))
			var prev:=grade
			for step in steps+1:
				var p:=entrance.lerp(goal,float(step)/steps)
				var y:float=land.ground(p)
				if absf(prev-y)>.46 or not open(p-width,.23,true) or not open(p+width,.23,true) or not open(p,.33,true):
					fits=false
					break
				prev=y
			if not fits:continue
			shell53(land.at(q),dim,spec[2],spec[3],yaw,spec[4],mobile)
			for k in steps:
				var a:=entrance.lerp(goal,float(k)/steps)
				var b:=entrance.lerp(goal,float(k+1)/steps)
				slab(a-width,b-width,b+width,a+width,PALE53)
			var bnd:=Rect2(f*(-h),Vector2.ZERO)
			for p in [f*Vector2(-h.x,h.y),f*h,f*Vector2(h.x,-h.y)]:
				bnd=bnd.expand(p)
			for k in ceili(dim.x+2.):
				var u:=float(k)-(dim.x+2.)*.5
				var z:=dim.y*.5-.05
				var left:=f*Vector2(u,z)
				var right:=f*Vector2(u+1.05,z)
				var over:=axis*1.58
				if open(left+over,.13,true) and open(right+over,.13,true):
					slab(left,right,right+over,left+over,PALE53.darkened(float(k%3)*.035))
			land.reserved_lots.append(bnd)
			obstacles78.append({"p":q,"half":dim*.5,"yaw":yaw})
			land.record(spec[3],&"edificio",land.at(q))
			land.walking_routes.append(PackedVector2Array([entrance,goal]))
			installed78.append({"center":q,"front":entrance,"walk":goal,"name":spec[3]})
			return

func slab(p:Vector2,q:Vector2,r:Vector2,s:Vector2,tone:Color) -> void:
	var a:=land.at(p) as Vector3
	var b:=land.at(q) as Vector3
	var c:=land.at(r) as Vector3
	var d:=land.at(s) as Vector3
	var up:=Vector3.UP*.149
	put_quad(front_stream,a+up,b+up,c+up,d+up,p*.31,q*.31,r*.31,s*.31,tone)
