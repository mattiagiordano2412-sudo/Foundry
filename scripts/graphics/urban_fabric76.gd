extends RefCounted
## Semantic ground material under the live island: pads connect to streets,
## public courts and alleys. Water, park interiors and Pine's woods are excluded.
const RES := 1024
const BOUNDS := Rect2(-2048.,-1792.,4096.,3584.)
const URBAN := [
	Rect2(-1726,-733,1168,895), Rect2(-1820,-1130,422,355),
	Rect2(789,392,814,932), Rect2(-492,-1050,752,317),
	Rect2(481,-137,492,522), Rect2(-577,321,350,644),
	Rect2(-1520,307,538,564), Rect2(95,308,194,327),
]
# The edge is authored as joined property blocks, not a town-wide blanket.
# Public green and paths outside this series retain their own materials.
const MARINA_BLOCKS76 := [
	[Vector2(1159,1141),Vector2(1171,1127),Vector2(1231,1140),Vector2(1247,1164),Vector2(1236,1184),Vector2(1190,1175),Vector2(1164,1160)],
	[Vector2(1231,1175),Vector2(1255,1156),Vector2(1308,1168),Vector2(1343,1185),Vector2(1325,1221),Vector2(1269,1221),Vector2(1241,1207)],
]
const GARDENS := [
	[Vector2(1331,1135),Vector2(10.3,8.2)],
	[Vector2(1289,1128),Vector2(7.7,3.8)],
	[Vector2(1314,1136),Vector2(7.2,4.0)],
	[Vector2(1362,1162),Vector2(7.0,4.1)],
	[Vector2(-1181,-331),Vector2(10.,10.5)],
	[Vector2(1384,891),Vector2(10.3,12.)],
	[Vector2(1276,1025),Vector2(9.2,8.4)],
]
const WALK_STONE := preload("res://assets/environment/art_marina/quay.jpg")
const WALK_SHADER := preload("res://assets/environment/art_marina/quay_court74.gdshader")
const CLUSTER := 6.
var foot_index:Dictionary={}
var sidewalk_metres:=0.
var curb_metres:=0.
var heat:=PackedByteArray()
var deck:=PackedByteArray()
var edge:=PackedByteArray()
var kinds:=PackedByteArray()
var grid_step:=BOUNDS.size/float(RES)
var accepted:=0
var zone_counts:Dictionary={}
var buildings:Array[Dictionary]=[]
var known:Dictionary={}

static func mount(land:Node3D) -> void:
	var maker:=new()
	await maker.build(land)

func zone(q:Vector2) -> int:
	for i in URBAN.size():
		if URBAN[i].has_point(q):return i
	return -1

func grid(q:Vector2) -> Vector2i:
	return Vector2i(((q-BOUNDS.position)/grid_step).floor())

func location(x:int,z:int) -> Vector2:
	return BOUNDS.position+(Vector2(x,z)+Vector2.ONE*.5)*grid_step

func hash76(q:Vector2) -> Vector2i:
	return Vector2i(floori(q.x/6.),floori(q.y/6.))

func has_near76(q:Vector2) -> bool:
	var cell:=hash76(q)
	for x in [-1,0,1]:
		for z in [-1,0,1]:
			for p:Vector2 in known.get(cell+Vector2i(x,z),[]):
				if p.distance_squared_to(q)<6.7*6.7:return true
	return false

func plot(land:Node3D,p:Vector3,dims:Vector2,yaw:float,ward:int,exact:bool) -> void:
	var q:=Vector2(p.x,p.z)
	var group:=zone(q)
	if group<0 or p.y<.59:return
	if not exact and has_near76(q):return
	var cell:=hash76(q)
	if not known.has(cell):known[cell]=[]
	known[cell].append(q)
	zone_counts[group]=int(zone_counts.get(group,0))+1
	accepted+=1
	buildings.append({"point":q,"w":dims,"yaw":yaw,"group":group,"ward":ward})
	var kind:=193 if group in [2,3] else (80 if group in [1,5,6] else 135)
	var footprint:=dims*.5+Vector2(3.55,3.65)
	var reach:=footprint+Vector2(17.,17.)
	var radius:=reach.length()
	var lo:=grid(q-Vector2.ONE*radius)
	var hi:=grid(q+Vector2.ONE*radius)+Vector2i.ONE
	for z in range(maxi(0,lo.y),mini(RES,hi.y)):
		for x in range(maxi(0,lo.x),mini(RES,hi.x)):
			var offset:Vector2=(location(x,z)-q).rotated(yaw).abs()
			var outside:float=(offset-footprint).max(Vector2.ZERO).length()
			if outside>17.15:continue
			var idx:=z*RES+x
			var strength:=1.-smoothstep(0.,17.15,outside)
			heat[idx]=mini(255,heat[idx]+roundi(strength*(109 if exact else 91)))
			var target:=roundi((1.-smoothstep(.20,3.8,outside))*255.)
			if target>deck[idx]:
				deck[idx]=target
				kinds[idx]=kind

func close_marina_blocks(land:Node3D) -> void:
	for contour in MARINA_BLOCKS76:
		var polygon:=PackedVector2Array(contour)
		var bounds:=Rect2(polygon[0],Vector2.ZERO)
		for p in polygon: bounds=bounds.expand(p)
		var lo:=grid(bounds.position)
		var hi:=grid(bounds.end)+Vector2i.ONE
		for z in range(lo.y,hi.y):
			for x in range(lo.x,hi.x):
				var q:=location(x,z)
				if not Geometry2D.is_point_in_polygon(q,polygon):continue
				var idx:=z*RES+x
				if heat[idx]<58 or land.ground(q)<.67:continue
				var rim:=INF
				for e in polygon.size():
					rim=minf(rim,q.distance_to(Geometry2D.get_closest_point_to_segment(q,polygon[e],polygon[(e+1)%polygon.size()])))
				edge[idx]=maxi(edge[idx],roundi(smoothstep(.18,4.2,rim)*244.))
				if kinds[idx]==0:kinds[idx]=193

func preserve_gardens() -> void:
	for garden in GARDENS:
		var q:Vector2=garden[0]
		var span:Vector2=garden[1]
		var lo:=grid(q-span-Vector2.ONE*3.)
		var hi:=grid(q+span+Vector2.ONE*3.)+Vector2i.ONE
		for z in range(maxi(0,lo.y),mini(RES,hi.y)):
			for x in range(maxi(0,lo.x),mini(RES,hi.x)):
				var radial:=((location(x,z)-q)/span).length()
				var mask:=smoothstep(.71,1.12,radial)
				var idx:=z*RES+x
				if deck[idx]<247:
					heat[idx]=roundi(heat[idx]*mask)
					edge[idx]=roundi(edge[idx]*mask)

func road_belt(route:PackedVector2Array,width:float) -> void:
	for i in range(1,route.size()):
		var first:=route[i-1]
		var last:=route[i]
		var near:=first.lerp(last,.5)
		if zone(near)<0:continue
		var grow:=width*.5+7.0
		var box:=Rect2(first,Vector2.ZERO).expand(last).grow(grow)
		var lo:=grid(box.position)
		var hi:=grid(box.end)+Vector2i.ONE
		for z in range(maxi(0,lo.y),mini(RES,hi.y)):
			for x in range(maxi(0,lo.x),mini(RES,hi.x)):
				var idx:=z*RES+x
				if heat[idx]<82 and deck[idx]<90:continue
				var p:=location(x,z)
				var dist:=p.distance_to(Geometry2D.get_closest_point_to_segment(p,first,last))
				if dist>grow:continue
				var width_weight:=1.-smoothstep(width*.5+3.45,grow,dist)
				var shouldered:=roundi(width_weight*(137.+float(heat[idx])*.46))
				edge[idx]=mini(255,maxi(edge[idx],shouldered))
				if kinds[idx]==0:kinds[idx]=150

func gather(land:Node3D) -> void:
	for row:Dictionary in land.architecture_sites:
		var ward:int=row.district
		var pitch:float=row.width
		var depth:=clampf(float(row.get("front",pitch*.42))*2.,8.,42.)
		plot(land,row.position,Vector2(pitch,depth),float(row.yaw),ward,true)
	for row:Dictionary in land.tower_inventory:
		plot(land,row.position,row.get("footprint76",Vector2(18.,19.)),float(row.get("yaw76",0.)),row.district,true)
	var marina:=land.get_node_or_null("MarinaArtEdge")
	if marina:
		for spec:Array in marina.BLOCKS:
			plot(land,land.at(spec[0]),spec[1],spec[2],6,true)
	var west:=land.get_node_or_null("MarinaWestQuarter74")
	if west:
		for row:Dictionary in west.get_meta("west_plots74",[]):
			plot(land,land.at(row.location),row.size,row.yaw,6,true)
	var transition:=land.get_node_or_null("MarinaTransition77")
	if transition:
		for row:Dictionary in transition.get_meta("transition_plots77",[]):
			plot(land,land.at(row.location),row.size,row.yaw,6,true)
	var promenade79:=land.get_node_or_null("MarinaPromenade79")
	if promenade79:
		for row:Dictionary in promenade79.get_meta("bay_courts79",[]):
			plot(land,land.at(row.location),row.size,row.yaw,6,true)
	for venue in ["ValleExchange80","PortoExchange80"]:
		var corner80:=land.get_node_or_null(venue)
		if corner80:
			for row:Dictionary in corner80.get_meta("arrival80",{}).get("sites",[]):
				plot(land,land.at(row.location),row.size,row.yaw,7 if venue=="ValleExchange80" else 9,true)
	var lido81:=land.get_node_or_null("LidoCitywall81")
	if lido81:
		for row:Dictionary in lido81.get_meta("citywall81",{}).get("plots",[]):
			plot(land,land.at(row.location),row.size,row.yaw,8,true)
	var civic86:=land.get_node_or_null("CivicCenter86")
	if civic86:
		for row:Dictionary in civic86.get_meta("civic_86",{}).get("plots",[]):
			plot(land,land.at(row.location),row.size,row.yaw,0,true)
	var basin82:=land.get_node_or_null("MarinaBasin82")
	if basin82:
		for row:Dictionary in basin82.get_meta("marina_basin82",{}).get("plots",[]):
			plot(land,land.at(row.location),row.size,row.yaw,6,true)
	var inland:=land.get_node_or_null("MarinaInland")
	if inland:
		for row:Dictionary in inland.get_meta("inland_profiles",[]):
			plot(land,land.at(row.center),row.footprint,row.angle,6,true)
	for item:Dictionary in land.inventory:
		if item.kind!=&"edificio":continue
		plot(land,item.position,Vector2(11.9,10.2),0.,0,false)

func index_walks(land:Node3D) -> void:
	for entry in land.map_features:
		if entry.kind!="paths" or not entry.has("points"):continue
		var route:PackedVector2Array=entry.points
		var width:float=float(entry.get("width",2.5))*.54+.73
		for i in range(1,route.size()):
			var n:=maxi(1,ceili(route[i-1].distance_to(route[i])/2.3))
			for j in n+1:
				var p:=route[i-1].lerp(route[i],float(j)/float(n))
				if zone(p)<0:continue
				var key:=Vector2i((p/CLUSTER).floor())
				if not foot_index.has(key):foot_index[key]=[]
				foot_index[key].append(Vector3(p.x,p.y,width))
	for route:PackedVector2Array in land.walking_routes:
		for i in range(0,route.size(),2):
			var p:=route[i]
			if zone(p)<0:continue
			var key:=Vector2i((p/CLUSTER).floor())
			if not foot_index.has(key):foot_index[key]=[]
			foot_index[key].append(Vector3(p.x,p.y,2.1))

func has_footway(q:Vector2) -> bool:
	var key:=Vector2i((q/CLUSTER).floor())
	for x in [-1,0,1]:
		for z in [-1,0,1]:
			for p:Vector3 in foot_index.get(key+Vector2i(x,z),[]):
				if q.distance_squared_to(Vector2(p.x,p.y))<p.z*p.z:return true
	return false

func near_hard_urban(q:Vector2) -> bool:
	var cell:=grid(q)
	if cell.x<0 or cell.y<0 or cell.x>=RES or cell.y>=RES:return false
	var i:=cell.y*RES+cell.x
	return heat[i]>=149 or deck[i]>=134

func curb_quad(stream:SurfaceTool,land:Node3D,corners:PackedVector2Array,lift:float,tone:Color) -> void:
	var vertices:=PackedVector3Array()
	for q in corners:
		vertices.append(Vector3(q.x,float(land.ground(q))+lift,q.y))
	var face:Vector3=(vertices[2]-vertices[0]).cross(vertices[1]-vertices[0])
	var walk:=[0,1,2,0,2,3] if face.y>0. else [0,2,1,0,3,2]
	for i in walk:
		stream.set_color(tone)
		stream.set_normal(Vector3.UP)
		stream.set_uv(corners[i]*.32)
		stream.add_vertex(vertices[i])

func sidewalks(land:Node3D) -> void:
	index_walks(land)
	var streams:Dictionary={}
	var occupied:Dictionary={}
	for lane in land.map_features:
		if lane.kind!="roads" or not lane.has("points"):continue
		var width:float=float(lane.width)
		var route:PackedVector2Array=lane.points
		for i in range(1,route.size()):
			var first:=route[i-1]
			var last:=route[i]
			var span:=first.distance_to(last)
			if span<.10:continue
			var k:=maxi(1,ceili(span/2.8))
			var axis:=first.direction_to(last).orthogonal()
			for j in k:
				var a:=first.lerp(last,float(j)/k)
				var b:=first.lerp(last,float(j+1)/k)
				for s in [-1.,1.]:
					var normal:=axis*float(s)
					var from:=normal*(width*.5+.52)
					var to:=normal*(width*.5+2.42)
					var polygons:=PackedVector2Array([a+from,b+from,b+to,a+to])
					var center:=a.lerp(b,.5)+(from+to)*.5
					if zone(center)<0 or not near_hard_urban(center) or has_footway(center):continue
					var ID:=Vector2i((center/2.2).floor())
					if occupied.has(ID):continue
					var clear:=true
					var start_y:float=land.ground(center)
					for p in polygons:
						if land.is_road_lane(p,.12) or absf(land.ground(p)-start_y)>.57:
							clear=false
							break
					if not clear or start_y<.63:continue
					occupied[ID]=true
					var sector:=Vector2i((center/144.).floor())
					if not streams.has(sector):
						var made:=SurfaceTool.new()
						made.begin(Mesh.PRIMITIVE_TRIANGLES)
						streams[sector]=made
					var st:SurfaceTool=streams[sector]
					var tone:=Color("#cdc8b7").lerp(Color("#b5b3aa"),float(posmod(ID.x*7+ID.y*3,11))*.043)
					curb_quad(st,land,polygons,.10,tone)
					var curb_far:=from+normal*.19
					curb_quad(st,land,PackedVector2Array([a+from,b+from,b+curb_far,a+curb_far]),.142,Color("#d5c6ab"))
					sidewalk_metres+=span/float(k)
					curb_metres+=span/float(k)
	var finish:=ShaderMaterial.new()
	finish.shader=WALK_SHADER
	finish.set_shader_parameter("finish_detail",WALK_STONE)
	var additions:=Node3D.new()
	additions.name="Connected urban sidewalks"
	land.add_child(additions)
	for sector in streams:
		var st:SurfaceTool=streams[sector]
		var mesh:=MeshInstance3D.new()
		mesh.name="Municipal pavement %s,%s" % [sector.x,sector.y]
		mesh.mesh=st.commit()
		mesh.material_override=finish
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.visibility_range_end=205.
		additions.add_child(mesh)

func build(land:Node3D) -> void:
	heat.resize(RES*RES);deck.resize(RES*RES);edge.resize(RES*RES);kinds.resize(RES*RES)
	gather(land)
	close_marina_blocks(land)
	for lane in land.map_features:
		await land.world_slice()
		if lane.kind!="roads" or not lane.has("points"):continue
		road_belt(lane.points,float(lane.width))
	preserve_gardens()
	sidewalks(land)
	var pixels:=PackedByteArray()
	pixels.resize(RES*RES*3)
	var joins:=0
	var hard:=0
	for i in heat.size():
		if i%32768==0: await land.world_slice()
		# Two neighbouring plots, or a supported road shoulder, connect
		# their aprons. An isolated object does not colonize a grass field.
		var block_join:=roundi(smoothstep(119.,222.,float(heat[i]))*245.0)
		var surface:=maxi(deck[i],maxi(edge[i],block_join))
		pixels[i*3]=surface
		pixels[i*3+1]=kinds[i] if kinds[i]>0 else 128
		pixels[i*3+2]=heat[i]
		joins+=int(surface>155 and deck[i]<85)
		hard+=int(surface>155)
	var image:=Image.create_from_data(RES,RES,false,Image.FORMAT_RGB8,pixels)
	var material_tex:=ImageTexture.create_from_image(image)
	var assigned:=0
	var materials:Dictionary={}
	for mesh:MeshInstance3D in land.find_children("*","MeshInstance3D",true,false):
		if not mesh.mesh:continue
		for i in mini(mesh.mesh.get_surface_count(),2):
			var material:=mesh.get_active_material(i) as ShaderMaterial
			if not material or not material.shader.resource_path.ends_with("/island_ground.gdshader"):continue
			var material_id:=material.get_instance_id()
			if not materials.has(material_id):
				material.set_shader_parameter("urban_fabric_map",material_tex)
				material.set_shader_parameter("urban_fabric_enabled",true)
				materials[material_id]=true
			assigned+=1
	var planted:=0
	for pt in GARDENS:
		var uv:=grid(pt[0])
		if pixels[(uv.y*RES+uv.x)*3]<100:planted+=1
	var info:Dictionary={"footprints":accepted,"joins":joins,"hard":hard,"zones":zone_counts,"materials":assigned,
		"gardens":planted,"bounds":BOUNDS,"sidewalk_metres":sidewalk_metres}
	if "--facade-audit" in OS.get_cmdline_user_args():info["debug_sample"]=image
	land.set_meta("urban_fabric76",info)
	print("URBAN_FABRIC76 footprints=",accepted," zones=",zone_counts," connected_cells=",joins," hard_cells=",hard,
		" terrain_materials=",assigned," gardens=",planted," sidewalk_m=",sidewalk_metres)
