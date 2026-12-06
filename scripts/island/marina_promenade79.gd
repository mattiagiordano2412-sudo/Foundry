extends "res://scripts/island/marina_transition77.gd"
## District-scale bay edge: connected hotel, ateliers, civic facilities and
## shaded bar terraces held back from the shore and tied to the old public ways.
const WEST79 := Rect2(945,1077,467,248)
const COURTS79 := [
	[Vector2(1056,1146),Vector2(32.,17.),.2,9,0,"BAGNI OCEANO",Color("#dec2aa")],
	[Vector2(1088,1205),Vector2(36.,20.),.1,13,1,"HOTEL GIARDINO",Color("#cba78e")],
	[Vector2(1127,1225),Vector2(29.,16.),.1,7,2,"MERCATO DELLE PALME",Color("#9dbdb0")],
	[Vector2(1178,1249),Vector2(28.,15.),.8,11,3,"TORRE DEL SOLE",Color("#c8bdbc")],
	[Vector2(1234,1233),Vector2(34.,18.),.7,9,4,"GALLERIA DEL GOLFO",Color("#e2ac95")],
	[Vector2(1330,1182),Vector2(29.,14.),.5,8,2,"CASA DEI NAVIGANTI",Color("#b9c9b0")],
	[Vector2(1362,1167),Vector2(28.,17.),.0,12,1,"PORTICI DEL MARE",Color("#d0b1ad")],
	[Vector2(1358,1134),Vector2(24.,14.),.0,6,0,"CASA DEL CINEMA",Color("#c6c9a8")],
	[Vector2(1100,1105),Vector2(24.,15.),.0,5,4,"GIARDINO DEL PORTO",Color("#cab1a4")],
	[Vector2(1039,1171),Vector2(29.,18.),.0,8,3,"CASA DEL MAESTRALE",Color("#adbfd4")],
	[Vector2(1140,1264),Vector2(28.,16.),.6,6,0,"CAFFE DEL CANALE",Color("#dfa79b")],
	[Vector2(1253,1254),Vector2(23.,17.),.4,8,2,"SERRA DEL GOLFO",Color("#9daea7")],
]
const SQUARES79 := [
	[Vector2(1027.,1236.),Vector2(28.,24.),-.13,Color("#d4c3a9")],
	[Vector2(1060.,1246.),Vector2(42.,30.),-.083,Color("#d9c4a6")],
	[Vector2(1102.,1241.),Vector2(38.,25.),-.075,Color("#cabda9")],
	[Vector2(1160.,1265.),Vector2(29.,18.),.11,Color("#ccbea9")],
]
const CERAMIC79 := [Color("#8d5960"),Color("#47868b"),Color("#986e54"),Color("#536d83"),Color("#587d74")]
var dress_count79:=0
var volumes79:=0
var greenway79:=PackedVector3Array()
var green_length79:=0.
var edges79:=0
var plaza_area79:=0.
var plaza_probes79:=PackedVector3Array()

static func install_bay(region:Node3D,mobile:bool) -> void:
	var maker:=new()
	maker.name="MarinaPromenade79"
	maker.land=region
	maker.plan_bounds=WEST79
	region.add_child(maker)
	await maker.assemble_bay(mobile)

func assemble_bay(mobile:bool) -> void:
	await land.world_slice()
	setup_mats()
	for route:PackedVector2Array in land.walking_routes:
		for q:Vector2 in route:
			if plan_bounds.grow(34).has_point(q):
				old_paths.append(route)
				break
	collect_solids(land)
	mesh77=batch_stream()
	for i in COURTS79.size():
		await land.world_slice()
		var design:Array=COURTS79[i].duplicate()
		var p:=find_parcel(design)
		if not p.is_finite(): continue
		design[0]=p
		var dims:Vector2=design[1]
		var yaw:float=design[2]
		var polygon:=outline74(p,dims,yaw,1.55)
		var b:=Rect2(polygon[0],Vector2.ZERO)
		for point in polygon:b=b.expand(point)
		solid_quads74.append(polygon)
		obstacles.append(b)
		var hall:=new()
		add_child(hall)
		hall.setup_mats()
		hall.global_position=land.to_global(land.at(p))
		hall.begin("Golfo | "+design[5],mobile)
		hall.glazing=hall.batch_stream()
		hall.glass_mat.set_shader_parameter("glass",Color("#487f98").lerp(Color("#88b6b5"),.16*float(i%3)))
		hall.glass_mat.set_shader_parameter("warm",Color("#ffd58c"))
		hall.mass79(dims,yaw,design[3],design[4],design[5],design[6])
		volumes79+=hall.volumes79
		dress_count79+=hall.dress_count79
		hall.node_mesh(hall.glazing,"Panorama windows with separate cafe glazing",hall.glass_mat)
		for key in hall.surface_batches:
			var layer:Dictionary=hall.surface_batches[key]
			hall.node_mesh(layer.stream,layer.label,layer.material)
		hall.finish()
		land.reserved_lots.append(b)
		land.record(design[5],&"edificio",land.at(p))
		parcels77.append({"location":p,"size":dims,"yaw":yaw,"floors":design[3],"name":design[5]})
	await configure_paths()
	for i in parcels77.size():
		build_forecourt(parcels77[i],i)
	shore_greenway79(mobile)
	assemble_square_circuit79(mobile)
	if paving77>0:
		var mat:=ShaderMaterial.new()
		mat.shader=WEST_STONE74
		mat.set_shader_parameter("finish_detail",QUAY)
		node_mesh(mesh77,"Joined street courts and approach paving",mat)
	land.flush()
	set_meta("bay_courts79",parcels77)
	set_meta("bay_routes79",links77)
	set_meta("bay_tiles79",paving77)
	set_meta("bay_metres79",paths77)
	set_meta("bay_volumes79",volumes79)
	set_meta("bay_fronts79",dress_count79)
	set_meta("bay_greenway79",greenway79)
	set_meta("bay_green_length79",green_length79)
	set_meta("bay_edges79",edges79)
	set_meta("bay_square_area79",plaza_area79)
	set_meta("bay_square_probes79",plaza_probes79)
	print("BAY79 sites=",parcels77," paths=",links77.size()," tiles=",paving77," metres=",paths77," volumes=",volumes79," frontage=",dress_count79," greenway=",green_length79," edges=",edges79," square-area=",plaza_area79)

func green_cell79(q:Vector2,radius:int) -> Vector2i:
	var c:=grid_cell(q)
	var closest:=Vector2i(-1,-1)
	var best:=INF
	for x in range(-radius,radius+1):
		for z in range(-radius,radius+1):
			var n:=c+Vector2i(x,z)
			if not graph.region.has_point(n) or graph.is_point_solid(n):continue
			var d:=q.distance_squared_to(graph.get_point_position(n))
			if d<best:
				best=d
				closest=n
	return closest

func shore_greenway79(mobile:bool) -> void:
	# Two connections to the previous walking network, not an isolated new park.
	var start:=nearest_walk(Vector2(985.,1234.))
	var stop:=nearest_walk(Vector2(1241.,1225.))
	if not start.is_finite() or not stop.is_finite():return
	var marks:=[start,Vector2(1002.,1250.),Vector2(1048.,1262.),Vector2(1096.,1266.),
		Vector2(1162.,1274.),Vector2(1199.,1266.),Vector2(1228.,1255.),stop]
	var path:=PackedVector2Array()
	for i in range(1,marks.size()):
		var first:=green_cell79(marks[i-1],2 if i==1 else 7)
		var last:=green_cell79(marks[i],2 if i==marks.size()-1 else 7)
		if first.x<0 or last.x<0:
			print("GREENWAY79 no admissible anchor ",first," -> ",last," at ",marks[i])
			return
		var piece:=graph.get_point_path(first,last)
		if piece.size()<2:
			print("GREENWAY79 disconnected ",marks[i-1]," -> ",marks[i]," (",first,", ",last,")")
			return
		for point in piece:
			if path.is_empty() or point.distance_squared_to(path[-1])>.10:
				path.append(point)
	if path.size()<35 or start.distance_to(path[0])>4.5 or stop.distance_to(path[-1])>4.5:
		print("GREENWAY79 insufficient connection ",path.size()," ends ",start.distance_to(path[0]),"/",stop.distance_to(path[-1]))
		return
	if path[0].distance_to(start)>.12:path.insert(0,start)
	if path[-1].distance_to(stop)>.12:path.append(stop)
	var bled:=PackedVector2Array()
	for i in path.size():
		if i<1 or i>=path.size()-1:
			bled.append(path[i])
			continue
		var soften:=path[i-1]*.17+path[i]*.66+path[i+1]*.17
		bled.append(soften if clear_path77(soften,1.56) else path[i])
	path=bled
	var paver:=Color("#cebda3")
	var length_print:=0.
	var cap:=0.
	for i in path.size():
		var a:=path[i]
		var y:float=land.ground(a)
		if y<.66 or (i>0 and absf(land.ground(path[i-1])-y)>.58) or land.is_road_lane(a,.52):
			print("GREENWAY79 clearance ",a," height ",y)
			greenway79.clear()
			return
		greenway79.append(Vector3(a.x,y+.123,a.y))
	for i in range(1,path.size()):
		var a:=path[i-1]
		var b:=path[i]
		var distance:=a.distance_to(b)
		var heading:=a.direction_to(b)
		var sideways:=heading.orthogonal()
		var width:=3.7 if i%18>4 and i%18<14 else 2.24
		var made:=false
		for s in [-1,0,1]:
			var u:=float(s)*width*.36
			var v:=sideways*(u-width*.18)
			var w:=sideways*(u+width*.18)
			var color:=paver.lerp(Color("#afaaa3"),.16 if s!=0 else .03)
			var points:=PackedVector2Array([a+v,b+v,b+w,a+w])
			if tile_path(points,color,Vector2.INF,.137) and s==0:
				made=true
				if is_instance_valid(land.detail_dressing):
					land.detail_dressing.record_quad(land.at(points[0])+Vector3.UP*.137,land.at(points[3])+Vector3.UP*.137,
						land.at(points[1])+Vector3.UP*.137,land.at(points[2])+Vector3.UP*.137,1)
		if made:length_print+=distance
		cap+=distance
		if int(cap/13.8)!=int((cap-distance)/13.8):
			for side in [1.,-1.]:
				var foot:=a.lerp(b,.55)+sideways*float(side)*(width*.63+2.35)
				if shore_station79(foot,heading,sideways,roundi(cap/13.8),mobile):
					break
	green_length79=length_print
	land.walking_routes.append(path)
	land.map_features.append({"kind":"paths","points":path,"width":3.10})

func shore_station79(place:Vector2,heading:Vector2,sideways:Vector2,ordinal:int,mobile:bool) -> bool:
	var w:=2.5 if ordinal%3==1 else 1.8
	for u in [-1.,1.]:
		for v in [-1.,1.]:
			var q:=place+heading*float(u)*w+sideways*float(v)*1.13
			if not clear_path77(q,.37) or land.ground(q)<.89 or land.point_reserved(q,.09):return false
	var y:=atan2(heading.x,heading.y)
	var p:Vector3=land.at(place)
	var up:=Vector3.UP
	var seat:=Transform3D(Basis(Vector3.UP,y),p)
	var planter:=Color("#cba891") if ordinal%2==0 else Color("#bcaa92")
	land.box(p+up*.16,Vector3(2.40,.33,1.48),planter,false,y)
	land.box(p+up*.32,Vector3(2.48,.10,1.54),planter.lightened(.20),false,y)
	for i in 3:
		var q:=seat*Vector3((float(i)-1.)*.61,.37,0)
		land.shrub(q,.46+float(i%2)*.13)
	if ordinal%3==1:
		land.bench(seat*Vector3(2.27,.14,-.38),y+PI*.5)
		land.lamp(seat*Vector3(-1.61,.12,-.66),y)
	elif ordinal%2==0:
		land.palm(p+up*.37,1.1 if mobile else 1.25)
	elif ordinal%5==1:
		land.lamp(seat*Vector3(-1.41,.1,.0),y-.4)
	edges79+=1
	return true

func assemble_square_circuit79(mobile:bool) -> void:
	# Several named courts open off the waterwalk; orchard beds do not
	# replace door-to-door pedestrian space. The texture and tile scale stay
	# consistent between the wider esplanades and the smaller side streets.
	for k in SQUARES79.size():
		var design:Array=SQUARES79[k]
		var center:Vector2=design[0]
		var dim:Vector2=design[1]
		var angle:float=design[2]
		var base_tone:Color=design[3]
		var xform:=Transform2D(angle,center)
		var count:=Vector2i((dim/1.82).ceil())
		var step:=dim/Vector2(count)
		var corner:=-dim*.50
		for i in count.x:
			for j in count.y:
				var a:=corner+Vector2(i,j)*step
				var norm:=((a+step*.5)/(dim*.5)).abs()
				if norm.length_squared()>1.59:continue
				var b:=a+Vector2(step.x,0)
				var c:=a+step
				var d:=a+Vector2(0,step.y)
				var tone:=base_tone.lerp(Color("#aba99b"),float(posmod(i*3+j*13,9))*.021)
				if i in [1,count.x-2] or j in [1,count.y-2]:
					tone=base_tone.darkened(.17)
				if j in [count.y/2-1,count.y/2] and i%6 in [2,3]:
					tone=tone.lerp(Color("#a68a7b"),.48)
				var points:=PackedVector2Array([xform*a,xform*b,xform*c,xform*d])
				var accepted:=true
				for point in points:
					if land.point_reserved(point,.04) or not clear_path77(point,.16):
						accepted=false
						break
				if accepted and tile_path(points,tone,Vector2.INF,.151):
					plaza_area79+=step.x*step.y
					if i%6==2 and j%5==1:
						var q:=xform*(a+step*.5)
						plaza_probes79.append(land.at(q)+Vector3.UP*.15)
					if (i+j)%8==0 and is_instance_valid(land.detail_dressing):
						land.detail_dressing.record_quad(land.at(points[0])+Vector3.UP*.151,land.at(points[1])+Vector3.UP*.151,
							land.at(points[3])+Vector3.UP*.151,land.at(points[2])+Vector3.UP*.151,1)
		for edge in [-1,1]:
			var q:=xform*Vector2(dim.x*.37*float(edge),dim.y*.29*(1. if k%2==0 else -1.))
			if not clear_path77(q,2.25) or land.point_reserved(q,1.8):
				continue
			var p:Vector3=land.at(q)+Vector3.UP*.156
			var r:=Basis(Vector3.UP,-angle)
			land.flower_box(p,Vector2(3.84,1.43),-angle)
			land.bench(p+r*Vector3(0,0,1.14),-angle)
			if k in [0,1,2] and edge>0:
				land.lamp(p+r*Vector3(-1.85,0,1.48),-angle)
	land.record("PIAZZA DEL GOLFO",&"luogo",land.at(Vector2(1060,1246)))

func mass79(dims:Vector2,yaw:float,floors:int,kind:int,caption:String,tint:Color) -> void:
	var frame:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	var stone:=tint.lerp(Color("#ece3cb"),.42)
	var glass_blue:=Color("#427686")
	var accent:Color=CERAMIC79[kind]
	var hz:=dims.y*.5
	var podium:=5.10
	var raised:=mini(floors,4)
	var rest:=floors-raised
	tier79(frame,Vector2.ZERO,dims,podium,0.,kind,stone,false)
	var first_dim:=dims*([Vector2(.94,.91),Vector2(.92,.85),Vector2(.97,.89),Vector2(.82,.93),Vector2(.93,.88)][kind] as Vector2)
	var mid_h:=float(raised-1)*2.65
	tier79(frame,Vector2(0,-.51),first_dim,mid_h,podium,kind,tint,true)
	var height_now:=podium+mid_h
	if rest>0:
		var setback:=Vector2((float(kind%3)-1.)*dims.x*.08,-dims.y*.12)
		var upper:=first_dim*([Vector2(.78,.72),Vector2(.69,.78),Vector2(.96,.75),Vector2(.70,.71),Vector2(.66,.80)][kind] as Vector2)
		if kind in [0,2,4]:
			var h:=float(maxi(1,rest/2))*2.72
			tier79(frame,setback,upper,h,height_now,kind,stone,true)
			if rest>1:
				var top:=upper*Vector2(.78,.81)
				tier79(frame,setback+Vector2(-1.28,-.46),top,float(rest-maxi(1,rest/2))*2.7,height_now+h,kind,stone.lightened(.10),true)
		else:
			tier79(frame,setback,upper,float(rest)*2.75,height_now,kind,stone,true)
		var terrace_y:=height_now+.42
		for side in [-1,1]:
			var point:=frame*Vector3(float(side)*first_dim.x*.35,terrace_y,first_dim.y*.39-1.0)
			box(point,Vector3(2.65,.50,1.48),accent.lightened(.20),yaw,false,250.)
			prop("palmetto_02",point+Vector3.UP*.28,Vector3(2.90,3.8,2.90),yaw,false,260.)
	var span:=dims.x*.5
	var entries:=maxi(4,ceili(dims.x/4.55))
	var bay:=dims.x/float(entries)
	for j in entries:
		var x:float=(float(j)+.5)*bay-span
		var front:=hz+.23
		var porch:=1.00 if kind in [1,3] else 1.04
		var t:=Transform3D(frame.basis,frame*Vector3(x,0,front))
		skin(t*Vector3(0,1.76,.04),Vector2(bay*.91,3.13),false,yaw,masonry,"Set-back stone storefront",stone,Vector2(1.0,1.4))
		pane(t*Vector3(0,1.76,.142),Vector2(bay*.72,2.61),yaw)
		for f in [-1.,1.]:
			box(t*Vector3(float(f)*bay*.405,1.77,.82),Vector3(.32,3.47,.38),stone,yaw,false,120.)
		box(t*Vector3(0,3.47,porch*.76),Vector3(bay*.98,.20,porch*1.52),accent,yaw,false,240.)
		for s in [-1,0,1]:
			var xx:=bay*.24*float(s)
			box(t*Vector3(xx,3.362,porch),Vector3(bay*.22,.035,.075),Color("#f8c68a"),yaw,false,195.)
		if j%2==0:
			box(t*Vector3(-bay*.24,.24,.63),Vector3(.64,.37,.55),glass_blue,yaw,false,110.)
			box(t*Vector3(-bay*.24,.45,.63),Vector3(.54,.17,.48),Color("#88ab77"),yaw,false,110.)
			box(t*Vector3(bay*.27,2.09,.174),Vector3(.10,.26,.12),Color("#d7a977"),yaw,false,100.)
		dress_count79+=1
	box(frame*Vector3(0,4.41,hz+.105),Vector3(dims.x*.83,.52,.16),accent.darkened(.24),yaw,false,180.)
	label(caption,frame*Vector3(0,4.40,hz+.215),.37,yaw,Color("#fff0c1"))

func tier79(t:Transform3D,offset:Vector2,dim:Vector2,h:float,lower:float,kind:int,tint:Color,glazed:bool) -> void:
	if h<.8:return
	var yaw:=t.basis.get_euler().y
	var base:=t*Vector3(offset.x,lower,offset.y)
	var cap_color:=tint.lerp(Color("#ede6d7"),.64)
	solid(base+Vector3.UP*(h*.5-.015),Vector3(dim.x,h+.05,dim.y),yaw)
	volumes79+=1
	if kind in [0,1,2]:
		coast_slab(base+Vector3.UP*(h+.034),Vector3(dim.x+.77,.24,dim.y+.72),yaw,cap_color)
	else:
		box(base+Vector3.UP*(h+.05),Vector3(dim.x+.48,.24,dim.y+.46),cap_color,yaw,true,420.)
	for i in 4:
		var face_angle:=yaw+PI*.5*float(i)
		var body:=Basis(Vector3.UP,face_angle)
		var width:=dim.x if i%2==0 else dim.y
		var dep:=dim.y if i%2==0 else dim.x
		var f:=Transform3D(body,base+body*Vector3(0,0,dep*.5))
		skin(f*Vector3(0,h*.5,.014),Vector2(width,h),false,face_angle,ceramic_wall(kind),"Facade masonry sized to terrace profile",tint,Vector2(width/4.4,h*.3))
		if not glazed and i==0:continue
		var rows:=maxi(1,roundi(h/2.70))
		var pitch:=h/float(rows)
		var count:=maxi(3,roundi(width/(2.48 if kind in [1,3] else 3.28)))
		var pitch_w:=width/float(count)
		for j in rows:
			var y:float=(float(j)+.5)*pitch
			var edge:=.27 if i in [0,1] and glazed and (kind in [0,2] or j%3==0) else .0
			for k in count:
				var x:float=(float(k)+.5)*pitch_w-width*.5
				pane(f*Vector3(x,y,.115),Vector2(pitch_w*.79,pitch*.68),face_angle)
				if edge>.12 and k%2==0:
					box(f*Vector3(x,y-pitch*.36,edge),Vector3(pitch_w*1.63,.105,edge*2.),cap_color,face_angle,false,210.)
		if kind in [1,3] and glazed:
			for j in [1,count-1]:
				box(f*Vector3((float(j)/float(count)-.5)*width,h*.5,.13),Vector3(.16,h,.25),cap_color,face_angle,false,330.)
