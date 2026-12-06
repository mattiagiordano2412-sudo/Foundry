extends "res://scripts/island/marina_art_edge.gd"
## Eastern edge of the existing county connector. One public footway
## moves from the last town parcel into the Pine Creek tree line.
const WALK54 := [
	Vector2(177.4,331.),Vector2(177.5,321.),Vector2(177.5,308.),
	Vector2(177.65,295.),Vector2(177.45,281.),Vector2(177.4,270.),Vector2(177.4,259.),
]
const YARD := Color("#b0a491")
const BARK := Color("#805949")
const FIELD := Color("#697f78")
const RAIL := Color("#424f4e")
const DUFF := preload("res://assets/environment/art_pine/pine-moss.jpg")
const WALKMAT := preload("res://assets/environment/art_marina/court-stone.jpg")
var cement_samples := PackedVector3Array()

static func attach(region:Node3D,mobile:bool) -> void:
	var work:=new()
	work.land=region
	region.add_child(work)
	work.begin("PineCreekThreshold",mobile)
	work.setup_mats()
	work.install_threshold()

func threshold_y(q:Vector2) -> float:
	var p:Vector3=land.at(q)
	var ramp:=smoothstep(180.25,185.25,q.x)
	var terrace:=smoothstep(278.,283.,q.y)*(1.-smoothstep(294.2,299.,q.y))
	return p.y+.142+ramp*terrace*.43

func point54(q:Vector2) -> Vector3:
	return Vector3(q.x,threshold_y(q),q.y)

func panel54(stream:SurfaceTool,q:Vector2,dx:float,dz:float,tone:Color) -> void:
	var a:=point54(q)
	var b:=point54(q+Vector2(dx,0))
	var c:=point54(q+Vector2(dx,dz))
	var d:=point54(q+Vector2(0,dz))
	put_quad(stream,a,b,c,d,Vector2(a.x,a.z)*.36,Vector2(b.x,b.z)*.36,
		Vector2(c.x,c.z)*.36,Vector2(d.x,d.z)*.36,tone)

func install_threshold() -> void:
	var original_lot := Transform3D.IDENTITY
	var original_dims := Vector2.ZERO
	for site: Dictionary in land.architecture_sites:
		var p:Vector3=site.position
		if Vector2(p.x,p.z).distance_to(Vector2(206.69,316.85))<.60:
			original_lot=Transform3D(Basis(Vector3.UP,float(site.yaw)),p)
			original_dims=Vector2(float(site.width)*.5,float(site.front))
			break
	var foot:=batch_stream()
	var parcels:=batch_stream()
	for z in range(258,332):
		for x in range(175,232):
			var q:=Vector2(x,z)
			var walk:=x>=176 and x<180
			var forest_house:=z>=282 and z<295 and x>=180 and x<193
			var shelter:=z>=297 and z<307 and x>=180 and x<191
			var local:=original_lot.affine_inverse()*Vector3(float(x)+.5,original_lot.origin.y,float(z)+.5)
			var residential:=z>=306 and z<330 and x>=197 and x<223
			if original_dims.x>.0 and absf(local.x)<original_dims.x+2.10 and absf(local.z)<original_dims.y+2.10:
				residential=true
			var connection:=z>=311 and z<316 and x>=180 and x<197
			if not (walk or forest_house or shelter or residential or connection):continue
			if land.is_road_lane(q+Vector2(.5,.5),.03):continue
			var shade:=float(posmod(x*7+z*13,12))*.009
			var tone:=YARD.darkened(shade)
			if walk:
				tone=Color("#bdb9ac").darkened(shade)
				if x==176 and z%4==0:tone=Color("#a39b85")
			elif shelter:
				tone=tone.lerp(Color("#ac9581"),.40)
			elif residential:
				tone=tone.lerp(Color("#888d85"),.30)
			panel54(foot if walk else parcels,q,1.0,1.0,tone)
	var mat:=finish_material(WALKMAT,Color("#eee9db"))
	node_mesh(foot,"Concrete sidewalk continuous along the county road",mat,true)
	node_mesh(parcels,"Connected forecourts and concrete around the retained houses",mat,true)

	station54()
	shelter54()
	dress_threshold54()
	forest_layers63()
	storm_garden54()
	for q:Vector2 in [
		Vector2(181.5,289),Vector2(191.75,288.7),Vector2(187,283.95),Vector2(187,294.15),
		Vector2(183.2,302),Vector2(189.15,302),Vector2(186.2,298.4),Vector2(186.2,305.6),
		Vector2(197.45,309.5),Vector2(197.45,321.3),Vector2(199.2,306.65),Vector2(213.6,328.80),
		Vector2(222.45,312.9),Vector2(222.45,322.9),
	]:
		cement_samples.append(point54(q))
	if original_dims.x>.0:
		for side in [-1,1]:
			for ratio in [-.63,.0,.63]:
				for axis in 2:
					var f:=float(side)
					var v:=Vector3(float(ratio)*original_dims.x,0,(original_dims.y+.88)*f) if axis==0 else Vector3((original_dims.x+.88)*f,0,float(ratio)*original_dims.y)
					var p:=original_lot*v
					cement_samples.append(point54(Vector2(p.x,p.z)))
	var trace_points:=PackedVector3Array()
	var people:=PackedVector2Array()
	for q:Vector2 in WALK54:
		trace_points.append(point54(q))
		people.append(q)
	land.walking_routes.append(people)
	set_meta("pine_footway",trace_points)
	set_meta("pine_cement",cement_samples)
	set_meta("station_ramp",PackedVector3Array([
		point54(Vector2(177.5,288.9)),point54(Vector2(180.5,288.9)),
		point54(Vector2(183.60,288.9)),point54(Vector2(183.60,292.9)),
		point54(Vector2(181.8,293.5)),point54(Vector2(177.5,294.2)),
	]))
	set_meta("forestry_installations",2)
	land.flush()
	finish()

func shape54(p:Vector3,d:Vector3,tone:Color,yaw:=0.) -> void:
	box(p,d,tone,yaw)
	solid(p,d,yaw)

func station54() -> void:
	var q:=Vector2(187.,289.)
	# Float the manufactured sill at the top of the ramp; the slab itself
	# meets the original terrain and the skirt hides any exposed space.
	var p:=point54(q)
	var t:=Transform3D(Basis(Vector3.UP,-PI*.5),p)
	var dim:=Vector2(8.7,5.55)
	shape54(t*Vector3(0,1.62,0),Vector3(dim.x,4.0,dim.y),Color("#a9ac8c"),-PI*.5)
	box(t*Vector3(0,.27,0),Vector3(dim.x+.18,.79,dim.y+.18),FIELD,-PI*.5)
	box(t*Vector3(-3.96,1.87,0),Vector3(.86,3.54,dim.y+.19),BARK,-PI*.5)
	for side in [-1,1]:
		var f:=float(side)
		var rot:=Basis(Vector3.UP,-PI*.5)*Basis(Vector3.RIGHT,f*.31)
		make_cell("ForestryRoof",bevel,t*Vector3(0,3.94,f*1.52),rot.scaled_local(Vector3(dim.x+.64,.20,3.50)),paint_batch(),true,150.,RAIL)
		for j in 6:
			var u:float=(float(j)-2.5)*1.34
			rail(t*Vector3(u,4.50,0),t*Vector3(u,3.36,f*3.25),.061,FIELD)
		for j in 4:
			box(t*Vector3(4.30*f,3.72+float(j)*.19,0),Vector3(.19,.24,dim.y-float(j)*1.12),BARK,-PI*.5)
	for u in [-2.57,2.38]:
		box(t*Vector3(float(u),2.02,2.84),Vector3(1.92,1.39,.14),BARK,-PI*.5)
		box(t*Vector3(float(u),2.03,2.932),Vector3(1.70,1.15,.064),Color("#577880"),-PI*.5)
		box(t*Vector3(float(u),2.03,2.98),Vector3(.086,1.18,.09),WOOD,-PI*.5)
		box(t*Vector3(float(u),1.27,2.91),Vector3(2.02,.13,.31),BARK,-PI*.5)
	box(t*Vector3(0,1.15,2.83),Vector3(1.43,2.3,.16),RAIL,-PI*.5)
	box(t*Vector3(.36,1.12,2.94),Vector3(.073,.14,.12),Color("#b8ac84"),-PI*.5)
	box(t*Vector3(0,3.16,2.88),Vector3(5.3,.49,.19),FIELD,-PI*.5)
	label("PRESIDIO FORESTALE",t*Vector3(0,3.16,3.01),.31,-PI*.5,Color("#f4dfb2"))
	for u in [-1.25,1.25]:
		box(t*Vector3(float(u),2.79,2.99),Vector3(.17,.18,.18),Color("#edc586"),-PI*.5)
	land.day_night_lamp_points.append(t*Vector3(0,3.03,3.02))

	for side in [-1,1]:
		var f:=float(side)
		var x:=f*4.415
		var lintel:float=1.90 if side==1 else 2.16
		var glazing:float=2.42 if side==1 else 1.94
		box(t*Vector3(x,lintel,0.),Vector3(.15,1.36,glazing),BARK,-PI*.5)
		box(t*Vector3(x+f*.08,lintel+.01,0.),Vector3(.07,1.13,glazing-.24),Color("#688e90"),-PI*.5)
		for z in [-.29,.29]:
			box(t*Vector3(x+f*.126,lintel+.01,float(z)),Vector3(.085,1.16,.11),BARK,-PI*.5)
		box(t*Vector3(x+f*.15,lintel-.72,0),Vector3(.43,.11,glazing+.11),BARK,-PI*.5)
		if side==-1:
			box(t*Vector3(x+f*.123,.48,1.07),Vector3(.28,.65,.56),FIELD,-PI*.5)
			for j in 4:
				box(t*Vector3(x+f*.28,.27+float(j)*.125,1.07),Vector3(.045,.047,.43),RAIL,-PI*.5)
			for z in [-1.77,1.80]:
				box(t*Vector3(x+f*.07,1.92,float(z)),Vector3(.16,3.52,.14),WOOD,-PI*.5)
		var rear_p:=t*Vector3(x,0,-2.62)
		rail(t*Vector3(x,3.54,-2.62),rear_p+Vector3.UP*.17,.12,FIELD)
		box(t*Vector3(x,3.53,-3.22),Vector3(.14,.16,1.32),FIELD,-PI*.5)
	for n in range(-4,5):
		box(t*Vector3(float(n)*.91,.56,-2.803),Vector3(.871,.61,.09),WOOD.lightened(float(posmod(n,3))*.055),-PI*.5)
	land.record("Presidio forestale",&"edificio",p)

func shelter54() -> void:
	var p:=point54(Vector2(186.2,302.))
	var t:=Transform3D(Basis(Vector3.UP,-PI*.5),p)
	var yaw:=-PI*.5
	for x in [-2.45,2.45]:
		for z in [-.93,.84]:
			shape54(t*Vector3(float(x),1.26,float(z)),Vector3(.15,2.56,.15),RAIL,yaw)
	box(t*Vector3(0,2.59,0),Vector3(5.36,.19,2.61),FIELD,yaw)
	box(t*Vector3(0,2.45,1.27),Vector3(5.33,.16,.12),BARK,yaw)
	for x in [-1.82,-.91,0.,.91,1.82]:
		box(t*Vector3(float(x),1.26,-.95),Vector3(.76,1.69,.105),Color("#8aa7a1"),yaw)
	for z in [-.56,-.39,-.22]:
		box(t*Vector3(-.25,.56,float(z)),Vector3(3.92,.13,.144),WOOD,yaw)
	for u in [-1.71,1.19]:
		shape54(t*Vector3(float(u),.28,-.45),Vector3(.16,.54,.52),RAIL,yaw)
	box(t*Vector3(1.91,1.47,-.54),Vector3(.70,.71,.12),Color("#e1cea2"),yaw)
	for y in [1.32,1.51,1.66]:
		box(t*Vector3(1.91,float(y),-.47),Vector3(.46,.036,.016),FIELD,yaw)
	label("FERMATA DEL PINO",t*Vector3(0,2.63,1.37),.25,yaw,Color("#f4dfb2"))
	land.day_night_lamp_points.append(t*Vector3(0,2.50,.79))
	land.record("Fermata del Pino",&"struttura",p)

func dress_threshold54() -> void:
	# Leave three different transitions along the roadside: a stop on the
	# paved block, an open approach to the ramp, and lower woodland edges.
	for row in [[Vector2(182.9,297.8),1.66],[Vector2(182.9,306.4),1.80],
			[Vector2(193.6,314.7),1.96],[Vector2(192.6,327.6),2.05]]:
		var p:Vector3=land.at(row[0])
		var w:float=row[1]
		box(p+Vector3.UP*.15,Vector3(w,.30,.83),Color("#8f8e80"))
		box(p+Vector3.UP*.313,Vector3(w-.12,.035,.68),Color("#7e6a51"))
		for j in 2:
			prop("flowering_low",p+Vector3((float(j)-.5)*w*.47,.318,0),Vector3(.70,.50,.53),float(j)*.43)
	for z in [261.,269.,277.,297.,307.,318.,328.]:
		var p:=point54(Vector2(179.70,float(z)))
		box(p+Vector3.UP*.35,Vector3(.15,.70,.16),BARK)
		box(p+Vector3.UP*.59,Vector3(.161,.091,.171),Color("#dca96a"),0.,false)
	for q in [Vector2(178.95,283.5),Vector2(178.95,299.1),Vector2(178.95,316.7),Vector2(178.95,326.3)]:
		var p:=point54(q)
		box(p+Vector3.UP*.012,Vector3(.48,.025,.66),RAIL,0.,false)
		for j in 4:
			box(p+Vector3(.0,.028,(float(j)-1.5)*.136),Vector3(.37,.012,.04),FIELD,0.,false)
	# Support the outboard grade with short walls rather than painting a
	# uniform lawn at the edge of the platform.
	for z in [282.0,294.94]:
		var center:=point54(Vector2(189.91,float(z)))
		box(center-Vector3.UP*.23,Vector3(5.9,.45,.11),Color("#847d6d"))
	var kiosk:=point54(Vector2(180.95,287.25))
	box(kiosk+Vector3.UP*.93,Vector3(.16,1.86,.19),BARK)
	box(kiosk+Vector3.UP*1.70,Vector3(.16,.65,1.41),FIELD)
	label("PINE CREEK",kiosk+Vector3(-.089,1.70,0),.23,-PI*.5)
	var route:=point54(Vector2(179.55,263.55))
	box(route+Vector3.UP*.84,Vector3(.16,1.69,.17),BARK)
	box(route+Vector3.UP*1.53,Vector3(.13,.41,1.43),FIELD)
	label("BOSCO",route+Vector3(-.078,1.53,0),.23,-PI*.5)

# Larger trunks carry their crowns; no freestanding tier meshes.
# Plant the forest fringe outside the named sidewalk and visitor forecourts.
func forest_layers63() -> void:
	var grove: Array = [
		[Vector2(183.5,268.7),7.4,4.2,0], [Vector2(189.8,272.0),9.1,4.9,2],
		[Vector2(193.9,275.6),6.6,3.72,0], [Vector2(196.2,263.8),8.6,5.1,0],
		[Vector2(202.4,267.5),7.35,4.3,1], [Vector2(205.8,277.1),10.1,4.7,0],
		[Vector2(214.4,273.7),8.3,4.65,2], [Vector2(216.8,284.0),9.0,4.95,0],
		[Vector2(197.3,284.7),8.9,4.7,0], [Vector2(204.7,289.6),6.3,3.8,2],
		[Vector2(194.35,294.9),4.55,2.75,1], [Vector2(211.4,296.7),10.35,5.2,0],
		[Vector2(222.4,296.1),7.65,3.89,0], [Vector2(229.2,285.7),7.1,4.2,2],
		[Vector2(225.95,318.7),7.9,4.30,0], [Vector2(188.0,321.55),5.8,3.41,0],
		[Vector2(184.3,328.5),4.7,3.03,1], [Vector2(193.85,325.2),6.7,3.85,2],
	]
	var floor_cover:=batch_stream()
	var plotted: Array[Vector2]=[]
	var moss_vertices:=0
	var understory_count:=0
	for i in grove.size():
		var row:Array=grove[i]
		var q:Vector2=row[0]
		if not forest_surface63(q,.72): continue
		var h:float=row[1]
		var w:float=row[2]
		var key:String=["pine_01","pine_03","birch_04"][int(row[3])]
		var p:Vector3=land.at(q)
		prop(key,p-Vector3.UP*.14,Vector3(w,h,w*.88),i*1.84,true,195.0)
		plotted.append(q)
		for j in 4:
			var a:=float(j)*TAU*.25+i*.51+.27
			var delta:=Vector2.from_angle(a)*(.58+.19*float(posmod(i+j,4)))
			if not forest_surface63(q+delta,.11): continue
			var end:Vector3=land.at(q+delta)
			rail(p+Vector3.UP*.22,end+Vector3.UP*.018,.094+float(j%3)*.022,BARK.darkened(.19))
		for j in 13:
			var delta:=Vector2.from_angle(float(j)*2.399+i*1.87)*(.67+.64*sqrt(float(j+1)))
			var plant:=q+delta
			if not forest_surface63(plant,.48): continue
			var ground_p:Vector3=land.at(plant)
			var form:String=["evergreen_hedge","ground_bright","shore_leaf","ground_body","evergreen_hedge","flowers_wild"][posmod(i*3+j,6)]
			var w0:=.47+.132*float(posmod(i+j*7,6))
			prop(form,ground_p-Vector3.UP*.07,Vector3(w0,w0*.55,w0*.88),i*1.18+j*.8)
			understory_count+=1
		moss_vertices+=root_mat63(floor_cover,q,i)
	var duff:=MeshInstance3D.new()
	duff.name="Irregular soft-edged moss and woodland litter"
	duff.mesh=floor_cover.commit()
	var litter:=finish_material(DUFF,Color("#b7b5a0"))
	litter.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	litter.alpha_scissor_threshold=.31
	duff.material_override=litter
	duff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(duff)
	var rocks: Array[Vector2]=[]
	for row in [[Vector2(182.45,270.6),1.13],[Vector2(186.25,272.17),1.46],
			[Vector2(190.05,268.1),1.58],[Vector2(184.7,276.45),.81],
			[Vector2(193.25,277.3),1.73],[Vector2(202.1,275.4),1.21],
			[Vector2(199.7,291.5),1.42],[Vector2(189.3,322.9),.71],
			[Vector2(185.85,329.1),1.18],[Vector2(228.05,318.4),1.47]]:
		var q:Vector2=row[0]
		var w:float=row[1]
		if not forest_surface63(q,w*.57): continue
		var p:Vector3=land.at(q)
		var n:=rocks.size()
		prop("rough_boulder" if n%3==0 else "split_rock",p-Vector3.UP*.16,Vector3(w*1.23,w*.77,w),n*2.48,true)
		for j in 4:
			var d:=Vector2.from_angle(float(j)*1.57+n*.6)*(w*.58+.19)
			if not forest_surface63(q+d,.32): continue
			prop("ground_body" if j%2==0 else "ground_bright",land.at(q+d)-Vector3.UP*.04,Vector3(.54,.31,.49),n+j)
		rocks.append(q)
	set_meta("forest_crowns63",plotted)
	set_meta("forest_rocks63",rocks)
	set_meta("forest_duff63",moss_vertices)
	set_meta("forest_understory63",understory_count)

func root_mat63(stream:SurfaceTool,q:Vector2,seed:int) -> int:
	var outer:=PackedVector2Array()
	var inner:=PackedVector2Array()
	for i in 17:
		var a:=float(i)*TAU/17.+seed*.35
		var d:=Vector2.from_angle(a)*(2.35+.62*sin(float(i)*2.23+seed)+.34*sin(i*3.77))
		d.y*=.82
		while d.length()>.62 and not forest_surface63(q+d,.17):
			d*=.77
		outer.append(q+d)
		inner.append(q+d*.61)
	var tone:=Color("#849176").lerp(Color("#a7a285"),float(posmod(seed,7))*.095)
	for i in 17:
		var j:=(i+1)%17
		for item in [[q,1.0],[inner[i],.78],[inner[j],.80],[inner[i],.78],[outer[i],.0],
				[outer[j],.0],[inner[i],.78],[outer[j],.0],[inner[j],.80]]:
			var p:Vector2=item[0]
			stream.set_uv(p*.38)
			stream.set_normal(Vector3.UP)
			stream.set_color(Color(tone,float(item[1])))
			stream.add_vertex(land.at(p)+Vector3.UP*.038)
	return 153

func forest_surface63(q:Vector2,margin:float) -> bool:
	if q.x<180.9+margin or land.is_road_lane(q,margin+.24):
		return false
	# Preserve the hardscape and crossings that serve the retained houses.
	if q.x<193.5+margin and q.y>281.1-margin and q.y<295.7+margin: return false
	if q.x<192.0+margin and q.y>296.0-margin and q.y<307.7+margin: return false
	if q.x>196.0-margin and q.x<224.4+margin and q.y>305.3-margin: return false
	if q.x>190.65-margin and q.x<203.4+margin and q.y>295.25-margin and q.y<311.25+margin: return false
	if q.y>310.4-margin and q.y<316.6+margin and q.x<198.3+margin: return false
	for route:PackedVector2Array in land.walking_routes:
		for i in range(1,route.size()):
			if q.distance_squared_to(Geometry2D.get_closest_point_to_segment(q,route[i-1],route[i]))<pow(margin+1.55,2):
				return false
	for site: Dictionary in land.architecture_sites:
		var p:Vector3=site.position
		if absf(p.x-q.x)>24.+margin or absf(p.z-q.y)>24.+margin: continue
		var t:=Transform3D(Basis(Vector3.UP,float(site.yaw)),p)
		var pt:=t.affine_inverse()*Vector3(q.x,p.y,q.y)
		if absf(pt.x)<float(site.width)*.5+margin+1.65 and absf(pt.z)<float(site.front)*.5+margin+1.65:
			return false
	return land.ground(q)>.02

# Low engineered rain garden between the shelter and existing houses:
# ground gets its own texture and elevation, not a featureless lawn wedge.
func storm_garden54() -> void:
	var dry:=batch_stream()
	for z in range(296,313):
		for x in range(191,203):
			var q:=Vector2(x,z)
			var m:=q+Vector2(.5,.5)
			if ((m-Vector2(196.,304.4))/Vector2(5.5,8.35)).length_squared()>1.:continue
			if z>=306 and x>=197:continue
			if z>=311 and x<=196:continue
			var a:Vector3=land.at(q)+Vector3.UP*.044
			var b:Vector3=land.at(q+Vector2.RIGHT)+Vector3.UP*.046
			var c:Vector3=land.at(q+Vector2.ONE)+Vector3.UP*.047
			var d:Vector3=land.at(q+Vector2.DOWN)+Vector3.UP*.043
			var tint:=Color("#8c846b").lerp(Color("#b3a282"),.084*float(posmod(x*9+z*13,9)))
			put_quad(dry,a,b,c,d,q*.43,(q+Vector2.RIGHT)*.43,(q+Vector2.ONE)*.43,(q+Vector2.DOWN)*.43,tint)
	node_mesh(dry,"Dry gravel rain garden",finish_material(WALKMAT,Color("#ddd2af")))
	var route:=[
		Vector2(193.2,297.3),Vector2(198.4,298.0),Vector2(200.9,301.25),
		Vector2(201.25,304.2),Vector2(196.45,306.2),Vector2(196.55,309.7),
		Vector2(193.68,310.5),Vector2(192.2,307.4),Vector2(191.4,304.35),
		Vector2(191.8,301.25),
	]
	for i in route.size():
		var a:Vector3=land.at(route[i])
		var b:Vector3=land.at(route[(i+1)%route.size()])
		var n:=ceili(a.distance_to(b)/.59)
		for j in n:
			var p:=a.lerp(b,(float(j)+.5)/float(n))
			box(p+Vector3.UP*.10,Vector3(.48,.24+float(j%3)*.033,.32),Color("#818577").lightened(float(j%4)*.042),atan2(a.x-b.x,a.z-b.z)+PI*.5)
	for q:Vector2 in [Vector2(194.2,300.6),Vector2(196.6,303.5),Vector2(198.7,301.4),Vector2(194.7,306.3),Vector2(193.2,304.9)]:
		var p:Vector3=land.at(q)
		for j in 3:
			var u:=float(j)-1.
			prop("evergreen_hedge",p+Vector3(u*.48,.042,u*.31),Vector3(.73,.41,.69),u*.64)
		for j in 3:
			var y:=.52+float(j)*.06
			var a:=p+Vector3(.21*float(j),.046,-.42)
			var b:=a+Vector3(-.12+.10*float(j),y,-.092)
			rail(a,b,.045,Color("#657954"))
			box(b,Vector3(.093,.14,.088),Color("#857058"),q.x)
	for q:Vector2 in [Vector2(192.,300.9),Vector2(200.,303.1)]:
		var p:Vector3=land.at(q)
		var fill:=Color("#8b8b7b")
		box(p+Vector3.UP*.125,Vector3(.77,.25,.59),fill,q.x)
		box(p+Vector3(.20,.39,.09),Vector3(.52,.28,.41),fill.lightened(.11),q.y)
