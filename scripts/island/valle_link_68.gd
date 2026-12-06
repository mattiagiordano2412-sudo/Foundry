extends "res://scripts/island/street_art_night.gd"
## A real east-side approach to the existing clinic court, not an isolated pad.
## Fit around the service-road fork and the retained warehouse footprint.
const START68 := 364.7
const END68 := 420.3
const SALT68 := Color("#c4b6a1")
const GRAVEL68 := Color("#9c9e8b")
const CLAY68 := Color("#a78066")
const STEEL68 := Color("#436463")
const CHAR68 := Color("#445157")
const TILE68 := preload("res://assets/island_author_tiles.gdshader")
const ATLAS68 := preload("res://assets/environment/detail/street_tiles61.png")
var cov68:=0
var z_samples:=PackedVector3Array()
var pavement_samples:=PackedVector3Array()

static func attach(region:Node3D,mobile:bool)->void:
	var pass68:=new()
	pass68.land=region
	region.add_child(pass68)
	pass68.begin("ValleRoadJoin68",mobile)
	pass68.setup_mats()
	pass68.pavement68()
	pass68.service_apron68()
	pass68.waiting_bay68()
	pass68.warehouse68()
	pass68.finish()
	pass68.set_meta("valle_approach_route",pass68.z_samples)
	pass68.set_meta("valle_approach_surface",pass68.pavement_samples)
	pass68.set_meta("valle_approach_cells",pass68.cov68)

func curb68(z:float)->float:
	# Stop at the first free point east of the boulevard, not at the first
	# outside edge of the separate diagonal factory road.
	for i in 106:
		var x:=171.0+.14*float(i)
		if not land.is_road_lane(Vector2(x,z),.145):return x
	return 185.70

func width68(z:float)->float:
	return 4.70+8.65*smoothstep(370.,381.,z)*(1.-smoothstep(413.,419.3,z))

func surface68(p:Vector2,edge:float)->Vector3:
	var d:=p.x-edge
	var ends:=smoothstep(START68,START68+3.7,p.y)*(1.-smoothstep(416.55,END68,p.y))
	return land.at(p)+Vector3.UP*(.026+ends*(.096*smoothstep(.10,.95,d)+.039*smoothstep(4.6,7.9,d)))

func pavement68()->void:
	var meshes:=batch_stream()
	var border:=batch_stream()
	for i in 95:
		var z0:=lerpf(START68,END68,float(i)/95.)
		var z1:=lerpf(START68,END68,float(i+1)/95.)
		var left:=curb68(z0)
		var next:=curb68(z1)
		var ca:=[.0,.22,.73,1.44,2.35,3.29,4.09,4.70]
		var cb:=ca.duplicate()
		for k in range(1,10):
			ca.append(lerpf(4.70,width68(z0),float(k)/9.))
			cb.append(lerpf(4.70,width68(z1),float(k)/9.))
		for j in ca.size()-1:
			if ca[j+1]-ca[j]<.01 and cb[j+1]-cb[j]<.01:continue
			var coords:=[Vector2(left+ca[j],z0),Vector2(left+ca[j+1],z0),Vector2(next+cb[j+1],z1),Vector2(next+cb[j],z1)]
			var clear:=true
			for p:Vector2 in coords:
				if land.is_road_lane(p,.07):clear=false
			if not clear:continue
			var a:=surface68(coords[0],left)
			var b:=surface68(coords[1],left)
			var c:=surface68(coords[2],next)
			var d:=surface68(coords[3],next)
			var color:=SALT68.darkened(float(posmod(i*17+j*7,9))*.013)
			if j in [0,6]:color=STEEL68.lightened(.27)
			if j>=7:color=GRAVEL68.lerp(CLAY68,.28*smoothstep(383.,400.,z0)+.19*float((i+j)%4)/3.)
			if j==8 and i%8<5:color=CLAY68
			put_quad(meshes,a,b,c,d,coords[0]*.35,coords[1]*.35,coords[2]*.35,coords[3]*.35,color)
			if j==3 and i%5==0:pavement_samples.append((a+b+c+d)*.25)
			cov68+=1
		var q0:=Vector2(left+.18,z0)
		var q1:=Vector2(next+.18,z1)
		var b0:=surface68(q0,left)+Vector3.UP*.004
		var b1:=surface68(q1,next)+Vector3.UP*.004
		put_quad(border,b1,b0,b0-Vector3.UP*.08,b1-Vector3.UP*.08,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,GRAVEL68.darkened(.27))
	var mortar:=ShaderMaterial.new()
	mortar.shader=TILE68
	mortar.set_shader_parameter("finish_detail",TILE61)
	mortar.set_shader_parameter("finish_atlas",ATLAS68)
	mortar.set_shader_parameter("finish_library",FINISH_LIBRARY)
	mortar.set_shader_parameter("surface_language",2)
	mortar.set_shader_parameter("slab_pitch",Vector2(.93,.76))
	node_mesh(meshes,"Limestone sidewalk and service arrival apron",mortar,true)
	node_mesh(border,"Regional curb continues to the clinic",finish_material(TILE61,Color("#d0cabe")))
	for z in range(366,426,2):
		var q:=Vector2(curb68(float(z))+2.70,float(z))
		z_samples.append(land.to_global(surface68(q,curb68(q.y))))

func service_apron68()->void:
	# The swept sidewalk alone would stop a few metres from the actual
	# corner. This lower apron links the depot's fitted stone collar
	# and the clinic court without covering the neighbouring green.
	var poly:=PackedVector2Array([Vector2(185.6,382.6),Vector2(194.5,385.5),
		Vector2(203.7,391.7),Vector2(196.9,401.8),Vector2(207.2,411.8),
		Vector2(207.5,416.0),Vector2(201.9,419.5),Vector2(186.0,419.4),
		Vector2(184.8,410.6),Vector2(184.7,393.8)])
	var st:=batch_stream()
	var kept:=0
	var step:=.68
	for ix in range(floori(184./step),ceili(208./step)):
		for iz in range(floori(382./step),ceili(420./step)):
			var a:=Vector2(ix,iz)*step
			var quad:=PackedVector2Array([a,a+Vector2(step,0.),a+Vector2.ONE*step,a+Vector2(0.,step)])
			for clipped:PackedVector2Array in Geometry2D.intersect_polygons(quad,poly):
				var triangles:=Geometry2D.triangulate_polygon(clipped)
				var ok:=true
				for p in clipped:
					if land.is_road_lane(p,.15):ok=false
				if not ok:continue
				var tone:=GRAVEL68.lerp(SALT68,.45+float(posmod(ix*13+iz*23,9))*.03)
				if ix%13==0:tone=CLAY68.lightened(.11)
				for k in triangles:
					var p:=clipped[k]
					st.set_color(tone)
					st.set_uv(p*.35)
					st.set_normal(Vector3.UP)
					st.add_vertex(land.at(p)+Vector3.UP*(.131+.056*smoothstep(185.5,194.,p.x)))
				if not triangles.is_empty():kept+=1
	var mortar:=ShaderMaterial.new()
	mortar.shader=TILE68
	mortar.set_shader_parameter("finish_detail",TILE61)
	mortar.set_shader_parameter("finish_atlas",ATLAS68)
	mortar.set_shader_parameter("finish_library",FINISH_LIBRARY)
	mortar.set_shader_parameter("surface_language",2)
	mortar.set_shader_parameter("slab_pitch",Vector2(.69,.51))
	node_mesh(st,"Warm setts between sidewalk and original warehouse",mortar)
	set_meta("valle_approach_yard",kept)

func waiting_bay68()->void:
	# Open-sided shelter is a stop out of the pedestrian stream. Its posts
	# and seat are the only new solid scenery (outside all route samples).
	var p:=Vector2(186.7,390.1)
	var foot:=surface68(p,curb68(p.y))
	var t:=Transform3D(Basis(Vector3.UP,PI*.5),foot)
	var roof:=batch_stream()
	for x in [-2.93,2.93]:
		for offset in [-.80,.68]:
			var f:=t*Vector3(x,0,offset)
			box(f+Vector3.UP*1.25,Vector3(.122,2.48,.149),STEEL68,PI*.5)
			box(f+Vector3.UP*.086,Vector3(.26,.164,.29),CHAR68,PI*.5)
			solid(f+Vector3.UP*1.21,Vector3(.15,2.48,.18),PI*.5)
		mount(t,Vector3(x,2.40,.0),Vector3(.137,.199,2.12),CHAR68,false)
	for k in 12:
		var x:=-3.21+float(k)*.535
		var a:=t*Vector3(x,2.47,1.06)
		var b:=t*Vector3(x+.535,2.47,1.06)
		var c:=t*Vector3(x+.535,2.70,-1.14)
		var d:=t*Vector3(x,2.70,-1.14)
		put_quad(roof,a,b,c,d,Vector2.ZERO,Vector2(.5,0),Vector2(.5,2.2),Vector2(0,2.2),CLAY68.darkened(float(k%4)*.035))
		mount(t,Vector3(x+.04,2.564,-.12),Vector3(.032,.080,2.22),CHAR68,false)
	node_mesh(roof,"Waiting bay copper-toned folded roof",finish_material(TILE61,Color("#e1d3bb")))
	mount(t,Vector3(0,2.42,1.064),Vector3(6.45,.146,.18),STEEL68)
	mount(t,Vector3(0,2.49,-1.142),Vector3(6.45,.192,.12),STEEL68)
	for a in [-1.5,-.50,.50,1.5]:
		mount(t,Vector3(a,.28,-.43),Vector3(.102,.53,.48),CHAR68)
	for k in 6:
		mount(t,Vector3(0,.55,-.725+float(k)*.095),Vector3(3.46,.063,.082),Color("#987558").lightened(float(k%3)*.06))
	solid(t*Vector3(0,.26,-.49),Vector3(3.46,.53,.57),PI*.5)
	mount(t,Vector3(0,1.03,-.96),Vector3(3.46,.63,.112),STEEL68.darkened(.2))
	for x in [-4.8,5.28]:
		var w:=t*Vector3(x,0,-.5)
		var q:=Vector2(w.x,w.z)
		bounded_bed(q,Vector2(1.16,2.03),.0)
	label("RACCORDO EST",t*Vector3(-1.77,2.43,1.172),.103,PI*.5,Color("#eddec1"))
	set_meta("valle_approach_shelter",foot)

func warehouse68()->void:
	var f:=face(align(Vector2(206.6555,403.3514),2.441151),10.6035,0.,PI*.5)
	var wall:=batch_stream()
	var podium:=Color("#a78a75")
	# Retain the existing side doors and windows; only fill at foot and eaves.
	mount(f,Vector3(0,.24,.043),Vector3(15.48,.39,.087),CLAY68.darkened(.14),false)
	mount(f,Vector3(0,.46,.104),Vector3(15.55,.101,.225),podium.lightened(.26),false)
	mount(f,Vector3(0,3.44,.088),Vector3(15.42,.169,.194),podium.lightened(.20))
	for u in [-7.193,7.19]:
		mount(f,Vector3(u,1.68,.105),Vector3(.218,2.42,.22),podium)
		veranda_lamp(f,u,2.82)
	for u in [-1.67,1.56]:
		mount(f,Vector3(u,1.47,.037),Vector3(1.38,1.06,.09),CHAR68,false)
		mount(f,Vector3(u,.91,.112),Vector3(1.55,.112,.237),podium,false)
		mount(f,Vector3(u,2.04,.105),Vector3(1.55,.122,.232),podium,false)
		for k in 7:
			mount(f,Vector3(u,1.06+float(k)*.134,.095),Vector3(1.28,.052,.127),STEEL68.lightened(.17),false)
	var sample:=PackedVector3Array()
	for x in [-5.2,-1.4,1.4,5.2]:
		sample.append(land.to_global(f*Vector3(x,1.76,0.)))
	set_meta("valle_approach_facade",sample)
	set_meta("valle_approach_normal",f.basis.z)
	for i in 28:
		var u:=-7.82+float(i)*.558
		var z:=u+.558
		for k in 3:
			var a:=float(k)*.75
			var b:=a+.75
			var corners:=[f*Vector3(u,0.,a),f*Vector3(z,0.,a),f*Vector3(z,0.,b),f*Vector3(u,0.,b)]
			var pts:Array[Vector3]=[]
			var valid:=true
			for c:Vector3 in corners:
				var p:=Vector2(c.x,c.z)
				if land.is_road_lane(p,.14):valid=false
				pts.append(land.at(p)+Vector3.UP*.197)
			if valid:put_quad(wall,pts[0],pts[1],pts[2],pts[3],Vector2(u,a),Vector2(z,a),Vector2(z,b),Vector2(u,b),podium.lightened(.30))
	node_mesh(wall,"Stone contact walk around warehouse wall",finish_material(TILE61,Color("#e7d9c9")))
