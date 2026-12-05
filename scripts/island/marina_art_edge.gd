extends "res://scripts/graphics/district_atelier.gd"
## Harbor art pass. A real land/sea cross section and a single building
## language for the basin; the previous lower walk, venues and roads stay.
const CRAFT_SHADER := preload("res://assets/island_crafted_surface.gdshader")
const TIMBER := preload("res://assets/environment/art_pine/pine-cedar.jpg")
const IVORY := preload("res://assets/environment/art_marina/ivory.jpg")
const CERAMIC := preload("res://assets/environment/art_marina/ceramic.jpg")
const TERRA := preload("res://assets/environment/art_marina/terracotta.jpg")
const QUAY := preload("res://assets/environment/art_marina/quay.jpg")
const GLASS_SHADER := preload("res://assets/environment/art_marina/harbor_glass.gdshader")
const LACE := preload("res://assets/environment/art_marina/tide_lace.gdshader")
const QUAY_LEVEL := 1.53
const HARBOR_EDGE := [
	Vector2(1384,1171), Vector2(1390,1153), Vector2(1400,1138), Vector2(1414,1125),
	Vector2(1430,1111), Vector2(1451,1097), Vector2(1474,1087), Vector2(1499,1084),
	Vector2(1524,1082), Vector2(1542,1077), Vector2(1551,1069), Vector2(1559,1047),
	Vector2(1563,1022), Vector2(1570,998),
]
const BLOCKS := [
	[Vector2(1398,1122),Vector2(17,11),.76,2,0,"VELERIA",Color("#cfb184")],
	[Vector2(1420,1095),Vector2(22,13),.78,3,1,"CASA DELLE MAREE",Color("#d0a394")],
	[Vector2(1448,1080),Vector2(20,14),.53,3,2,"MERCATO DEL MOLO",Color("#cbbea9")],
	[Vector2(1474,1072),Vector2(19,12),.44,6,3,"TORRE VELA",Color("#c6d6d3")],
	[Vector2(1499,1064),Vector2(20,13),.14,3,0,"CORTE DEL PORTO",Color("#d5ad97")],
	[Vector2(1522,1058),Vector2(18,15),.14,8,4,"FARO URBANO",Color("#d4d8c6")],
	[Vector2(1541,1041),Vector2(17,13),.33,4,1,"CASA DELLA DARSENA",Color("#b6c5a5")],
]
const STONE_WARM := Color("#d7c3a5")
const STONE_DARK := Color("#839496")
const INLAY := Color("#275d68")
const POOL_BLUE := Color("#537d8b")
const DARK_BLUE := Color("#324851")
var land:Node3D
var trace:PackedVector2Array
var deck_walk:PackedVector3Array
var berth_walk:PackedVector3Array
var lots:Array[Dictionary]=[]
var glazing:SurfaceTool
var surface_batches:Dictionary={}
var relief_materials:Dictionary={}
var masonry:StandardMaterial3D
var tile:StandardMaterial3D
var terra_mat:StandardMaterial3D
var quay_mat:StandardMaterial3D
var glass_mat:ShaderMaterial

static func install(region:Node3D,mobile:bool) -> void:
	var work:=new()
	work.name="MarinaArtEdge"
	region.add_child(work)
	work.land=region
	work.composition(mobile)

func finish_material(texture:Texture2D,base_tint:Color) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_texture=texture
	m.albedo_color=base_tint
	m.vertex_color_use_as_albedo=true
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.roughness=.88
	return m

func setup_mats() -> void:
	masonry=finish_material(IVORY,Color("#ebe5d7"))
	tile=finish_material(CERAMIC,Color("#d3e2e0"))
	terra_mat=finish_material(TERRA,Color("#eadecb"))
	quay_mat=finish_material(QUAY,Color("#d7ded9"))
	glass_mat=ShaderMaterial.new()
	glass_mat.shader=GLASS_SHADER
	glass_mat.set_shader_parameter("glass",Color("#357585"))
	glass_mat.set_shader_parameter("warm",Color("#f8b77c"))

func composition(mobile:bool) -> void:
	setup_mats()
	trace=land.smooth_route(HARBOR_EDGE,false)
	build_bank()
	# Landward retained access preserves the prior 594 m walk.
	var access:=PackedVector3Array([land.at(Vector2(1384.0,1170.4)),Vector3(1385.7,1.03,1171.3),deck_walk[0]])
	build_join(access,3.8)
	build_harbor_access(mobile)
	for index in BLOCKS.size():
		var b:Array=BLOCKS[index]
		if not legal_block(b[0],b[1],b[2]):continue
		build_block(b,mobile)
	for item in [[14,0],[24,1],[37,2],[50,3],[63,4],[76,5]]:
		var k:=mini(int(item[0]),trace.size()-5)
		var heading:=trace[k-1].direction_to(trace[k+1])
		var q:=trace[k]
		edge_court(q,atan2(heading.x,heading.y),int(item[1]),mobile)
	for place in [[Vector2(1388,1167),"ARRIVO DALLA TERRAZZA"],[Vector2(1450,1103),"QUAI DELLE MAREE"],[Vector2(1531,1087),"PORTICI DELLA DARSENA"]]:
		land.record(place[1],&"struttura",Vector3(place[0].x,QUAY_LEVEL,place[0].y))
	land.flush()
	set_meta("harbor_walk",deck_walk)
	set_meta("harbor_access",access)
	set_meta("harbor_lots",lots)
	set_meta("berth_walk",berth_walk)

func node_mesh(stream:SurfaceTool,name_value:String,mat:Material,solid_surface:=false) -> void:
	var model:=MeshInstance3D.new()
	model.name=name_value
	model.mesh=stream.commit()
	model.material_override=crafted_finish(mat)
	add_child(model)
	if solid_surface:
		model.create_trimesh_collision()
		if name_value.begins_with("Retaining"):
			for hit:Node in model.find_children("*","CollisionShape3D",true,false):
				if hit.shape is ConcavePolygonShape3D: hit.shape.backface_collision=true

func crafted_finish(original:Material)->Material:
	if not original is StandardMaterial3D or not original.albedo_texture or not original.vertex_color_use_as_albedo:
		return original
	var key:=original.get_instance_id()
	if not relief_materials.has(key):
		var upgraded:=ShaderMaterial.new()
		upgraded.shader=CRAFT_SHADER
		upgraded.set_shader_parameter("finish_detail",original.albedo_texture)
		upgraded.set_shader_parameter("base_color",original.albedo_color)
		upgraded.set_shader_parameter("finish_library",FINISH_LIBRARY)
		var filename:String=original.albedo_texture.resource_path.to_lower()
		upgraded.set_shader_parameter("finish_family",2 if "cedar" in filename or "timber" in filename or "wood" in filename else 1)
		relief_materials[key]=upgraded
	return relief_materials[key]

func batch_stream() -> SurfaceTool:
	var stream:=SurfaceTool.new()
	stream.begin(Mesh.PRIMITIVE_TRIANGLES)
	return stream

func put_quad(stream:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,ua:Vector2,ub:Vector2,uc:Vector2,ud:Vector2,tint:Color) -> void:
	var normal:Vector3=(c-a).cross(b-a).normalized()
	var p:=[a,b,c,d]
	var uv:=[ua,ub,uc,ud]
	for i in [0,1,2,0,2,3]:
		stream.set_color(tint)
		stream.set_normal(normal)
		stream.set_uv(uv[i])
		stream.add_vertex(p[i])

func p3(q:Vector2,h:float) -> Vector3:
	return Vector3(q.x,h,q.y)

func sea_side(i:int) -> Vector2:
	var h:=trace[maxi(i-1,0)].direction_to(trace[mini(i+1,trace.size()-1)])
	return Vector2(-h.y,h.x)

func entrance_height(metres:float) -> float:
	return lerpf(1.045,QUAY_LEVEL,smoothstep(0.0,17.0,metres))

func build_bank() -> void:
	var top:=batch_stream()
	var steps:=batch_stream()
	var face:=batch_stream()
	var ground_join:=batch_stream()
	var water_lace:=batch_stream()
	var edge_finish:=batch_stream()
	var guard:=batch_stream()
	var metres:=0.0
	for i in trace.size():
		var n:=sea_side(i)
		if i==0:
			deck_walk.append(p3(trace[i]+n*4.28,entrance_height(0.0)))
			continue
		var m:=sea_side(i-1)
		var a:=trace[i-1]
		var b:=trace[i]
		var length_value:=a.distance_to(b)
		var A:=metres
		var B:=metres+length_value
		metres=B
		var deck_a:=entrance_height(A)
		var deck_b:=entrance_height(B)
		deck_walk.append(p3(b+n*4.28,deck_b))
		var feel:=smoothstep(4.0,45.0,A)*(1.0-smoothstep(230.0,285.0,A))
		var width:=13.7+feel*1.35*sin(A*.085)*sin(A*.085)
		if a.x<1386:
			width=10.6
		var left_a:=a-m*.75
		var left_b:=b-n*.75
		var edge_a:=a+m*width
		var edge_b:=b+n*width
		var outer_a:=a+m*(width+2.35)
		var outer_b:=b+n*(width+2.35)
		put_quad(top,p3(left_a,deck_a),p3(left_b,deck_b),p3(edge_b,deck_b),p3(edge_a,deck_a),
			Vector2(A,0)*.35,Vector2(B,0)*.35,Vector2(B,width)*.35,Vector2(A,width)*.35,Color("#e6e5dc"))
		var from_a:=a-m*4.25
		var from_b:=b-n*4.25
		put_quad(ground_join,p3(from_a,maxf(float(land.ground(from_a))+.051,1.02)),p3(from_b,maxf(float(land.ground(from_b))+.051,1.02)),
			p3(left_b,deck_b),p3(left_a,deck_a),Vector2(A,0)*.42,Vector2(B,0)*.42,Vector2(B,3.5)*.42,Vector2(A,3.5)*.42,Color("#d8d1be"))
		put_quad(steps,p3(edge_a,.52),p3(edge_b,.52),p3(outer_b,.52),p3(outer_a,.52),
			Vector2(A,0)*.43,Vector2(B,0)*.43,Vector2(B,2.4)*.43,Vector2(A,2.4)*.43,STONE_DARK)
		put_quad(face,p3(edge_a,deck_a),p3(edge_b,deck_b),p3(edge_b,.42),p3(edge_a,.42),
			Vector2(A,.0)*.31,Vector2(B,.0)*.31,Vector2(B,1.11)*.31,Vector2(A,1.11)*.31,STONE_WARM)
		put_quad(face,p3(outer_a,.53),p3(outer_b,.53),p3(outer_b,-3.3),p3(outer_a,-3.3),
			Vector2(A,.0)*.30,Vector2(B,.0)*.30,Vector2(B,3.83)*.30,Vector2(A,3.83)*.30,Color("#b2b1ab"))
		put_quad(edge_finish,p3(edge_a-m*.46,deck_a+.022),p3(edge_b-n*.46,deck_b+.022),
			p3(edge_b+n*.08,deck_b+.022),p3(edge_a+m*.08,deck_a+.022),
			Vector2(A,0)*.64,Vector2(B,0)*.64,Vector2(B,.6)*.64,Vector2(A,.6)*.64,Color("#e4d6c3"))
		var ga:=edge_a-m*.31
		var gb:=edge_b-n*.31
		# Open exactly at the real boardwalk the player can enter.
		if not (maxf(ga.x,gb.x)>1500.0 and minf(ga.x,gb.x)<1510.0):
			put_quad(guard,p3(ga,deck_a+.94),p3(gb,deck_b+.94),p3(gb,deck_b+.26),p3(ga,deck_a+.26),
				Vector2(A,0),Vector2(B,0),Vector2(B,1),Vector2(A,1),Color("#557278"))
		put_quad(water_lace,p3(outer_a+m*.05,-2.16),p3(outer_b+n*.05,-2.16),p3(outer_b+n*3.1,-2.16),p3(outer_a+m*3.1,-2.16),
			Vector2(A,0),Vector2(B,0),Vector2(B,1),Vector2(A,1),Color.WHITE)
	var railmat:=StandardMaterial3D.new()
	railmat.vertex_color_use_as_albedo=true
	railmat.cull_mode=BaseMaterial3D.CULL_DISABLED
	railmat.albedo_color=Color("#b2b7ab")
	node_mesh(guard,"Retaining guard bonded to the coping",railmat,true)
	node_mesh(top,"Stone quay terrace",quay_mat,true)
	node_mesh(ground_join,"Sloping landward join",quay_mat,true)
	node_mesh(steps,"Lower tide step",quay_mat)
	node_mesh(face,"Stacked retaining edge",masonry)
	node_mesh(edge_finish,"Ivory coping above water",masonry)
	var lace:=ShaderMaterial.new()
	lace.shader=LACE
	node_mesh(water_lace,"Broken waterline highlights",lace)

func build_join(path:PackedVector3Array,width:float) -> void:
	var join:=batch_stream()
	for i in range(1,path.size()):
		var a:=path[i-1]
		var b:=path[i]
		var axis:=Vector2(b.x-a.x,b.z-a.z).normalized()
		var n:=Vector3(-axis.y,0,axis.x)*width*.5
		put_quad(join,a-n,b-n,b+n,a+n,Vector2(0,0),Vector2(1.7,0),Vector2(1.7,1),Vector2(0,1),Color("#dbdad3"))
	node_mesh(join,"Existing town walk to the quay",quay_mat,true)

func berth_piece(stream:SurfaceTool,first:Vector3,last:Vector3,width:float) -> void:
	var direction:=Vector2(last.x-first.x,last.z-first.z).normalized()
	var n:=Vector3(-direction.y,0.,direction.x)*width*.5
	var steps:=maxi(1,ceili(first.distance_to(last)/.51))
	for i in steps:
		var a:=first.lerp(last,float(i)/steps)
		var b:=first.lerp(last,float(i+1)/steps)
		var shade:=Color("#d3bd9d").lightened(float(posmod(i*13,7))*.018)
		put_quad(stream,a-n,b-n,b+n,a+n,Vector2(0,0),Vector2(0,1.0/5.),Vector2(1,1.0/5.),Vector2(1,0),shade)

func build_harbor_access(mobile:bool) -> void:
	var decking:=batch_stream()
	var timber:=finish_material(TIMBER,Color("#cebb9d"))
	var old_deck_y:=-.906
	var ramp:=PackedVector3Array([Vector3(1506,QUAY_LEVEL+.022,1091.4),Vector3(1506,QUAY_LEVEL+.022,1099.0),
		Vector3(1506,1.02,1104.2),Vector3(1506,.25,1110.1),Vector3(1506,old_deck_y,1119.95)])
	for i in range(1,ramp.size()):
		berth_piece(decking,ramp[i-1],ramp[i],3.80)
	berth_walk=ramp.duplicate()
	# Land on the preserved four 46 m fingers, not on new isolated piers.
	var former_yaw:=-.48
	var dock_axis:=Vector3(0,0,1).rotated(Vector3.UP,former_yaw)
	var endpoints:=PackedVector3Array()
	for i in 4:
		var old_center:=Vector3(1479+18*i,old_deck_y,1144-4*i)
		endpoints.append(old_center-dock_axis*22.2)
	for i in range(1,endpoints.size()):
		berth_piece(decking,endpoints[i-1],endpoints[i],4.24)
	for i in range(1,endpoints.size()):
		berth_walk.append(endpoints[i])
	berth_walk.append(endpoints[-1]+dock_axis*14.0)
	node_mesh(decking,"Timber connection between the old berths and the city",timber,true)
	var support:=new()
	add_child(support)
	support.begin("BerthPilings",mobile)
	for i in range(1,ramp.size()):
		var first:=ramp[i-1]
		var last:=ramp[i]
		var axis:=(last-first).normalized()
		var right:=Vector3(-axis.z,0,axis.x).normalized()*1.75
		for j in [-1,1]:
			var n:=right*float(j)
			support.rail(first+n+Vector3.UP*.83,last+n+Vector3.UP*.83,.084,INLAY)
			var p:=first.lerp(last,.33)+n
			support.box(p+Vector3.UP*.42,Vector3(.16,.84,.17),INLAY,0.)
			if i>1:
				var bottom:float=minf(-4.15,float(land.ground(Vector2(p.x,p.z)))-.35)
				var h:=p.y-bottom
				support.barrel(Vector3(p.x,bottom+h*.5,p.z),Vector3(.60,h,.60),Color("#5f6670"),true)
	land.day_night_lamp_points.append(Vector3(1503.5,4.62,1094.1))
	land.day_night_lamp_points.append(Vector3(1504.5,2.38,1118.5))
	for i in endpoints.size():
		var p:=endpoints[i]
		for side in [-1,1]:
			var q:=p+Vector3(0,0,1.63*float(side))
			support.barrel(q+Vector3.DOWN*1.52,Vector3(.56,3.08,.54),Color("#68747c"))
		support.box(p+Vector3(0,.60,-1.89),Vector3(.19,1.23,.20),INLAY)
	support.finish()
	land.record("Imbarco sul molo delle vele",&"struttura",ramp[0])

func legal_block(q:Vector2,dims:Vector2,yaw:float) -> bool:
	var closest:=INF
	for i in range(1,trace.size()):
		closest=minf(closest,q.distance_to(Geometry2D.get_closest_point_to_segment(q,trace[i-1],trace[i])))
	if closest<10.0:return false
	for x in [-.5,-.25,0.,.25,.5]:
		for z in [-.5,-.25,0.,.25,.5]:
			var p:=q+Vector2(x*dims.x,z*dims.y).rotated(-yaw)
			if land.point_reserved(p,.15) or land.is_road_lane(p,1.1) or land.ground(p)<.77:
				return false
	return true

func build_block(spec:Array,mobile:bool) -> void:
	var q:Vector2=spec[0]
	var dim:Vector2=spec[1]
	var yaw:=float(spec[2])
	var work:=new()
	add_child(work)
	work.setup_mats()
	work.global_position=land.to_global(land.at(q))
	work.begin("MarinaMasonry_%02d" % lots.size(),mobile)
	work.glazing=work.batch_stream()
	work.facades(dim,yaw,int(spec[3]),int(spec[4]),spec[5],spec[6])
	work.node_mesh(work.glazing,"Batched harbor glazing",work.glass_mat)
	for key in work.surface_batches:
		var entry:Dictionary=work.surface_batches[key]
		work.node_mesh(entry.stream,entry.label,entry.material)
	work.finish()
	lots.append({"position":q,"height":3.92+float(spec[3]-1)*2.87,"shape":spec[4]})
	land.record(spec[5],&"edificio",land.at(q))

func skin(center:Vector3,size:Vector2,depth_axis:bool,yaw:float,mat:StandardMaterial3D,tag:String,tint:Color,repeat:Vector2) -> void:
	var t:=Transform3D(Basis(Vector3.UP,yaw),center)
	var a:=t*Vector3(-size.x*.5,-size.y*.5,0) if not depth_axis else t*Vector3(-size.x*.5,0,-size.y*.5)
	var b:=t*Vector3(-size.x*.5,size.y*.5,0) if not depth_axis else t*Vector3(size.x*.5,0,-size.y*.5)
	var c:=t*Vector3(size.x*.5,size.y*.5,0) if not depth_axis else t*Vector3(size.x*.5,0,size.y*.5)
	var d:=t*Vector3(size.x*.5,-size.y*.5,0) if not depth_axis else t*Vector3(-size.x*.5,0,size.y*.5)
	var key:=mat.get_instance_id()
	if not surface_batches.has(key):
		surface_batches[key]={"stream":batch_stream(),"material":mat,"label":tag}
	var stream:SurfaceTool=surface_batches[key].stream
	put_quad(stream,a,b,c,d,Vector2(0,repeat.y),Vector2(0,0),Vector2(repeat.x,0),repeat,tint)

func pane(center:Vector3,size:Vector2,yaw:float) -> void:
	var t:=Transform3D(Basis(Vector3.UP,yaw),center)
	var a:=t*Vector3(-size.x*.5,-size.y*.5,0)
	var b:=t*Vector3(-size.x*.5,size.y*.5,0)
	var c:=t*Vector3(size.x*.5,size.y*.5,0)
	var d:=t*Vector3(size.x*.5,-size.y*.5,0)
	put_quad(glazing,a,b,c,d,Vector2.DOWN,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Color.WHITE)

func fit_window(frame:Transform3D,xx:float,yy:float,dims:Vector2,yaw:float,low:bool) -> void:
	# Leave a real opening between the four trim pieces; the previous
	# flat backing could alias against the pane in long views.
	var z:=.26 if low else .19
	var half:=dims*.5
	var band:=.103 if low else .089
	pane(frame*Vector3(xx,yy,z),dims,yaw)
	for side in [-1,1]:
		var sign_value:=float(side)
		box(frame*Vector3(xx+sign_value*(half.x+band*.39),yy,z+.055),
			Vector3(band,dims.y+.12,.114),STONE_WARM,yaw,false)
		box(frame*Vector3(xx,yy+sign_value*(half.y+band*.39),z+.055),
			Vector3(dims.x+.09,band,.114),STONE_WARM,yaw,false)

func arc_trim(t:Transform3D,xx:float,span:float,yy:float,yaw:float) -> void:
	var at_y:=yy+.54
	for i in 7:
		var b0:=PI*float(i)/7.
		var b1:=PI*float(i+1)/7.
		var one:=t*Vector3(xx+cos(b0)*span,at_y+sin(b0)*span,.21)
		var two:=t*Vector3(xx+cos(b1)*span,at_y+sin(b1)*span,.21)
		rail(one,two,.142,STONE_WARM)

func facades(dim:Vector2,yaw:float,storeys:int,shape_index:int,copy:String,tone:Color) -> void:
	var b:=Basis(Vector3.UP,yaw)
	var t:=Transform3D(b,Vector3.ZERO)
	var base_wall:=3.92
	var total:=base_wall+float(storeys-1)*2.87
	var upper_dim:=dim*Vector2(.94,.89)
	var top_dim:=upper_dim
	var cut_floor:=storeys
	var podium:=shape_index in [2,3,4]
	solid(t*Vector3(0,1.76,0),Vector3(dim.x,4.14,dim.y),yaw)
	if storeys>1:
		if podium: upper_dim*=Vector2(.89,.92)
		top_dim=upper_dim
		if shape_index in [3,4]:
			cut_floor=storeys-2
			top_dim*=Vector2(.72,.79) if shape_index==4 else Vector2(.76,.67)
		var lower_height:=float(cut_floor-1)*2.87
		solid(t*Vector3(0,base_wall+lower_height*.5-.03,-.35),Vector3(upper_dim.x,lower_height+.10,upper_dim.y),yaw)
		if cut_floor<storeys:
			var upper_height:=float(storeys-cut_floor)*2.87
			solid(t*Vector3(.32,base_wall+lower_height+upper_height*.5,-.83),Vector3(top_dim.x,upper_height+.07,top_dim.y),yaw)
			box(t*Vector3(0,base_wall+lower_height-.023,-.35),Vector3(upper_dim.x+.20,.20,upper_dim.y+.26),STONE_WARM,yaw,true,235.)

	for face in 4:
		var angle:=yaw+PI*.5*face
		var plane:=Basis(Vector3.UP,angle)
		var w:=dim.x if face%2==0 else dim.y
		var d:=dim.y if face%2==0 else dim.x
		var f:=Transform3D(plane,plane*Vector3(0,0,d*.5))
		skin(f*Vector3(0,1.790,0.),Vector2(w,4.260),false,angle,ceramic_wall(shape_index), "Hand-painted podium face",Color("#e9dfcb"),Vector2(w/4.7,1.0))
		box(f*Vector3(0,.29,.12),Vector3(w,.55,.21),STONE_DARK,angle,true)
		box(f*Vector3(0,3.82,.23),Vector3(w+.20,.24,.63),STONE_WARM,angle,true)
		var bays:=maxi(3,roundi(w/3.82))
		var pitch:=w/float(bays)
		for j in bays:
			var xx:float=(float(j)+.5)*pitch-w*.5
			var door:=face==0 and j==bays/2
			var yy:=1.52 if door else 1.72
			var window_dim:=Vector2(pitch*.72,2.44 if door else 1.96)
			fit_window(f,xx,yy,window_dim,angle,true)
			box(f*Vector3(xx,yy,.344),Vector3(.069,window_dim.y,.064),INLAY,angle,false)
			if shape_index in [0,1,2]:
				arc_trim(f,xx,window_dim.x*.49,yy+.49,angle)
			else:
				box(f*Vector3(xx,yy+.41,.330),Vector3(window_dim.x,.061,.071),STONE_WARM,angle,false)
			var rail_z:=.09 if not door else .38
			box(f*Vector3(xx,yy-window_dim.y*.51,rail_z),Vector3(window_dim.x+.25,.13,.43),STONE_WARM,angle,false)
		if face==0:
			box(f*Vector3(0,2.82,.61),Vector3(w*.89,.21,1.31),INLAY if shape_index!=0 else Color("#a06c54"),angle,true)
			box(f*Vector3(0,3.49,.27),Vector3(w*.79,.35,.19),DARK_BLUE,angle)
			label(copy,f*Vector3(0,3.49,.374),.275,angle,CREAM)
			for xx in [-w*.42,w*.42]:
				box(f*Vector3(xx,1.35,1.09),Vector3(.18,2.70,.22),STONE_WARM,angle)
		if storeys<2:continue
		for floor_index in range(1,storeys):
			var is_top:=floor_index>=cut_floor
			var dims_at_floor:=top_dim if is_top else upper_dim
			var upper_w:=dims_at_floor.x if face%2==0 else dims_at_floor.y
			var upper_d:=dims_at_floor.y if face%2==0 else dims_at_floor.x
			var back:=t*Vector3(.32 if is_top else 0.,0.,-.83 if is_top else -.35)
			var u:=Transform3D(plane,back+plane*Vector3(0,0,upper_d*.5))
			var yy:=base_wall+float(floor_index-1)*2.87+1.50
			var mat:=masonry if shape_index!=3 or is_top else tile
			skin(u*Vector3(0,yy-.065,0.),Vector2(upper_w,2.87),
				false,angle,mat,"Painted stone and ceramic upper walls",tone.lightened(.33),Vector2(upper_w/5.15,.88))
			var count:=maxi(3,roundi(upper_w/3.05))
			var interval:=upper_w/float(count)
			var accented:bool=(floor_index%2==1 and face in [0,1]) or (shape_index in [0,1] and face==0)
			if accented:
				box(u*Vector3(0,yy-1.10,.42),Vector3(upper_w*.91,.165,.92),STONE_WARM,angle,true)
			for j in count:
				var xx:=interval*((float(j)+.5)-float(count)*.5)
				var dims:=Vector2(interval*.51,1.72 if accented else 1.46)
				fit_window(u,xx,yy,dims,angle,false)
				if shape_index==4:
					box(u*Vector3(xx-interval*.32,yy,.16),Vector3(.083,2.46,.17),POOL_BLUE,angle,false)
				if accented:
					box(u*Vector3(xx,yy-1.04+.48,.892),Vector3(dims.x+.45,.062,.064),INLAY,angle,false)
					for side in [-1,1]:
						box(u*Vector3(xx+float(side)*(dims.x*.5+.17),yy-1.04+.27,.89),Vector3(.055,.54,.054),INLAY,angle,false)
			if floor_index in [2,storeys-1]:
				box(u*Vector3(0,yy+1.30,.084),Vector3(upper_w+.12,.16,.28),STONE_WARM,angle,true)
		# Different crown by family changes the massing seen from water.
	var edges:=top_dim if storeys>1 else dim
	box(t*Vector3(.32 if cut_floor<storeys else 0.,total+.11,-.83 if cut_floor<storeys else -.31),Vector3(edges.x+.31,.31,edges.y+.36),STONE_WARM,yaw,true,231.)
	if shape_index in [0,1]:
		var crown:=total+.42
		for side in [-1,1]:
			var sign_value:=float(side)
			var frame:=b*Basis(Vector3.RIGHT,sign_value*.17)
			var p:=t*Vector3(0,crown,-.29+sign_value*edges.y*.25)
			make_cell("TiledRoof",bevel,p,frame.scaled_local(Vector3(edges.x+.36,.24,edges.y*.526)),terra_mat,true,225,Color.WHITE)
		box(t*Vector3(0,crown+.50,-.29),Vector3(edges.x+.30,.21,.34),Color("#946849"),yaw,true)
	else:
		var tiers:=2 if shape_index>=3 else 1
		for i in tiers:
			var s:=1.-.21*float(i)
			var ww:=edges.x*.62*s
			var zz:=edges.y*.65*s
			var h:=.98+.37*float(i)
			var p:=t*Vector3(-ww*.08,total+.39+float(i)*.78,-.60)
			box(p,Vector3(ww,h,zz),tone.lightened(.16),yaw,true,240.)
			box(p+Vector3.UP*(h*.52),Vector3(ww+.19,.20,zz+.19),INLAY if shape_index==3 else STONE_WARM,yaw,true,240.)
	if shape_index==4:
		box(t*Vector3(edges.x*.17,total+2.64,-edges.y*.10),Vector3(.22,2.43,.22),INLAY,yaw,true,228.)

func ceramic_wall(shape_index:int) -> StandardMaterial3D:
	return tile if shape_index in [0,2,3] else masonry

func edge_court(q:Vector2,yaw:float,index:int,mobile:bool) -> void:
	var part:=new()
	add_child(part)
	part.land=land
	part.global_position=land.to_global(p3(q,QUAY_LEVEL))
	part.begin("HarborLights_%02d" % index,mobile)
	var t:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	# Low planter, thin open rail and louvered shelters; the central apron
	# remains playable. Four camera-local lights remain the mobile limit.
	for j in 3:
		var root:=t*Vector3(11.9,0.,float(j-1)*2.65)
		part.box(root+Vector3.UP*.49,Vector3(.16,.98,.17),INLAY,yaw)
		if j<2:
			part.rail(root+Vector3.UP*.81,root+t.basis.z*2.65+Vector3.UP*.81,.095,INLAY)
			part.rail(root+Vector3.UP*.44,root+t.basis.z*2.65+Vector3.UP*.44,.054,INLAY)
	var lamp:=t*Vector3(10.2,0,0)
	part.box(lamp+Vector3.UP*1.66,Vector3(.15,3.32,.15),INLAY,yaw)
	part.barrel(lamp+Vector3.UP*3.26,Vector3(.56,.17,.56),CREAM)
	land.day_night_lamp_points.append(land.to_local(part.to_global(lamp+Vector3.UP*3.08)))
	if index%3!=1:
		var garden:=t*Vector3(7.7,.0,1.45)
		part.box(garden+Vector3.UP*.18,Vector3(3.35,.35,1.77),STONE_WARM,yaw)
		part.solid(garden+Vector3.UP*.18,Vector3(3.35,.35,1.77),yaw)
		for j in 4:
			part.prop(["hedge_broad","flowering_hedge","shore_leaf","flowers_gold"][(j+index)%4],
				garden+t.basis.x*((float(j)-1.5)*.69)+Vector3.UP*.34,Vector3(.78,.65,.82),yaw+float(j)*.38)
		part.prop("palmetto_02",garden+Vector3.UP*.33,Vector3(4.6,4.45,4.6),yaw,true,137)
	else:
		for j in [-1,1]:
			var root:=t*Vector3(8.35,0,float(j)*2.67)
			part.box(root+Vector3.UP*1.34,Vector3(.14,2.67,.17),INLAY,yaw)
		part.box(t*Vector3(8.34,2.65,0),Vector3(2.68,.22,6.21),STONE_WARM,yaw)
		part.prop("street_seat",t*Vector3(8.8,.01,0),Vector3(1.81,.94,.64),yaw+PI*.5,true)
	part.finish()
