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
const QUAY_NIGHT := preload("res://assets/environment/art_marina/quay_afterglow.gdshader")
const LED := preload("res://assets/environment/art_marina/marina_afterhours.gdshader")
const LACE := preload("res://assets/environment/art_marina/tide_lace.gdshader")
const QUAY_LEVEL := 1.53
const HARBOR_EDGE := [
	Vector2(1384,1171), Vector2(1390,1153), Vector2(1400,1138), Vector2(1414,1125),
	Vector2(1430,1111), Vector2(1451,1097), Vector2(1474,1087), Vector2(1499,1084),
	Vector2(1524,1082), Vector2(1542,1077), Vector2(1551,1069), Vector2(1559,1047),
	Vector2(1563,1022), Vector2(1570,998),
]
const BLOCKS := [
	[Vector2(1398,1122),Vector2(17,11),.76,4,0,"VELERIA",Color("#e8bfad")],
	[Vector2(1420,1095),Vector2(22,13),.78,7,1,"HOTEL MAREA",Color("#eadbb6")],
	[Vector2(1448,1080),Vector2(20,14),.53,4,2,"MERCATO DEL MOLO",Color("#65a8a4")],
	[Vector2(1474,1072),Vector2(19,12),.44,12,3,"TORRE VELA",Color("#83b6c8")],
	[Vector2(1499,1064),Vector2(20,13),.14,8,0,"CORTE DEL PORTO",Color("#dc9290")],
	[Vector2(1522,1058),Vector2(18,15),.14,17,4,"FARO URBANO",Color("#bdd6d7")],
	[Vector2(1541,1041),Vector2(17,13),.33,6,1,"CASA DELLA DARSENA",Color("#aaa3bd")],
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
	glass_mat.set_shader_parameter("glass",Color("#42899c"))
	glass_mat.set_shader_parameter("warm",Color("#f8b77c"))

func composition(mobile:bool) -> void:
	setup_mats()
	trace=land.smooth_route(HARBOR_EDGE,false)
	build_bank()
	# Landward retained access preserves the prior 594 m walk.
	var access:=PackedVector3Array([land.at(Vector2(1384.0,1170.4)),Vector3(1385.7,1.03,1171.3),deck_walk[0]])
	build_join(access,3.8)
	build_harbor_access(mobile)
	var apron:=batch_stream()
	var apron_pieces:=0
	for index in BLOCKS.size():
		var b:Array=BLOCKS[index]
		if not legal_block(b[0],b[1],b[2]):continue
		build_block(b,mobile)
		apron_pieces+=block_paving73(apron,b,index)
	apron_pieces+=quay_pedestrian_band73(apron)
	if apron_pieces>0:
		node_mesh(apron,"Piazzetta and side pavements tied to all seven bayfront blocks",quay_mat)
	set_meta("harbor_apron73",apron_pieces)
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
	var lit_stone:=ShaderMaterial.new()
	lit_stone.shader=QUAY_NIGHT
	lit_stone.set_shader_parameter("finish_detail",QUAY)
	node_mesh(top,"Stone quay terrace",lit_stone,true)
	install_quay_lights()
	node_mesh(ground_join,"Sloping landward join",quay_mat,true)
	node_mesh(steps,"Lower tide step",quay_mat)
	node_mesh(face,"Stacked retaining edge",masonry)
	node_mesh(edge_finish,"Ivory coping above water",masonry)
	var lace:=ShaderMaterial.new()
	lace.shader=LACE
	node_mesh(water_lace,"Broken waterline highlights",lace)

func install_quay_lights() -> void:
	var lamps:=new()
	add_child(lamps)
	lamps.begin("MarinaPromenadeRhythm",true)
	var heads:=ShaderMaterial.new()
	heads.shader=LED
	var walked:=0.0
	for i in range(1,trace.size()):
		var first:=trace[i-1]
		var last:=trace[i]
		var distance_value:=first.distance_to(last)
		var total:=walked+distance_value
		if floori(walked/12.)<floori(total/12.) and total<267.:
			var lamppost_at:float=floor(total/12.)*12.
			var slide:=clampf((lamppost_at-walked)/maxf(.001,distance_value),0.,1.)
			var q:Vector2=first.lerp(last,slide)+sea_side(i)*10.7
			var foot:=p3(q,entrance_height(lamppost_at)+.018)
			var direction:=first.direction_to(last)
			var yaw:=atan2(direction.x,direction.y)
			lamps.box(foot+Vector3.UP*1.53,Vector3(.108,3.05,.108),DARK_BLUE,yaw,false,445.)
			lamps.box(foot+Vector3.UP*3.07,Vector3(1.02,.108,.32),DARK_BLUE,yaw,false,445.)
			lamps.make_cell("QuayLightLens",bevel,foot+Vector3.UP*3.012,
				Basis(Vector3.UP,yaw).scaled_local(Vector3(.89,.067,.265)),heads,false,460.,Color("#ffcd84"))
			# All fixture positions feed the baked spill atlas. The mobile
			# day/night system still uses only four nearest realtime lights.
			land.day_night_lamp_points.append(foot+Vector3.UP*2.83)
		walked=total
	lamps.finish()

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
	if land.has_meta(&"marina_curated_basin82") and int(spec[4])>=3:
		# The new authored curve occupies this exact surveyed original lot.
		# Defer its geometry through the island (keeps dependency acyclic).
		var staged:Array=get_meta("harbor_refit_specs82",[])
		var copy:Array=spec.duplicate()
		staged.append(copy)
		set_meta("harbor_refit_specs82",staged)
		var unique_label:="MarinaRefit82_%02d" % (staged.size()-1)
		lots.append({"position":q,"height":3.92+float(spec[3]-1)*2.87,"shape":spec[4],
			"floors":int(spec[3]),"visual":unique_label,"refit82":true})
		land.record(spec[5],&"edificio",land.at(q))
		return
	var work:=new()
	add_child(work)
	work.setup_mats()
	work.global_position=land.to_global(land.at(q))
	work.begin("MarinaMasonry_%02d" % lots.size(),mobile)
	work.glazing=work.batch_stream()
	work.glass_mat.set_shader_parameter("glass",Color("#427c9f").lerp(Color("#87c6c7"),float(int(spec[4]) % 3)*.28))
	work.facades(dim,yaw,int(spec[3]),int(spec[4]),spec[5],spec[6])
	work.node_mesh(work.glazing,"Batched harbor glazing",work.glass_mat)
	for key in work.surface_batches:
		var entry:Dictionary=work.surface_batches[key]
		work.node_mesh(entry.stream,entry.label,entry.material)
	work.finish()
	var height:float=3.92+float(spec[3]-1)*2.87
	var ext:=Vector3(0,0,1).rotated(Vector3.UP,yaw)*(dim.y*.5+1.35)
	# Points feed the same reusable light pool; they are not more light nodes.
	land.day_night_lamp_points.append(land.to_local(work.global_position)+ext+Vector3.UP*2.7)
	lots.append({"position":q,"height":height,"shape":spec[4],"floors":int(spec[3]),"visual":work.name})
	land.record(spec[5],&"edificio",land.at(q))

# Pave the green seams right up to the podiums and indicate continuous
# pedestrian routes from one frontage to the next, without eating the planted bays.
func block_paving73(mesh:SurfaceTool,spec:Array,seed:int) -> int:
	var q:Vector2=spec[0]
	var dim:Vector2=spec[1]
	var yaw:=float(spec[2])
	var frame:=Transform2D(-yaw,q)
	var half:=dim*.5
	var rows:=[
		[Vector2(-half.x-2.22,half.y-.26),Vector2(half.x+2.22,half.y+4.18)],
		[Vector2(-half.x-2.22,-half.y-2.18),Vector2(half.x+2.22,-half.y+.30)],
		[Vector2(-half.x-2.22,-half.y),Vector2(-half.x+.25,half.y)],
		[Vector2(half.x-.25,-half.y),Vector2(half.x+2.22,half.y)],
	]
	var made:=0
	for row in rows:
		var low:Vector2=row[0]
		var high:Vector2=row[1]
		var size:=high-low
		var grid:=Vector2i(ceili(size.x/1.30),ceili(size.y/1.30))
		var step:=size/Vector2(grid)
		for i in grid.x:
			for j in grid.y:
				var p:=low+step*Vector2(i,j)
				var corners:=PackedVector2Array([frame*p,frame*(p+Vector2(step.x,0.)),frame*(p+step),frame*(p+Vector2(0.,step.y))])
				made+=int(harbor_tile73(mesh,corners,seed+i+j,float(land.ground(q))))
	var front:=frame*Vector2(0.,half.y+3.46)
	var nearest:=Vector2.INF
	var dist:=INF
	for i in range(1,trace.size()):
		var p:=Geometry2D.get_closest_point_to_segment(front,trace[i-1],trace[i])-sea_side(i)*4.15
		if p.distance_squared_to(front)<dist:
			nearest=p
			dist=p.distance_squared_to(front)
	if dist>1.3 and dist<30.*30.:
		var width:=front.direction_to(nearest).orthogonal()*1.14
		var steps:=maxi(1,ceili(sqrt(dist)/1.32))
		for i in steps:
			var a:=front.lerp(nearest,float(i)/steps)
			var b:=front.lerp(nearest,float(i+1)/steps)
			made+=int(harbor_tile73(mesh,PackedVector2Array([a-width,b-width,b+width,a+width]),seed+i,float(land.ground(q))))
	return made

func harbor_tile73(mesh:SurfaceTool,corners:PackedVector2Array,seed:int,height:float) -> bool:
	var pts:=PackedVector3Array()
	for q in corners:
		var y:float=land.ground(q)
		if y<.66 or absf(y-height)>1.30 or land.is_road_lane(q,.14):
			return false
		pts.append(Vector3(q.x,y+.082,q.y))
	var shade:=Color("#e2ccad").lerp(Color("#b1c2ba"),float(posmod(seed*7,13))*.038)
	put_quad(mesh,pts[0],pts[1],pts[2],pts[3],corners[0]*.39,corners[1]*.39,corners[2]*.39,corners[3]*.39,shade)
	return true

func quay_pedestrian_band73(mesh:SurfaceTool) -> int:
	var count:=0
	for i in range(1,trace.size()):
		var a:=trace[i-1]
		var b:=trace[i]
		if a.x<1389. or b.x>1562.:continue
		var sa:=sea_side(i-1)
		var sb:=sea_side(i)
		for lane in 3:
			var from:=4.18+float(lane)*1.17
			var to:=from+1.17
			var p:=a-sa*from
			var q:=b-sb*from
			count+=int(harbor_tile73(mesh,PackedVector2Array([p,q,b-sb*to,a-sa*to]),i+lane,float(land.ground(p))))
	return count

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

# Shared cheap rounded balcony geometry. Per-instance dimensions keep the
# outlines clean without adding draw calls per balcony.
static var coast_round: ArrayMesh
static func build_coast_round() -> ArrayMesh:
	if coast_round: return coast_round
	var ring:=PackedVector3Array()
	for i in 4:
		var quadrant:=float(i)*PI*.5
		var pivot:=Vector2(signf(cos(quadrant+PI*.25)),signf(sin(quadrant+PI*.25)))*.32
		for j in 5:
			var a:=quadrant+PI*.5*float(j)/4.
			var p:=pivot+Vector2(cos(a),sin(a))*.18
			ring.append(Vector3(p.x,0,p.y))
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ring.size():
		var a:=ring[i]
		var b:=ring[(i+1)%ring.size()]
		var t:=Vector3.UP*.5
		var n:=Vector3.DOWN*.5
		for v in [t,a+t,b+t,n,b+n,a+n,a+n,b+n,b+t,a+n,b+t,a+t]:
			mesh.set_uv(Vector2(v.x+.5,v.z+.5))
			mesh.add_vertex(v)
	mesh.generate_normals()
	coast_round=mesh.commit()
	return coast_round

func coast_slab(point:Vector3,dims:Vector3,yaw:float,tone:Color) -> void:
	make_cell("CoastRounded",build_coast_round(),point,Basis(Vector3.UP,yaw).scaled_local(dims),paint_batch(),true,390.,tone)

func facades(dim:Vector2,yaw:float,storeys:int,shape_index:int,copy:String,tone:Color) -> void:
	var basis:=Basis(Vector3.UP,yaw)
	var t:=Transform3D(basis,Vector3.ZERO)
	var tall:=shape_index>=3
	var base_wall:=3.92
	var total:=base_wall+float(storeys-1)*2.87
	var upper_dim:=dim*Vector2(.94,.89)
	var top_dim:=upper_dim
	var cut_floor:=storeys
	var bright:=Color("#e9dec6")
	var edge:=tone.lerp(bright,.53)
	var dark:=Color("#324853")
	var blue:=Color("#538ba0") if shape_index==4 else Color("#48898f")
	var coral:=Color("#da8c74")
	var bend:=shape_index in [0,1]
	solid(t*Vector3(0,1.76,0),Vector3(dim.x,4.14,dim.y),yaw)
	if storeys>1:
		if shape_index in [2,3,4]: upper_dim*=Vector2(.89,.92)
		top_dim=upper_dim
		if tall:
			cut_floor=storeys-(5 if shape_index==4 else 3)
			top_dim*=Vector2(.70,.77) if shape_index==4 else Vector2(.76,.67)
		var lower_height:=float(cut_floor-1)*2.87
		solid(t*Vector3(0,base_wall+lower_height*.5-.03,-.35),Vector3(upper_dim.x,lower_height+.10,upper_dim.y),yaw)
		if cut_floor<storeys:
			var upper_height:=float(storeys-cut_floor)*2.87
			solid(t*Vector3(.32,base_wall+lower_height+upper_height*.5,-.83),Vector3(top_dim.x,upper_height+.07,top_dim.y),yaw)
			box(t*Vector3(0,base_wall+lower_height+.01,-.35),Vector3(upper_dim.x+.25,.32,upper_dim.y+.36),edge,yaw,true,420.)

	if bend:
		coast_slab(t*Vector3(0,3.83,-.06),Vector3(dim.x+1.23,.25,dim.y+1.30),yaw,edge)
		for upper in range(1,storeys):
			if shape_index==0 and upper%2==0: continue
			var y:=base_wall+float(upper-1)*2.87+.28
			coast_slab(t*Vector3(0,y,-.35),Vector3(upper_dim.x+1.35,.20,upper_dim.y+1.35),yaw,edge)
	for face in 4:
		var angle:=yaw+PI*.5*face
		var plane:=Basis(Vector3.UP,angle)
		var w:=dim.x if face%2==0 else dim.y
		var d:=dim.y if face%2==0 else dim.x
		var f:=Transform3D(plane,plane*Vector3(0,0,d*.5))
		skin(f*Vector3(0,1.790,0.),Vector2(w,4.260),false,angle,ceramic_wall(shape_index),"Ground floor ceramic and limewash",tone.lerp(bright,.32),Vector2(w/4.7,1.0))
		box(f*Vector3(0,.27,.12),Vector3(w,.51,.23),dark,angle,true)
		box(f*Vector3(0,3.83,.26),Vector3(w+.24,.25,.67),edge,angle,true)
		var bays:=maxi(3,roundi(w/3.82))
		var pitch:=w/float(bays)
		for j in bays:
			var xx:float=(float(j)+.5)*pitch-w*.5
			var door:=face==0 and j==bays/2
			var yy:=1.52 if door else 1.67
			if face in [0,1] or j%3!=2:
				var opening:=Vector2(pitch*.84,2.52 if door else 2.34)
				pane(f*Vector3(xx,yy,.262),opening,angle)
				for k in [-1,0,1]:
					box(f*Vector3(xx+float(k)*opening.x*.5,yy,.315),Vector3(.070,opening.y,.13),dark,angle,false)
				box(f*Vector3(xx,yy-opening.y*.52,.31),Vector3(opening.x+.18,.14,.53),edge,angle,false)
			else:
				for k in range(6):
					box(f*Vector3(xx,.55+float(k)*.35,.105),Vector3(pitch*.59,.075,.13),blue,angle,false)
		if face==0:
			box(f*Vector3(0,2.80,.64),Vector3(w*.90,.17,1.31),dark,angle,true)
			box(f*Vector3(0,2.85,1.27),Vector3(w*.90,.14,.15),coral if shape_index in [0,2] else blue,angle,false)
			box(f*Vector3(0,3.41,.27),Vector3(w*.73,.34,.19),dark,angle)
			label(copy,f*Vector3(0,3.42,.372),.30,angle,CREAM)
		if storeys<2:continue
		for floor_index in range(1,storeys):
			var is_top:=floor_index>=cut_floor
			var dims_at_floor:=top_dim if is_top else upper_dim
			var upper_w:=dims_at_floor.x if face%2==0 else dims_at_floor.y
			var upper_d:=dims_at_floor.y if face%2==0 else dims_at_floor.x
			var back:=t*Vector3(.32 if is_top else 0.,0.,-.83 if is_top else -.35)
			var u:=Transform3D(plane,back+plane*Vector3(0,0,upper_d*.5))
			var yy:=base_wall+float(floor_index-1)*2.87+1.50
			var mat:=tile if tall and not is_top else masonry
			skin(u*Vector3(0,yy-.065,0.),Vector2(upper_w,2.87),
				false,angle,mat,"Mineral cladding behind glazing",tone.lerp(bright,.20),Vector2(upper_w/5.15,.88))
			var count:=maxi(3,roundi(upper_w/(2.14 if tall else 3.02)))
			var interval:=upper_w/float(count)
			if tall:
				var pane_w:=interval*.94
				for j in count:
					var centre:=interval*((float(j)+.5)-float(count)*.5)
					pane(u*Vector3(centre,yy,.16),Vector2(pane_w,2.55),angle)
				if face in [0,1] and (floor_index%3==0 or is_top):
					box(u*Vector3(0,yy-1.22,.19),Vector3(upper_w+.14,.12,.32),edge,angle,false,310.)
			else:
				var terraced:bool=bend and face in [0,1] and (shape_index==1 or floor_index%2==1)
				if terraced:
					# One strong horizontal band, with short returns around corners.
					box(u*Vector3(0,yy-.87,.61),Vector3(upper_w*.94,.08,.096),blue,angle,false,231.)
					
				for j in count:
					var centre:=interval*((float(j)+.5)-float(count)*.5)
					pane(u*Vector3(centre,yy,.13),Vector2(interval*(.77 if terraced else .62),1.98 if terraced else 1.55),angle)
					if not terraced:
						box(u*Vector3(centre,yy-.87,.19),Vector3(interval*.70,.110,.27),edge,angle,false)
	# The outlines are legible from across the bay. No repeated gabled caps.
	var edges:=top_dim if storeys>1 else dim
	var roof_center:=Vector3(.32 if cut_floor<storeys else 0.,total+.12,-.83 if cut_floor<storeys else -.35)
	if bend:
		coast_slab(t*roof_center,Vector3(edges.x+.73,.34,edges.y+.84),yaw,edge)
	else:
		box(t*roof_center,Vector3(edges.x+.31,.34,edges.y+.36),edge,yaw,true,435.)
	# Shared workshop-made tops: terraces, lanterns and different cornice
	# silhouettes replace the nearly identical rooftop box on every lot.
	var skyline_ids:Array[StringName]=[&"roof_garden",&"hotel_terrace",&"harbor_sawtooth",&"finned_cap",&"deco_spire"]
	var shape := clampi(shape_index,0,skyline_ids.size()-1)
	var crown75 := MarinaRoofKit75.mesh_for(skyline_ids[shape])
	if crown75:
		var roof := MeshInstance3D.new()
		roof.name="QuayRoof_"+String(skyline_ids[shape])
		roof.mesh=crown75
		roof.position=t*(roof_center+Vector3(0,.27,0.))
		roof.rotation.y=yaw
		roof.scale=Vector3(edges.x*(.72 if tall else .81),6.3 if tall else 3.8,edges.y*.74)
		roof.visibility_range_end=415.
		roof.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(roof)

const MarinaRoofKit75 := preload("res://scripts/graphics/skyline_kit75.gd")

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
