extends "res://scripts/graphics/district_atelier.gd"
## Two distinct everyday streets, with places the player can actually go into.
## No automatic placement, building swaps or moving the original road network.
const PINE_SITE := Rect2(16.6,6.6,14.4,15.2)
const HOOD_COURT := Vector3(31.3,.069,-46.5)
const HOOD_WORK := Vector3(31.7,.066,-79.75)
const PINE_HOUSE := Vector3(24.1,.048,12.30)
const BRICK := Color("#9b6653")
const OXIDE := Color("#733f3b")
const TILES := Color("#af9b80")
const SHADE := Color("#52646c")
const GLASS_WARM := Color("#809994")
const SILL := Color("#c2b4a1")
const TAR := Color("#626268")
const ROOF := Color("#414a4d")
const CEDAR := Color("#816956")
const PINETAR := Color("#5d6655")
const PLASTER := Color("#bbb299")
const LIME := Color("#d7c6a9")

static func pine(town: Node3D,mobile: bool) -> void:
	var model := new()
	town.add_child(model)
	model.begin("CountyPine_District_Atelier",mobile)
	model.ranger_house(town)
	model.finish()

static func hood(town: Node3D,mobile: bool) -> void:
	var model := new()
	town.district.add_child(model)
	model.begin("CountyHood_District_Atelier",mobile)
	model.open_edge(town.district)
	model.hood_market(town)
	model.hood_repair(town)
	model.finish()

func open_edge(district: Node3D) -> void:
	# The original standalone Hood wound up inside a 116m invisible wall.
	# In the unified map replace just its east side with three sections and
	# two named, visible pedestrian openings. Preserve all unrelated shapes.
	var removed := 0
	var street := district.get_node("Street")
	for child: Node in street.find_children("*","CollisionShape3D",true,false):
		var collider := child as CollisionShape3D
		if not collider.shape is ConcavePolygonShape3D:
			continue
		var frame := district.global_transform.affine_inverse()*collider.global_transform
		var original: PackedVector3Array=collider.shape.get_faces()
		var result := PackedVector3Array()
		for i_triangle in range(0,original.size(),3):
			var a := frame*original[i_triangle]
			var b := frame*original[i_triangle+1]
			var c := frame*original[i_triangle+2]
			var wall := minf(a.x,minf(b.x,c.x))>25.42 and maxf(a.x,maxf(b.x,c.x))<26.20
			if wall and maxf(a.y,maxf(b.y,c.y))>4.44 and maxf(a.z,maxf(b.z,c.z))-minf(a.z,minf(b.z,c.z))>100.0:
				removed+=1
				continue
			# End cap and base of the exact 116 m cuboid.
			if wall and (maxf(a.z,maxf(b.z,c.z))-minf(a.z,minf(b.z,c.z))>100.0
					or ((a.z>-.46 and a.z<-.34 or a.z>-116.48 and a.z<-116.31) and absf(a.z-b.z)<.02 and absf(a.z-c.z)<.02)):
				removed+=1
				continue
			for i in 3:
				result.append(original[i_triangle+i])
		if result.size()!=original.size():
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision=collider.shape.backface_collision
			shape.set_faces(result)
			collider.shape=shape
	if removed>0:
		for span in [Vector2(-116.4,-82.22),Vector2(-77.21,-49.07),Vector2(-44.1,-.40)]:
			var z: float=(span.x+span.y)*.5
			solid(Vector3(25.8,2.30,z),Vector3(.60,4.6,span.y-span.x))
	else:
		push_warning("County Places: previous east boundary not found on Hood Street")
	trim_old_brick(district)
	set_meta("removed_county_boundary_faces",removed)
	set_meta("visible_county_gates",2 if removed>0 else 0)

func trim_old_brick(district: Node3D) -> void:
	# A solid drawn wall covered the new market gate, even though its old
	# collision was on another node. Keep the two stubs, no phantom door.
	for node: Node in district.get_node("AlleyAndEdges").find_children("*","MeshInstance3D",true,false):
		var piece_mesh := node as MeshInstance3D
		if not piece_mesh.mesh is ArrayMesh:
			continue
		var old := piece_mesh.mesh as ArrayMesh
		var replacement := ArrayMesh.new()
		var changed := false
		var frame := district.global_transform.affine_inverse()*piece_mesh.global_transform
		for surf in old.get_surface_count():
			var data := old.surface_get_arrays(surf)
			var vertices: PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array=data[Mesh.ARRAY_INDEX]
			var keep := PackedInt32Array()
			for i in range(0,indices.size(),3):
				var alley_wall := true
				var perimeter_band := true
				var old_tree := true
				for j in 3:
					var v := frame*vertices[indices[i+j]]
					var lockup_span := v.z>=-90.93 and v.z<=-68.89
					var market_span := v.z>=-59.31 and v.z<=-36.82
					alley_wall=alley_wall and v.x>=23.20 and v.x<=24.20 and v.y>=-.04 and v.y<=2.88 and v.z>=-49.54 and v.z<=-40.27
					perimeter_band=perimeter_band and v.x>=25.70 and v.x<=27.41 and v.y>=-.06 and v.y<=3.10 and (lockup_span or market_span)
					old_tree=old_tree and v.x>=27.41 and v.x<36.30 and v.y>-.11 and (
						v.z>=-57.60 and v.z<=-38.90 or v.z>=-89.20 and v.z<=-70.6)
				var remove := alley_wall or perimeter_band or old_tree
				if remove:
					changed=true
				else:
					for j in 3:
						keep.append(indices[i+j])
			if keep.is_empty():
				continue
			data[Mesh.ARRAY_INDEX]=keep
			replacement.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			replacement.surface_set_material(replacement.get_surface_count()-1,old.surface_get_material(surf))
		if changed:
			piece_mesh.mesh=replacement
	for z in [-49.8,-43.1]:
		var origin := Vector3(23.7,.0,z)
		box(origin+Vector3.UP*.70,Vector3(.58,1.40,1.55),BRICK)
		box(origin+Vector3.UP*1.41,Vector3(.72,.15,1.63),SILL)
		solid(origin+Vector3.UP*.70,Vector3(.58,1.40,1.55))

	for span in [Vector2(-59.24,-49.07),Vector2(-44.1,-36.86),
			Vector2(-90.84,-82.22),Vector2(-77.21,-68.97)]:
		var mid: float=(span.x+span.y)*.5
		var length: float=span.y-span.x
		box(Vector3(26.55,.91,mid),Vector3(1.43,1.82,length),Color("#8d826f"))
		box(Vector3(26.55,1.83,mid),Vector3(1.59,.18,length+.04),SILL)
		for j in ceili(length/1.76):
			var z: float=span.x+minf(length-.33,(j+.46)*1.76)
			box(Vector3(25.805,.52,z),Vector3(.09,.87,.13),BRICK)
	for entrance in [-46.58,-79.75]:
		for side in [-1,1]:
			var z: float=entrance+side*2.39
			box(Vector3(26.15,1.10,z),Vector3(.68,2.2,.60),BRICK)
			box(Vector3(26.15,2.24,z),Vector3(.77,.15,.69),SILL)

func point(t: Transform3D,x: float,y: float,z: float) -> Vector3:
	return t*Vector3(x,y,z)

func block(t: Transform3D,pos: Vector3,dims: Vector3,color: Color,collidable := false) -> void:
	var yaw := t.basis.get_euler().y
	box(t*pos,dims,color,yaw)
	if collidable:
		solid(t*pos,dims,yaw)

func ground_tile(t: Transform3D,pos: Vector3,dims: Vector2,color: Color) -> void:
	plate("Dressed floor",t*pos,dims,color,t.basis.get_euler().y)

func paint_label(t: Transform3D,title: String,p: Vector3,scale_size: float,color := WHITE) -> void:
	label(title,t*p,scale_size,t.basis.get_euler().y,color)

func walking_link(route: Array[Vector3],width: float,base: Color,line: Color) -> void:
	for i in range(1,route.size()):
		var a := route[i-1]
		var b := route[i]
		var direction := b-a
		var forward := direction.normalized()
		var lateral := forward.cross(Vector3.UP)
		var yaw := atan2(direction.x,direction.z)
		var run := direction.length()
		var laps := maxi(1,roundi(run/.63))
		for p in laps:
			var frac := (p+.5)/laps
			var center := a.lerp(b,frac)
			plate("County cut stone",center,Vector2(width,run/laps+.075),base.lightened(float((p*13+i)%5)*.021),yaw)
			for side in [-1,1]:
				plate("County path edge",center+lateral*side*(width*.5-.072)+Vector3.UP*.009,Vector2(.115,run/laps+.055),line,yaw)
		if i<route.size()-1:
			plate("Path transition",b+Vector3.UP*.003,Vector2(width*.66,width*.66),base,yaw)
		new_traversable.append([a+Vector3.UP*.20,b+Vector3.UP*.20])

func opening(t: Transform3D,left: float,right: float,width: float,front: float,height: float,mat: Color,base: Color) -> void:
	var door := (left+right)*.5
	var clear := width*.5
	var left_width := door-clear-left
	var right_width := right-door-clear
	if left_width>.04:
		block(t,Vector3(left+left_width*.5,height*.5,front),Vector3(left_width,height,.22),mat,true)
	if right_width>.04:
		block(t,Vector3(right-right_width*.5,height*.5,front),Vector3(right_width,height,.22),mat,true)
	var y := 2.44
	block(t,Vector3(door,(height+y)*.5,front),Vector3(width,height-y,.22),mat,true)
	block(t,Vector3(door,y,front+.037),Vector3(width+.31,.16,.29),base)
	for side in [-1,1]:
		block(t,Vector3(door+(clear+.057)*side,1.23,front+.034),Vector3(.096,2.45,.29),base)
	ground_tile(t,Vector3(door,.067,front),Vector2(width+.098,.56),base)

func glazewall(t: Transform3D,center: float,front: float,width: float,top: float,color: Color,dark_trims: Color) -> void:
	block(t,Vector3(center,.58,front),Vector3(width,1.16,.19),color,true)
	block(t,Vector3(center,top-.25,front),Vector3(width,.50,.19),color,true)
	for side in [-1,1]:
		block(t,Vector3(center+side*(width*.5-.11),1.81,front),Vector3(.22,1.34,.19),color,true)
	var breadth := width-.44
	var light := top-1.67
	block(t,Vector3(center,1.17+light*.50,front+.013),Vector3(breadth,light,.094),GLASS_WARM,true)
	for x in [-.5,0,.5]:
		block(t,Vector3(center+x*breadth,1.17+light*.50,front+.093),Vector3(.072,light+.16,.088),dark_trims)
	block(t,Vector3(center,1.16,front+.11),Vector3(breadth+.2,.10,.26),SILL)

func silo_roof(t: Transform3D,width: float,depth: float,y: float,roof_color: Color) -> void:
	var across := t.basis.x
	for side in [-1,1]:
		var inner := t*Vector3(0,y+.87,0)
		var lower := t*Vector3(side*(width*.5+.25),y+.015,0)
		var incline := inner.direction_to(lower)
		var normal := t.basis.z.cross(incline)
		if normal.y<0:
			incline=-incline
			normal=-normal
		var pitch := Basis(incline,normal,t.basis.z)
		var dims := Vector3(inner.distance_to(lower)+.14,.20,depth+.72)
		make_cell("Taller roof",bevel,(inner+lower)*.5,pitch.scaled_local(dims),paint_batch(),true,150.0,roof_color)
		rail(lower-t.basis.z*(depth*.5+.40),lower+t.basis.z*(depth*.5+.40),.105,OXIDE)
		for f in [0.20,.49,.79]:
			var line := inner.lerp(lower,f)+Vector3.UP*.096
			rail(line-t.basis.z*(depth*.5+.32),line+t.basis.z*(depth*.5+.32),.072,roof_color.lightened(.18))
	block(t,Vector3(0,y+.86,0),Vector3(.30,.20,depth+.75),roof_color.lightened(.14))
	# Closed end fascia up to the two sloped sheets.
	for z in [-depth*.5,depth*.5]:
		for i in 12:
			var x := (i-5.50)*width/12.0
			var rise := .84*(1.0-absf(x)/(width*.5+.17))
			block(t,Vector3(x,y+rise*.49,z),Vector3(width/12.0+.004,maxf(.05,rise),.18),roof_color.lightened(.15))

func hood_market(town: Node3D) -> void:
	var t := Transform3D(Basis(Vector3.UP,-PI*.5),HOOD_COURT)
	var size := Vector2(18.4,8.05)
	for i in 24:
		for j in 10:
			var x := (i-11.5)*.765
			var z := (j-4.50)*.80
			var tone := TILES.lerp(Color("#837c72"),.14+float((i*71+j*27)%7)*.069)
			ground_tile(t,Vector3(x,.043,z),Vector2(.747,.782),tone)
	var far := 3.92
	for col in [-8.65,-4.32,4.32,8.65]:
		for z in [-3.88,3.8]:
			block(t,Vector3(col,1.78,z),Vector3(.186,3.56,.183),OXIDE,true)
			block(t,Vector3(col,.42,z),Vector3(.285,.82,.285),SILL)
	for end in [-1,1]:
		var x: float = end*8.98
		block(t,Vector3(x,1.05,-1.45),Vector3(.185,2.10,4.54),BRICK,true)
		block(t,Vector3(x,2.13,-1.45),Vector3(.256,.139,4.61),SILL)
		for z in [-3.37,-2.53,-1.69,-.85,.0]:
			block(t,Vector3(x+.006,2.68,z),Vector3(.12,.98,.11),OXIDE,true)
		block(t,Vector3(x,3.22,-1.48),Vector3(.174,.131,4.45),OXIDE)
		block(t,Vector3(x,1.13,2.48),Vector3(.183,2.26,1.92),BRICK,true)
	for bay in [-6.65,-3.22,3.22,6.65]:
		glazewall(t,bay,-3.93,3.02,3.48,BRICK,SHADE)
	block(t,Vector3(0,1.75,-3.93),Vector3(3.43,3.50,.19),PLASTER,true)
	silo_roof(t,size.x,size.y,3.67,Color("#646c69"))
	for z in [-3.45,-1.15,1.15,3.45]:
		block(t,Vector3(0,3.61,z),Vector3(size.x,.21,.19),OXIDE)
		for x in [-7.65,-4.43,-1.22,1.22,4.43,7.65]:
			var brace_end := t*Vector3(x,3.59,z)
			var brace_top := t*Vector3(x*.76,4.15-absf(x)*.038,z)
			rail(brace_end,brace_top,.108,SHADE)
	for x in [-3.35,3.35]:
		block(t,Vector3(x,3.405,0),Vector3(.061,.34,.06),SHADE)
		block(t,Vector3(x,3.195,0),Vector3(.68,.104,.41),OXIDE)
		block(t,Vector3(x,3.145,0),Vector3(.58,.051,.34),LIME)
	for x in [-6.41,-3.40,3.40,6.41]:
		var accent := Color("#566f64") if x>0 else Color("#876a58")
		block(t,Vector3(x,.48,-2.11),Vector3(2.42,.95,.85),CEDAR,true)
		block(t,Vector3(x,.99,-2.11),Vector3(2.53,.152,1.04),accent)
		for j in 4:
			var offset := (j-1.5)*.52
			block(t,Vector3(x+offset,1.11,-2.24),Vector3(.42,.14,.56),CEDAR.lightened(.08))
			for k in 2:
				barrel(t*Vector3(x+offset,1.22,-2.34+k*.23),Vector3(.12,.09,.13),
					[Color("#ab7453"),Color("#bd9554"),Color("#758553")][(j+k)%3],false)
		block(t,Vector3(x,1.65,-3.34),Vector3(2.42,.139,.50),SILL)
	for x in [-6.2,-4.7,4.7,6.2]:
		block(t,Vector3(x,.47,1.38),Vector3(.77,.94,.71),SHADE,true)
		block(t,Vector3(x,.98,1.38),Vector3(1.02,.105,.90),SILL)
	for i in [-1,1]:
		rail(t*Vector3(i*5.87,3.74,far),t*Vector3(i*5.87,3.30,far+1.70),.09,OXIDE)
		block(t,Vector3(i*5.80,3.22,far+.91),Vector3(5.06,.153,2.01),Color("#8e7768"))
	var sign := t*Vector3(0,3.33,far+.21)
	plate("Threshold",t*Vector3(0,.049,4.48),Vector2(7.5,1.27),SILL,t.basis.get_euler().y)
	block(t,Vector3(0,3.30,far+.10),Vector3(6.51,.59,.22),SHADE)
	label("MERCATO COPERTO DEL PONTE",sign,.30,t.basis.get_euler().y,WHITE)
	var pass1:=t*Vector3(.15,.095,6.85)
	var pass2:=t*Vector3(.15,.095,3.76)
	var pass3:=t*Vector3(.15,.095,-2.61)
	walking_link([pass1,pass2],2.65,SILL,OXIDE)
	new_traversable.append([pass2+Vector3.UP*.24,pass3+Vector3.UP*.24])
	people_route(24,"Mercato del Ponte",t*Vector3(-4.6,.02,.10),t*Vector3(4.6,.02,.10),.69,[0,1,2],[4,6,9,17,18],5)
	town.day_night_lamp_points.append(town.to_local(to_global(t*Vector3(0,3.40,0))))
	authored["Mercato del Ponte percorribile"]=1

func hood_repair(town: Node3D) -> void:
	var t := Transform3D(Basis(Vector3.UP,-PI*.5),HOOD_WORK)
	var paint := Color("#b99877")
	var bay := 4.1
	for r in 12:
		for col in 10:
			var q := Vector3((r-5.5)*.96,.034,(col-4.5)*.84)
			ground_tile(t,q,Vector2(.947,.824),TAR.lightened(float((r*17+col*13)%5)*.027))
	opening(t,-5.80,5.80,3.40,bay,3.48,paint,OXIDE)
	for x in [-5.79,5.79]:
		block(t,Vector3(x,1.68,0),Vector3(.21,3.36,8.17),paint,true)
	block(t,Vector3(0,1.67,-4.05),Vector3(11.62,3.34,.21),paint,true)
	block(t,Vector3(0,3.52,0),Vector3(11.92,.26,8.65),ROOF)
	for i in [-1,0,1]:
		var x: float = i*3.3
		block(t,Vector3(x,3.87,-.57),Vector3(2.34,.52,3.65),SHADE)
		block(t,Vector3(x,4.15,-.57),Vector3(2.55,.13,3.79),ROOF)
		block(t,Vector3(x,3.92,1.28),Vector3(2.18,.28,.09),GLASS_WARM)
	for x in [-4.61,4.61]:
		block(t,Vector3(x,.9,-2.86),Vector3(1.58,1.80,.71),OXIDE,true)
		block(t,Vector3(x,.88,-2.47),Vector3(1.42,.14,.07),SHADE)
		block(t,Vector3(x,.45,1.35),Vector3(1.14,.90,.70),CEDAR,true)
		block(t,Vector3(x,.96,1.35),Vector3(1.22,.13,.78),SILL)
	for i in 8:
		block(t,Vector3(0,2.68+i*.105,bay+.02),Vector3(3.36,.097,.094),SHADE)
	block(t,Vector3(0,3.33,bay+.15),Vector3(4.42,.42,.13),OXIDE)
	paint_label(t,"OFFICINA DI QUARTIERE",Vector3(0,3.33,bay+.225),.27)
	walking_link([t*Vector3(0,.084,7.48),t*Vector3(0,.084,4.31)],2.58,SILL,OXIDE)
	new_traversable.append([t*Vector3(0,.23,4.31),t*Vector3(0,.23,-2.90)])
	town.day_night_lamp_points.append(town.to_local(to_global(t*Vector3(0,3.32,1.1))))
	authored["Officina del quartiere percorribile"]=1

func ranger_house(town: Node3D) -> void:
	var t := Transform3D(Basis(Vector3.UP,.055),PINE_HOUSE)
	var width := 10.80
	var depth := 7.72
	var side := width*.50
	var front := depth*.50
	var height := 3.14
	for x in 14:
		for z in 12:
			ground_tile(t,Vector3((x-6.5)*.77,.048,(z-5.5)*.635),Vector2(.756,.622),CEDAR.lightened(float((x*3+z*13)%9)*.026))
	for sign_value in [-1,1]:
		var wing := Transform3D(t.basis*Basis(Vector3.UP,PI*.5*float(sign_value)),t*Vector3(side*sign_value,0,0))
		glazewall(wing,0,0,depth,height,PLASTER,PINETAR)
	var rear := Transform3D(t.basis*Basis(Vector3.UP,PI),t*Vector3(0,0,-front))
	opening(rear,-side,side,2.84,0,height,PLASTER,CEDAR)
	opening(t,-side,side,2.84,front,height,PLASTER,CEDAR)
	for i in range(1,8):
		var y := float(i)*.27+.29
		for x in [-3.61,3.61]:
			block(t,Vector3(x,y,front+.121),Vector3(3.29,.21,.062),CEDAR.lightened(float(i%3)*.035))
			block(rear,Vector3(x,y,.121),Vector3(3.29,.21,.062),CEDAR.lightened(float(i%3)*.035))
	silo_roof(t,width,depth,height,PINETAR)
	for x in [-4.68,4.68]:
		block(t,Vector3(x,1.36,front+1.42),Vector3(.18,2.72,.18),CEDAR,true)
		block(t,Vector3(x,.18,front+1.42),Vector3(.24,.36,.25),STONE)
		rail(t*Vector3(x,2.71,front+1.41),t*Vector3(x*.85,3.11,front+.40),.153,CEDAR)
	block(t,Vector3(0,2.84,front+.99),Vector3(10.27,.20,2.08),PINETAR)
	ground_tile(t,Vector3(0,.056,front+1.03),Vector2(width-.52,2.01),SILL)
	for x in [-4.10,4.10]:
		block(t,Vector3(x,.49,-.40),Vector3(1.89,.96,2.10),CEDAR,true)
		block(t,Vector3(x,1.02,-.40),Vector3(1.99,.11,2.19),SILL)
		for i in 4:
			block(t,Vector3(x,.40+i*.15,-1.52),Vector3(1.78,.071,.11),CEDAR.darkened(.11))
	for x in [-3.2,3.2]:
		block(t,Vector3(x,1.30,-3.38),Vector3(.89,2.60,.55),CEDAR,true)
		for j in 5:
			block(t,Vector3(x,.36+j*.39,-3.021),Vector3(.71,.063,.20),SILL)
	block(t,Vector3(0,2.60,front+1.03),Vector3(6.75,.34,.12),PINETAR)
	paint_label(t,"PINE CREEK  /  CASA DEL PARCO",Vector3(0,2.60,front+1.11),.245)
	var notice := t*Vector3(-3.77,1.17,front+1.00)
	box(notice,Vector3(.65,1.22,.19),CEDAR,t.basis.get_euler().y)
	box(notice+t.basis*Vector3(0,.01,.101),Vector3(.54,.91,.029),PINETAR,t.basis.get_euler().y)
	paint_label(t,"SENTIERI",Vector3(-3.77,1.51,front+1.126),.137)
	for j in 4:
		block(t,Vector3(-3.77,1.33-j*.127,front+1.127),Vector3(.43-.032*j,.027,.014),LIME)
	# A ranger building needs maps and hooks more than decorative crates.
	block(t,Vector3(-4.64,1.59,2.34),Vector3(1.16,.83,.088),PINETAR)
	paint_label(t,"ANELLO DEL PINO",Vector3(-4.64,1.88,2.409),.121)
	for i in 6:
		block(t,Vector3(-4.64,1.74-i*.088,2.393),Vector3(.91,.029,.016),LIME.lightened(float(i%4)*.042))
	for side_offset in [-1,1]:
		var desk := Vector3(3.88+float(side_offset)*.29,1.13,-.39)
		block(t,desk,Vector3(.43,.11,.29),Color("#a9a495"))
		block(t,desk+Vector3.UP*.076,Vector3(.38,.051,.28),Color("#847857"))
	var a:=t*Vector3(0,.08,front+2.01)
	var b:=t*Vector3(0,.08,-front-.41)
	var c:=Vector3(24.7,.114,23.90)
	var d:=Vector3(24.04,.110,20.36)
	var e:=Vector3(25.0,.078,-5.72)
	walking_link([a,d,c],2.30,Color("#b09d7c"),CEDAR)
	walking_link([b,Vector3(24.33,.096,2.1),e],2.22,Color("#ad9b7f"),CEDAR)
	new_traversable.append([a+Vector3.UP*.24,b+Vector3.UP*.24])
	people_route(21,"Casa del Parco",t*Vector3(0,.04,-2.0),t*Vector3(0,.04,2.4),.84,[0,1,2],[2,9,11,12,13],3)
	town.day_night_lamp_points.append(t*Vector3(0,2.92,-.28))
	authored["Casa del Parco attraversabile"]=1
