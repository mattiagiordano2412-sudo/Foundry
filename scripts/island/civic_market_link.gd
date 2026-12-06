extends "res://scripts/island/street_art_night.gd"
## Bridge the two actual civic places with a legible route at street level.
## The route uses the existing terrain, road and sidewalks for all physics.
const WALK := [Vector2(-1196,-313),Vector2(-1188,-307),Vector2(-1178,-300),Vector2(-1165,-291),
	Vector2(-1164,-285),Vector2(-1163.5,-277),Vector2(-1164,-270),Vector2(-1164,-258),
	Vector2(-1165,-249),Vector2(-1170,-247),Vector2(-1178,-248),Vector2(-1182,-250)]
const NORTH := [Vector2(-1198,-316),Vector2(-1189,-313),Vector2(-1177,-305),Vector2(-1166,-298),
	Vector2(-1158.8,-294),Vector2(-1158.3,-289.4),Vector2(-1161,-284.8),Vector2(-1168.9,-284.9),Vector2(-1172.0,-289.7),
	Vector2(-1174,-294),Vector2(-1183,-296.5),Vector2(-1192,-302),Vector2(-1200,-311)]
const SOUTH := [Vector2(-1169.0,-274.0),Vector2(-1159.0,-274.2),Vector2(-1157.3,-270.1),Vector2(-1155.6,-263.1),
	Vector2(-1155.1,-252.0),Vector2(-1161.1,-245.0),Vector2(-1174.2,-242.7),Vector2(-1184.5,-242.9),
	Vector2(-1185,-250.7),Vector2(-1177.8,-251.2),Vector2(-1170.5,-256.3),Vector2(-1171.0,-266.0)]
const CITY_TILE := preload("res://assets/island_author_tiles.gdshader")
const CITY_ATLAS := preload("res://assets/environment/detail/street_tiles61.png")
const GREY := Color("#aea69a")
const JADE := Color("#607f77")
const CLAY := Color("#a57462")
const LIMESTONE_66 := Color("#c0b49e")
const INK := Color("#495f64")
var squares := 0
var marks := 0
var woodwork := 0

static func attach(region:Node3D,mobile:bool)->void:
	var shop:=new()
	region.add_child(shop)
	shop.land=region
	shop.begin("CivicMarketLink66",mobile)
	shop.setup_mats()
	shop.lay_rooms()
	shop.lay_market_seams()
	shop.crossing()
	shop.limestone_guides()
	shop.side_room()
	shop.work_yard_faces()
	shop.finish()
	shop.set_meta("civic_link_cells",shop.squares)
	shop.set_meta("civic_link_bars",shop.marks)
	shop.set_meta("civic_link_mounts",shop.woodwork)
	var route:=PackedVector3Array()
	for p:Vector2 in WALK:
		route.append(region.to_global(region.at(p)))
	shop.set_meta("civic_link_route",route)

func lay_rooms()->void:
	var stream:=batch_stream()
	for i in 2:
		var area:=PackedVector2Array(NORTH if i==0 else SOUTH)
		var r:=Rect2(area[0],Vector2.ZERO)
		for p:Vector2 in area:r=r.expand(p)
		var pitch:=.73
		for x in range(floori(r.position.x/pitch),ceili(r.end.x/pitch)):
			for z in range(floori(r.position.y/pitch),ceili(r.end.y/pitch)):
				var q:=Vector2(x,z)*pitch
				var lot:=PackedVector2Array([q,q+Vector2(pitch,0.),q+Vector2.ONE*pitch,q+Vector2(0.,pitch)])
				for patch:PackedVector2Array in Geometry2D.intersect_polygons(lot,area):
					var center:=Vector2.ZERO
					var open:=true
					for p:Vector2 in patch:
						center+=p/float(patch.size())
						if land.is_road_lane(p,.11):open=false
					if not open or land.is_road_lane(center,.14):continue
					var d:=100.0
					for j in range(1,WALK.size()):
						d=minf(d,center.distance_to(Geometry2D.get_closest_point_to_segment(center,WALK[j-1],WALK[j])))
					var base:=LIMESTONE_66 if i==0 else GREY
					var tone:=base.lerp(GREY if i==0 else CLAY,.29*float(posmod(x*13+z*7,9))/8.)
					if i==1 and d>1.63 and d<2.30:tone=CLAY
					if d>3.8:tone=tone.darkened(.075)
					var t:=Geometry2D.triangulate_polygon(patch)
					for j in range(0,t.size(),3):
						var a:=patch[t[j]]
						var b:=patch[t[j+1]]
						var c:=patch[t[j+2]]
						for p in [a,c,b] if (b-a).cross(c-a)<0. else [a,b,c]:
							stream.set_color(tone)
							stream.set_normal(Vector3.UP)
							stream.set_uv(p*.38)
							stream.add_vertex(land.at(p)+Vector3.UP*.210)
					if not t.is_empty():squares+=1
	var mat:=ShaderMaterial.new()
	mat.shader=CITY_TILE
	mat.set_shader_parameter("finish_detail",TILE61)
	mat.set_shader_parameter("finish_atlas",CITY_ATLAS)
	mat.set_shader_parameter("finish_library",FINISH_LIBRARY)
	mat.set_shader_parameter("surface_language",2)
	mat.set_shader_parameter("slab_pitch",Vector2(.83,.48))
	node_mesh(stream,"Limestone plaza and terracotta market passage",mat)

func limestone_guides()->void:
	# Slender basalt/verdegris insets follow one continuous centreline,
	# rather than blocky pixel bands cut across diagonal square tiles.
	var fine:=batch_stream()
	var way:=PackedVector2Array(WALK.slice(0,4))
	var region:=PackedVector2Array(NORTH)
	for i in range(1,way.size()):
		var a:=way[i-1]
		var b:=way[i]
		var length:=a.distance_to(b)
		var n:=ceili(length/0.52)
		var start:=way[maxi(i-2,0)].direction_to(b).orthogonal()
		var end:=a.direction_to(way[mini(i+1,way.size()-1)]).orthogonal()
		for j in n:
			var t0:=float(j)/float(n)
			var t1:=float(j+1)/float(n)
			var m0:=a.lerp(b,t0)
			var m1:=a.lerp(b,t1)
			var e0:=start.lerp(end,t0).normalized()
			var e1:=start.lerp(end,t1).normalized()
			for k in [-1.0,1.0]:
				var pts:=[m0+e0*(k*1.82-.071),m0+e0*(k*1.82+.071),m1+e1*(k*1.82+.071),m1+e1*(k*1.82-.071)]
				var valid:=true
				var verts:Array[Vector3]=[]
				for p:Vector2 in pts:
					if not Geometry2D.is_point_in_polygon(p,region) or land.is_road_lane(p,.20):
						valid=false
					verts.append(land.at(p)+Vector3.UP*.213)
				if valid:
					put_quad(fine,verts[0],verts[1],verts[2],verts[3],pts[0]*.32,pts[1]*.32,pts[2]*.32,pts[3]*.32,
						JADE.darkened(.04 if j%5<4 else .19))
	node_mesh(fine,"Continuous flush plaza guide in green-blue stone",finish_material(TILE61,Color("#cecbbf")))

func crossing()->void:
	var coat:=batch_stream()
	var belt:=batch_stream()
	for i in 26:
		var p:=Vector2(-1164.4,-291.0+float(i)*.75)
		var a:=p-Vector2(1.67,.185)
		var b:=p+Vector2(1.67,-.185)
		var c:=p+Vector2(1.67,.185)
		var d:=p+Vector2(-1.67,.185)
		var inner:=true
		var outer:=true
		for q:Vector2 in [a,b,c,d]:
			inner=inner and land.is_road_lane(q,-.22)
			outer=outer and not land.is_road_lane(q,.14)
		if inner:
			var verts:Array[Vector3]=[]
			for q:Vector2 in [a,b,c,d]:verts.append(Vector3(q.x,land.road_height(q,12.0)+.146,q.y))
			put_quad(coat,verts[0],verts[1],verts[2],verts[3],a*.28,b*.28,c*.28,d*.28,Color("#ddd2bc"))
			marks+=1
		elif outer and (i<7 or i>20):
			var pts:Array[Vector3]=[]
			for q:Vector2 in [a,b,c,d]:pts.append(land.at(q)+Vector3.UP*.215)
			put_quad(belt,pts[0],pts[1],pts[2],pts[3],a*.37,b*.37,c*.37,d*.37,JADE.lightened(.20))
	if marks>0:node_mesh(coat,"Mineral paint crossing on the existing road",finish_material(TILE61,Color("#eee7d5")))
	node_mesh(belt,"Raised-look approach bands at the crossing",finish_material(TILE61,Color("#e0ddcc")))

func side_room()->void:
	# Existing market end building: use the exact stored floor plan and roof
	# axis from west_frontages. Do not cover its windows or create fake doors.
	var market_end:=align(Vector2(-1178,-267),.14)
	var f:=face(market_end,6.008,0.,PI*.5)
	var iron:=Color("#446260")
	var brick:=Color("#af7b66")
	var cream:=Color("#c7b49e")
	mount(f,Vector3(0,.37,.092),Vector3(9.88,.59,.18),brick.darkened(.15))
	mount(f,Vector3(0,.69,.093),Vector3(9.92,.095,.23),cream)
	for u in [-4.70,4.70]:
		mount(f,Vector3(u,1.85,.079),Vector3(.22,2.32,.22),cream.darkened(.11))
		veranda_lamp(f,u,2.64)
	for u in [-3.84,3.70]:
		var plan:=f*Vector3(u,.92,.42)
		box(plan,Vector3(.78,1.02,.26),iron,.14+PI*.5)
		mount(f,Vector3(u,1.05,.586),Vector3(.56,.41,.028),cream)
		mount(f,Vector3(u,1.48,.404),Vector3(.88,.078,.389),CLAY.darkened(.18))
		woodwork+=1
	# Two shallow places to stop at the broad north side, not blocks in
	# the walking line. No fake traffic objects or new point lights.
	for q in [Vector2(-1195.4,-306.2),Vector2(-1181.8,-294.3),Vector2(-1169.2,-293.7),Vector2(-1168.1,-260.6)]:
		if land.is_road_lane(q,1.6):continue
		bounded_bed(q,Vector2(.92,2.18),.62)
		woodwork+=1
	set_meta("civic_link_edge",f.origin)

# A lower cobble bed seals the triangular gaps between the higher pavers
# and the original doors. Existing thresholds remain the height reference.
func lay_market_seams()->void:
	var outlines:=[
		[Vector2(-1188.0,-260.31),Vector2(-1174.0,-260.28),Vector2(-1170.15,-255.50),Vector2(-1167.80,-248.90),
		Vector2(-1178.75,-245.10),Vector2(-1188.15,-247.10)],
		[Vector2(-1171.50,-270.64),Vector2(-1168.80,-273.49),Vector2(-1168.78,-257.10),Vector2(-1171.72,-252.60),
		Vector2(-1173.72,-257.90)],
	]
	var st:=batch_stream()
	var n:=0
	for outline in outlines:
		var poly:=PackedVector2Array(outline)
		var r:=Rect2(poly[0],Vector2.ZERO)
		for p in poly:r=r.expand(p)
		for ix in range(floori(r.position.x/.56),ceili(r.end.x/.56)):
			for iz in range(floori(r.position.y/.56),ceili(r.end.y/.56)):
				var a:=Vector2(ix,iz)*.56
				var cell:=PackedVector2Array([a,a+Vector2(.56,0),a+Vector2.ONE*.56,a+Vector2(0,.56)])
				for patch:PackedVector2Array in Geometry2D.intersect_polygons(poly,cell):
					var clear:=true
					for p:Vector2 in patch:
						if land.is_road_lane(p,.085):clear=false
					if not clear:continue
					var tris:=Geometry2D.triangulate_polygon(patch)
					for j in tris:
						var p:=patch[j]
						st.set_normal(Vector3.UP)
						st.set_color(Color("#a79d91").lightened(float(posmod(ix*17+iz*3,11))*.013))
						st.set_uv(p*.41)
						st.add_vertex(land.at(p)+Vector3.UP*.192)
					if not tris.is_empty():n+=1
	var mat:=ShaderMaterial.new()
	mat.shader=CITY_TILE
	mat.set_shader_parameter("finish_detail",TILE61)
	mat.set_shader_parameter("finish_atlas",CITY_ATLAS)
	mat.set_shader_parameter("finish_library",FINISH_LIBRARY)
	mat.set_shader_parameter("surface_language",2)
	mat.set_shader_parameter("slab_pitch",Vector2(.52,.31))
	node_mesh(st,"Joined market thresholds, small granite setts",mat)
	set_meta("market_contact_setts_67",n)

## Refinish the surveyed faces of the real depot and adjacent retail return.
## They have different facade rhythms; all original openings/vents survive.
func work_yard_faces()->void:
	var rear:Transform3D=face(align(Vector2(-1153.597,-239.3242),.0950797),0.,-9.8907,PI)
	var side:Transform3D=face(align(Vector2(-1149.721,-261.5772),-2.895029),6.4976,0.,PI*.5)
	var plaster:=batch_stream()
	var ceramic:=batch_stream()
	var cement:=batch_stream()
	var copper:=Color("#8b624c")
	var slate:=Color("#55716e")
	var sand:=Color("#bca58c")
	var cream:=Color("#cfbf9f")
	# Across the actual depot elevation. Existing vent near u=4.2 is ahead of
	# this skin, as are the service leaf at u=-3.87 and the pipe near u=5.96.
	var courses:=[Vector2(.06,.69),Vector2(.77,3.89),Vector2(4.04,6.55),Vector2(6.63,7.52)]
	for j in courses.size():
		var heights:Vector2=courses[j]
		for i in 8:
			var lo:=-8.29+float(i)*2.072
			var hi:=lo+2.072
			var c:=sand.lightened(.08+float(posmod(i*7+j*3,6))*.020)
			if j==0:c=copper.darkened(.14)
			if j==3:c=sand.darkened(.08)
			wall_plate(plaster,rear,lo,hi,heights.x,heights.y,.019,c)
	for height in [.72,3.97,6.60,7.53]:
		mount(rear,Vector3(0,height,.098),Vector3(16.66,.098,.22),cream,false)
	for u in [-8.16,-5.41,-.76,2.79,7.92]:
		mount(rear,Vector3(u,2.07,.108),Vector3(.17,4.13,.22),sand.darkened(.15))
		mount(rear,Vector3(u,4.57,.094),Vector3(.23,.15,.26),cream,false)
	# Lower glazed wainscot in dark desaturated teal. Reserve the original
	# dark service leaf on this face, and frame it without a fake doorway.
	for span:Vector2 in [Vector2(-8.0,-4.72),Vector2(-3.01,7.98)]:
		wall_plate(ceramic,rear,span.x,span.y,.13,.64,.047,slate)
	for u in [-4.67,-3.08]:
		mount(rear,Vector3(u,1.11,.14),Vector3(.102,2.23,.23),cream)
	mount(rear,Vector3(-3.875,2.33,.15),Vector3(1.80,.15,.28),sand)
	# Tall metal louvres keep the old small vent in clear sight below.
	for data in [[-5.92,1.62],[.18,2.62],[4.71,1.97]]:
		var u:float=data[0]
		var width:float=data[1]
		mount(rear,Vector3(u,5.4,.050),Vector3(width,1.41,.09),Color("#3c4b50"),false)
		mount(rear,Vector3(u,4.66,.108),Vector3(width+.26,.112,.26),cream,false)
		mount(rear,Vector3(u,6.09,.10),Vector3(width+.28,.091,.23),cream,false)
		for row in 8:
			mount(rear,Vector3(u,4.88+float(row)*.146,.113),Vector3(width-.14,.047,.12),slate.lightened(.14),false)
		for end in [-1,1]:
			mount(rear,Vector3(u+width*.51*float(end),5.37,.072),Vector3(.082,1.40,.13),cream,false)
	for u in [-6.87,-1.62]:
		veranda_lamp(rear,u,3.05)
	# Metal notice frame with paper rails and a visual anchor at street level.
	mount(rear,Vector3(1.01,1.64,.107),Vector3(1.72,1.52,.14),Color("#343b3c"))
	for i in 3:
		var x:=.49+float(i)*.51
		mount(rear,Vector3(x,1.66,.194),Vector3(.422,.97,.034),[cream,Color("#91a9a0"),Color("#bb9170")][i],false)
		for n in 4:
			mount(rear,Vector3(x,1.36+float(n)*.14,.214),Vector3(.28,.016,.02),copper.darkened(.22),false)
	label("ATELIER   /   CONSEGNE",rear*Vector3(1.01,2.16,.218),.088,rear.basis.get_euler().y,Color("#eadbc6"))
	# Retail return facing the route. Keep its blue windows and rear door;
	# add a contrasting brick base and carved shallow bands only.
	wall_plate(plaster,side,-7.49,7.49,.05,.43,.043,Color("#997463"))
	mount(side,Vector3(0,.46,.114),Vector3(14.95,.078,.19),sand,false)
	mount(side,Vector3(0,3.55,.108),Vector3(14.96,.123,.21),cream,false)
	for u in [-6.99,6.99]:
		mount(side,Vector3(u,2.03,.088),Vector3(.219,3.04,.22),sand,false)
		veranda_lamp(side,u,2.66)
	node_mesh(plaster,"Warm plaster and brick bonded to measured facades",finish_material(IVORY,Color("#f1e3ce")))
	node_mesh(ceramic,"Glazed market-depot plinth with service leaf retained",finish_material(CERAMIC61,Color("#dee8db")))
	var pads:=0
	# Two narrow sidewalks follow the actual measured wall bases.
	for spec in [[rear,16.42,2.22],[side,14.95,1.81]]:
		var t:Transform3D=spec[0]
		var width:float=spec[1]
		var depth:float=spec[2]
		for i in ceili(width/.57):
			var lo:=-width*.5+float(i)*.57
			var hi:=minf(lo+.57,width*.5)
			for q in 3:
				var a:=depth*float(q)/3.
				var b:=depth*float(q+1)/3.
				var world:=[t*Vector3(lo,0,a),t*Vector3(hi,0,a),t*Vector3(hi,0,b),t*Vector3(lo,0,b)]
				var p2:Array[Vector2]=[]
				var vertices:Array[Vector3]=[]
				var edge_ok:=true
				for p:Vector3 in world:
					var p0:=Vector2(p.x,p.z)
					if land.is_road_lane(p0,.095):edge_ok=false
					p2.append(p0)
					vertices.append(land.at(p0)+Vector3.UP*.181)
				if not edge_ok:continue
				put_quad(cement,vertices[0],vertices[1],vertices[2],vertices[3],p2[0]*.44,p2[1]*.44,p2[2]*.44,p2[3]*.44,sand.darkened(.15+.012*float((i+q)%4)))
				pads+=1
	node_mesh(cement,"Continuous stone at both wall contacts",finish_material(TILE61,Color("#e8dfd1")))
	set_meta("market_rear_67",rear)
	set_meta("market_side_67",side)
	set_meta("market_edge_panels_67",pads)

func wall_plate(stream:SurfaceTool,t:Transform3D,x0:float,x1:float,y0:float,y1:float,depth:float,tone:Color)->void:
	var a:=Vector3(x0,y0,depth)
	var b:=Vector3(x1,y0,depth)
	var c:=Vector3(x1,y1,depth)
	var d:=Vector3(x0,y1,depth)
	put_quad(stream,t*a,t*d,t*c,t*b,Vector2(x0,y0)*.36,Vector2(x0,y1)*.36,Vector2(x1,y1)*.36,Vector2(x1,y0)*.36,tone)
