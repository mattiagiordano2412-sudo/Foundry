extends "res://scripts/island/marina_promenade79.gd"
## Landward Lido: a sequence of fitted blocks and arcades behind the public
## beach. The lower boardwalk and beach rooms are conserved, not buried
## under the new city fabric. Each hotel has its own massing and public arm.
const SECTOR81 := Rect2(-473,-946,752,213)
const PROFILE81 := [
	[Vector2(-414,-910),Vector2(35.,18.),PI,7,0,"CASA DELLE DUNE",Color("#daba9c")],
	[Vector2(-387,-887),Vector2(26.,18.),PI,10,1,"HOTEL CORALLO",Color("#d3a68e")],
	[Vector2(-358,-936),Vector2(30.,15.),PI,5,3,"TERME DELL'ONDA",Color("#a3c4b8")],
	[Vector2(-327,-900),Vector2(41.,20.),PI,9,2,"LIDO PALACE",Color("#e2c6a9")],
	[Vector2(-304,-929),Vector2(24.,15.),PI,5,1,"CAFFÈ DEL PORTICO",Color("#cf9c88")],
	[Vector2(-263,-901),Vector2(31.,18.),PI,8,2,"HOTEL SABBIA",Color("#d1c1a4")],
	[Vector2(-218,-893),Vector2(44.,24.),PI,12,0,"GRAND HOTEL AZZURRO",Color("#a4c7c0")],
	[Vector2(-180,-902),Vector2(34.,17.),PI,8,4,"GALLERIA DEL LIDO",Color("#dcb49b")],
	[Vector2(-145,-916),Vector2(25.,15.),PI,6,3,"ATELIER DEL MARE",Color("#bec9b0")],
	[Vector2(-105,-896),Vector2(38.,22.),PI,13,1,"TORRE DEL SOLE",Color("#d1ad9f")],
	[Vector2(-68,-919),Vector2(29.,16.),PI,7,0,"GIARDINO DEL SALE",Color("#dcc5a1")],
	[Vector2(-31,-900),Vector2(39.,20.),PI,10,3,"HOTEL DEL FARO",Color("#98b7ba")],
	[Vector2(7,-925),Vector2(28.,15.),PI,5,4,"MERCATO DELLE PALME",Color("#d7ac92")],
	[Vector2(44,-921),Vector2(34.,19.),PI,11,0,"CASA DELL'ORIZZONTE",Color("#a8c6c2")],
	[Vector2(79,-928),Vector2(29.,16.),PI,8,2,"CINEMA RIVIERA",Color("#cf9e8c")],
	[Vector2(115,-938),Vector2(35.,19.),PI,10,1,"ALBERGO MIRAMARE",Color("#d7be9c")],
	[Vector2(150,-936),Vector2(31.,18.),PI,7,4,"LOGGIA DEI LIMONI",Color("#a6c4a8")],
	[Vector2(185,-939),Vector2(36.,19.),PI,11,2,"TORRE BREZZA",Color("#a8bbc9")],
	[Vector2(-30,-823),Vector2(28.,15.),PI,10,3,"RESIDENZE GINESTRA",Color("#d3ad9c")],
	[Vector2(22,-839),Vector2(31.,17.),PI,14,2,"TORRE MAESTRALE",Color("#b0c9bd")],
	[Vector2(66,-833),Vector2(32.,19.),PI,12,4,"GALLERIE ORIONE",Color("#d0bfa5")],
	[Vector2(112,-824),Vector2(34.,18.),PI,17,1,"HOTEL CIELO",Color("#a8bec3")],
	[Vector2(154,-821),Vector2(33.,19.),PI,13,2,"ALTANA DEL LIDO",Color("#d4ba9e")],
	[Vector2(192,-808),Vector2(37.,18.),PI,15,0,"CASA AMBRA",Color("#dcb9a5")],
	[Vector2(237,-791),Vector2(28.,16.),PI,11,1,"ATELIER DEL FARO",Color("#c6d0b7")],
]
const LIDO_PASTEL81 := [Color("#53878c"),Color("#c48272"),Color("#719f9d"),Color("#826d8c"),Color("#ad855c")]
const COURTS81 := [
	[Vector2(-391.,-925.),Vector2(31.,16.),-.10],[Vector2(-289.,-917.),Vector2(30.,13.),.08],
	[Vector2(-225.,-913.),Vector2(36.,15.),.09],[Vector2(-169.,-916.),Vector2(33.,14.),.07],
	[Vector2(-110.,-929.),Vector2(39.,16.),-.17],[Vector2(-64.,-937.),Vector2(33.,15.),.20],
	[Vector2(-14.,-939.),Vector2(44.,19.),.18],[Vector2(37.,-939.),Vector2(45.,16.),.16],
	[Vector2(83.,-941.),Vector2(39.,17.),.07],[Vector2(136.,-937.),Vector2(44.,18.),-.13],
	[Vector2(-385.,-879.),Vector2(31.,21.),-.11],[Vector2(-342.,-873.),Vector2(27.,20.),.03],
	[Vector2(-398.,-898.),Vector2(34.,22.),-.02],[Vector2(-376.,-899.),Vector2(34.,17.),.16],
	[Vector2(21.,-889.),Vector2(27.,15.),-.04],[Vector2(49.,-898.),Vector2(32.,16.),.15],
	[Vector2(8.,-837.),Vector2(44.,27.),-.11],[Vector2(66.,-821.),Vector2(35.,23.),.14],
	[Vector2(122.,-827.),Vector2(43.,23.),.19],[Vector2(170.,-811.),Vector2(43.,21.),.15],
	[Vector2(206.,-788.),Vector2(38.,22.),.05],
]
var stone81:SurfaceTool
var glass81:SurfaceTool
var rims81:SurfaceTool
var shell81:StaticBody3D
var forms81:=0
var shops81:=0
var planted81:=0
var court_area81:=0.
var street81:=PackedVector3Array()
var street_routes81:Array[PackedVector3Array]=[]
var street_metres81:=0.
var kiosks81:=0
var arcades81:=0
var replaced81:=0
var road_walk_metres81:=0.

static func install_citywall(terrain:Node3D,mobile:bool) -> void:
	var work:=new()
	work.name="LidoCitywall81"
	work.land=terrain
	work.plan_bounds=SECTOR81
	terrain.add_child(work)
	await work.compose_lido(mobile)

func compose_lido(mobile:bool) -> void:
	await land.world_slice()
	setup_mats()
	for route:PackedVector2Array in land.walking_routes:
		for q:Vector2 in route:
			if plan_bounds.grow(21).has_point(q):
				old_paths.append(route)
				break
	collect_solids(land)
	mesh77=batch_stream()
	lido_avenue_sidewalk81()
	var stock:Array=land.get_meta("lido_rebuild_sites81",[])
	for row:Dictionary in stock:
		await land.world_slice()
		var pos:Vector3=row.position
		var point:=Vector2(pos.x,pos.z)
		var k:int=row.seed
		var accents:=[Color("#d8ad92"),Color("#c9d1c0"),Color("#e0c3a9"),Color("#bd9d96"),Color("#b5c6b8")]
		var signs:=["PORTICO DEL MARE","CASA DEL SALE","VIA DELLE PALME","GALLERIA DEL SOLE","BAR RIVIERA","ATELIER VENTO"]
		mount_lido_hall81([point,row.size,row.yaw,row.floors+int(k%6 in [2,5]),k%5,signs[k%6],accents[k%5]],point,k+50,mobile)
		replaced81+=1
	for i in PROFILE81.size():
		await land.world_slice()
		var design:Array=PROFILE81[i].duplicate()
		var p:=find_parcel(design)
		if not p.is_finite(): continue
		mount_lido_hall81(design,p,i,mobile)
	await configure_paths()
	for i in parcels77.size():
		await land.world_slice()
		build_forecourt(parcels77[i],i)
	courts_and_palms81(mobile)
	citywalk81(mobile)
	coastal_rooms81(mobile)
	if paving77>0:
		var mat:=ShaderMaterial.new()
		mat.shader=WEST_STONE74
		mat.set_shader_parameter("finish_detail",QUAY)
		node_mesh(mesh77,"Lido shop arcades and linked plaza terraces",mat)
	land.flush()
	set_meta("citywall81",{"plots":parcels77,"paths":links77,"metres":paths77,"tiles":paving77,"court_area":court_area81,
		"volumes":forms81,"shops":shops81,"landscape":planted81,"street":street81,"street_routes":street_routes81,"street_metres":street_metres81,"kiosks":kiosks81,"replaced":replaced81,"arterial_walk":road_walk_metres81,"arcades":arcades81})
	print("LIDO_CITYWALL81 plots=",parcels77," paths=",links77.size()," metres=",paths77," tiles=",paving77,
		" area=",court_area81," volumes=",forms81," shops=",shops81," landscape=",planted81," street=",street_metres81," kiosks=",kiosks81," replaced=",replaced81," arterial_walk=",road_walk_metres81," arcades=",arcades81)

func mount_lido_hall81(design:Array,p:Vector2,seed:int,mobile:bool) -> void:
	var dims:Vector2=design[1]
	var yaw:float=design[2]
	var polygon:=outline74(p,dims,yaw,1.10)
	var b:=Rect2(polygon[0],Vector2.ZERO)
	for point in polygon:b=b.expand(point)
	solid_quads74.append(polygon)
	obstacles.append(b)
	var hall:=new()
	add_child(hall)
	hall.setup_mats()
	hall.global_position=land.to_global(land.at(p))
	hall.begin("Lido | "+str(design[5]),mobile)
	hall.build_lido_profile(dims,yaw,design[3],design[4],design[5],design[6],seed)
	forms81+=hall.forms81
	shops81+=hall.shops81
	hall.finish()
	if seed<50:land.reserved_lots.append(b)
	land.record(design[5],&"edificio",land.at(p))
	parcels77.append({"location":p,"size":dims,"yaw":yaw,"floors":design[3],"name":design[5],"replaced":seed>=50})

func lido_avenue_sidewalk81() -> void:
	# Continue sidewalks only beside actual surveyed driving roads. Record
	# them as walking routes as well as mesh strips, without affecting cars.
	var verified:Array[PackedVector2Array]=[]
	for lane in land.map_features:
		if lane.kind!="roads" or float(lane.get("width",0.))<8.5:continue
		var path:PackedVector2Array=lane.points
		for side in [-1.,1.]:
			var active:=PackedVector2Array()
			for i in range(1,path.size()-1):
				var center:=path[i]
				var axis:=path[i-1].direction_to(path[i+1])
				var lateral:=axis.orthogonal()*float(side)
				var spot:=center+lateral*(float(lane.width)*.50+2.10)
				if plan_bounds.has_point(spot) and clear_path77(spot,1.14) and land.ground(spot)>.76:
					if active.is_empty() or active[-1].distance_to(spot)<6.00:active.append(spot)
					else:
						if active.size()>=4:verified.append(active)
						active=PackedVector2Array([spot])
				else:
					if active.size()>=4:verified.append(active)
					active=PackedVector2Array()
			if active.size()>=4:verified.append(active)
	for route in verified:
		var sum:=0.
		for i in range(1,route.size()):
			var a:=route[i-1]
			var b:=route[i]
			if absf(land.ground(a)-land.ground(b))>.44:continue
			var edge:=a.direction_to(b).orthogonal()*1.14
			if tile_path(PackedVector2Array([a-edge,b-edge,b+edge,a+edge]),Color("#c9b698"),Vector2.INF,.145):
				sum+=a.distance_to(b)
		if sum<4.2:continue
		old_paths.append(route)
		land.walking_routes.append(route)
		land.map_features.append({"kind":"paths","points":route,"width":2.28})
		road_walk_metres81+=sum

# Use the actual sand/dune terrain as a visual constraint, not as ground for
# buildings. Existing beach walking is intentionally a separate parallel band.
func find_parcel(design:Array) -> Vector2:
	var probe:Vector2=design[0]
	var dim:Vector2=design[1]
	for radius:float in [0.,5.,9.,14.,20.,28.,35.,43.,55.,62.]:
		for i in (1 if radius==0. else 21):
			var q:=probe+Vector2.from_angle(float(i)*TAU/21.+.17)*radius
			if not plan_bounds.has_point(q):continue
			var grade:float=land.ground(q)
			if grade<.92 or grade>18.:continue
			var walk:=nearest_walk(q)
			if not walk.is_finite() or walk.distance_squared_to(q)>4160.:continue
			var direction:=q.direction_to(walk)
			var yaw:=atan2(direction.x,direction.y)
			for angle in [yaw,yaw+.19,yaw-.29]:
				var scale_f:=1.0 if radius<22. else (0.90 if radius<40. else .77)
				var dims:=dim*scale_f
				var polygon:=outline74(q,dims,angle,2.1)
				var fits:=true
				for p in [q,polygon[0],polygon[1],polygon[2],polygon[3],polygon[0].lerp(polygon[1],.5),polygon[2].lerp(polygon[3],.5)]:
					if land.ground(p)<.88 or absf(land.ground(p)-grade)>.73 or land.is_road_lane(p,.66) or land.point_reserved(p,.19):
						fits=false
						break
					if not plan_bounds.has_point(p) or nearest_walk(p).distance_squared_to(p)<5.4:
						fits=false
						break
				if not fits:continue
				var candidate_bounds:=polygon_bounds74(polygon).grow(.01)
				for j in solid_quads74.size():
					if obstacles[j].grow(.95).has_point(q) or (candidate_bounds.intersects(obstacles[j],true)
							and not Geometry2D.intersect_polygons(solid_quads74[j],polygon).is_empty()):
						fits=false
						break
				if fits:
					design[1]=dims
					design[2]=angle
					return q
	return Vector2.INF

func build_lido_profile(dims:Vector2,yaw:float,floors:int,kind:int,caption:String,tone:Color,seed:int) -> void:
	stone81=batch_stream()
	glass81=batch_stream()
	rims81=batch_stream()
	shell81=StaticBody3D.new()
	shell81.name="Hotel footsteps and real rounded volume"
	add_child(shell81)
	var t:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	var contrast:=tone.lerp(Color("#ece4c9"),.44)
	var trim:Color=LIDO_PASTEL81[kind]
	var front_h:=4.25
	var top_floors:=maxi(2,floors-1)
	var mid:=mini(top_floors,3 if kind in [0,2,4] else 4)
	var top:=top_floors-mid
	var upper_dim:=dims*Vector2(.94,.88)
	round_shell81(t,Vector2.ZERO,dims,front_h,0.,kind,contrast,trim,false)
	round_shell81(t,Vector2(0.,-.46),upper_dim,float(mid)*2.65,front_h,kind,tone,trim,true)
	var y:=front_h+float(mid)*2.65
	var setback:=Vector2(float((seed%3)-1)*dims.x*.08,-dims.y*.14)
	if top>0:
		var upper:=upper_dim*([Vector2(.75,.78),Vector2(.66,.80),Vector2(.85,.70),Vector2(.73,.65),Vector2(.78,.68)][kind] as Vector2)
		if top>=4 and kind!=2:
			var step_h:=float(maxi(1,floori(float(top)*.63)))*2.65
			round_shell81(t,setback,upper,step_h,y,kind,contrast,trim,true)
			var rise:=float(top)*2.65-step_h
			var c:=setback+Vector2(.85 if seed%2==0 else -.82,-.26)
			round_shell81(t,c,upper*Vector2(.78,.80),rise,y+step_h,kind,contrast.lightened(.08),trim,true)
		else:
			round_shell81(t,setback,upper,float(top)*2.65,y,kind,contrast,trim,true)
		for u in [-1,1]:
			var p:=t*Vector3(upper_dim.x*.35*float(u),y+.40,upper_dim.y*.34)
			box(p,Vector3(2.16,.52,1.30),contrast.darkened(.13),yaw,false,250.)
			prop("palmetto_02",p+Vector3.UP*.24,Vector3(2.54,3.54,2.58),yaw,true,240.)
	var glass:=ShaderMaterial.new()
	glass.shader=GLASS_SHADER
	glass.set_shader_parameter("glass",Color("#4f94a4").lerp(trim,.22))
	glass.set_shader_parameter("warm",Color("#ffce88"))
	node_mesh(stone81,"Continuous curved stone and plaster",finish_material(IVORY,Color("#f4e3c9")))
	node_mesh(rims81,"Stone balcony coping and roof terraces",finish_material(TERRA,Color("#efdfc2")))
	node_mesh(glass81,"Curved glass, windows and ground-floor doors",glass)
	arcade81(t,dims,caption,contrast,trim)

func ring81(dim:Vector2,kind:int) -> PackedVector2Array:
	var pts:=PackedVector2Array()
	var half:=dim*.5
	var radius:=minf(dim.x,dim.y)*(.24 if kind in [0,2] else (.17 if kind==1 else .14))
	for k in 4:
		var middle:=Vector2(half.x-radius,half.y-radius)*Vector2(1. if k in [0,3] else -1.,1. if k in [0,1] else -1.)
		for j in 5:
			var angle:=float(k)*PI*.5+float(j)*PI/8.
			pts.append(middle+Vector2.from_angle(angle)*radius)
	return pts

func world81(t:Transform3D,loc:Vector2,p:Vector2,y:float) -> Vector3:
	return t*Vector3(loc.x+p.x,y,loc.y+p.y)

func segment81(mesh:SurfaceTool,t:Transform3D,offset:Vector2,a:Vector2,b:Vector2,lo:float,hi:float,color:Color,reps:float) -> void:
	var width:=a.distance_to(b)
	put_quad(mesh,world81(t,offset,a,lo),world81(t,offset,b,lo),world81(t,offset,b,hi),world81(t,offset,a,hi),
		Vector2.ZERO,Vector2(width*reps,0),Vector2(width*reps,.84),Vector2(0,.84),color)

func round_shell81(t:Transform3D,offset:Vector2,dim:Vector2,height:float,base:float,kind:int,tint:Color,trim:Color,upper:bool) -> void:
	var outline:=ring81(dim,kind)
	var collide:=PackedVector3Array()
	for p in outline:
		collide.append(world81(t,offset,p,base-.027))
		collide.append(world81(t,offset,p,base+height+.075))
	var hull:=ConvexPolygonShape3D.new()
	hull.points=collide
	var shape:=CollisionShape3D.new()
	shape.shape=hull
	shell81.add_child(shape)
	forms81+=1
	var rows:=maxi(1,roundi(height/2.65)) if upper else 1
	var h:=height/float(rows)
	for i in outline.size():
		var p:=outline[i]
		var q:=outline[(i+1)%outline.size()]
		segment81(stone81,t,offset,p,q,base,base+height,tint,.32)
		var width:=p.distance_to(q)
		var normal:=Vector2((q-p).y,-(q-p).x).normalized()
		var l:=p+normal*.092
		var r:=q+normal*.092
		for j in rows:
			var y:=base+h*float(j)
			if upper:
				var count:=maxi(1,roundi(width/2.15))
				for k in count:
					var f:=float(k)/float(count)
					var g:=(float(k)+1.)/float(count)
					var inset:=.094 if kind in [0,2] else .15
					var a:=l.lerp(r,f+(g-f)*inset)
					var b:=l.lerp(r,g-(g-f)*inset)
					segment81(glass81,t,offset,a,b,y+h*.18,y+h*.87,Color.WHITE,1.0)
				var capline:=trim.lerp(Color("#e8e2d1"),.65 if kind in [0,2,3] else .38)
				if kind%2==0 or j%3==0:
					segment81(rims81,t,offset,p+normal*.30,q+normal*.30,y+.06,y+.232,capline,.36)
			elif width>1.0:
				var count:=maxi(1,roundi(width/3.12))
				for k in count:
					var a:=l.lerp(r,(float(k)+.067)/count)
					var b:=l.lerp(r,(float(k)+.933)/count)
					segment81(glass81,t,offset,a,b,base+.30,base+height*.71,Color.WHITE,.91)
		segment81(rims81,t,offset,p+normal*.22,q+normal*.22,base+height-.12,base+height+.18,
			tint.lerp(Color("#e5d9bb"),.65),.37)
		var p2:=world81(t,offset,p,base+height+.152)
		var q2:=world81(t,offset,q,base+height+.152)
		var a2:=world81(t,offset,p*.82,base+height+.152)
		var b2:=world81(t,offset,q*.82,base+height+.152)
		put_quad(rims81,p2,q2,b2,a2,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,tint.lightened(.2))
		var roofshade:=tint.lerp(Color("#d4cbb0"),.4)
		var roof_center:=world81(t,offset,Vector2.ZERO,base+height+.127)
		put_quad(rims81,a2,b2,roof_center,roof_center,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,roofshade)

func arcade81(t:Transform3D,dims:Vector2,caption:String,ivory:Color,trim:Color)->void:
	var bay:=maxi(4,ceili(dims.x/4.2))
	var pitch:=dims.x/float(bay)
	var heading:=t.basis.get_euler().y
	var lip:=dims.y*.50
	for i in bay:
		var x:float=(float(i)+.5)*pitch-dims.x*.5
		if absf(x)>dims.x*.38:continue
		var tip:=t*Vector3(x,0.,lip+.93)
		box(tip+Vector3.UP*2.85,Vector3(pitch*.92,.17,1.72),trim,heading,false,190.)
		for j in 5:
			var tone:=trim.lerp(Color("#e5cead"),.39 if j%2==0 else .03)
			box(t*Vector3(x+float(j-2)*pitch*.17,2.74,lip+1.79),Vector3(pitch*.171,.16,.11),tone,heading,false,185.)
		if i%2==0:
			box(t*Vector3(x-pitch*.35,.27,lip+.67),Vector3(.61,.46,.54),ivory.darkened(.23),heading,false,105.)
			prop("shore_bloom",t*Vector3(x-pitch*.35,.53,lip+.67),Vector3(.55,.41,.42),heading,false,100.)
		box(t*Vector3(x-pitch*.46,1.42,lip+1.14),Vector3(.19,2.83,.24),ivory,heading,false,150.)
		shops81+=1
	box(t*Vector3(0,3.55,lip+.258),Vector3(dims.x*.61,.41,.14),trim.darkened(.31),heading,false,220.)
	label(caption,t*Vector3(0,3.55,lip+.349),.28,heading,Color("#fff0cf"))

func courts_and_palms81(mobile:bool) -> void:
	for i in COURTS81.size():
		var row:Array=COURTS81[i]
		var u:Vector2=row[0]
		var dims:Vector2=row[1]
		var turn:float=row[2]
		var t:=Transform2D(turn,u)
		var divs:=Vector2i((dims/1.76).ceil())
		var unit:=dims/Vector2(divs)
		for j in divs.x:
			for k in divs.y:
				var a:Vector2=-dims*.5+Vector2(j,k)*unit
				var q:=t*(a+unit*.50)
				if land.ground(q)<1.04 or land.is_road_lane(q,.41) or not clear_path77(q,.37):continue
				var norm:=((a+unit*.5)/(dims*.5)).abs()
				if norm.length_squared()>1.70:continue
				var corners:=PackedVector2Array([t*a,t*(a+Vector2(unit.x,0)),t*(a+unit),t*(a+Vector2(0,unit.y))])
				var tone:=Color("#d4bc9e").lerp(Color("#b2bac0"),float((i+j+k)%5)*.043)
				if j in [1,divs.x-2] or k in [1,divs.y-2]:tone=tone.lerp(LIDO_PASTEL81[i%LIDO_PASTEL81.size()],.46)
				if tile_path(corners,tone,Vector2.INF,.159):
					court_area81+=unit.x*unit.y
					if j%4==0 and k%3==1 and is_instance_valid(land.detail_dressing):
						land.detail_dressing.record_quad(land.at(corners[0])+Vector3.UP*.158,land.at(corners[1])+Vector3.UP*.158,
							land.at(corners[3])+Vector3.UP*.158,land.at(corners[2])+Vector3.UP*.158,1)
		for x in [-1,1]:
			var side:=t*Vector2(float(x)*dims.x*.42,dims.y*.32)
			if land.ground(side)<1.15 or not clear_path77(side,2.03) or land.point_reserved(side,.4):continue
			var p:Vector3=land.at(side)+Vector3.UP*.163
			land.flower_box(p,Vector2(3.28,1.75),-turn)
			if i%2==0 or x>0:land.palm(p+Vector3.UP*.36,1.12 if mobile else 1.24)
			else:land.bench(p+Vector3(0,0,1.36),turn)
			if i%3==0:land.lamp(p+Vector3(-1.92,0,1.21),turn)
			planted81+=1


func citywalk81(mobile:bool) -> void:
	# Landward public route between the existing roads and the lower beach.
	# Inherited crossings continue to carry their original connections;
	# disconnected slivers are not filled across a road, dune or collider.
	var start:=nearest_walk(Vector2(-424.,-887.))
	var finish_at:=nearest_walk(Vector2(148.,-904.))
	if not start.is_finite() or not finish_at.is_finite():return
	var marks:=[start,Vector2(-395.,-898.),Vector2(-346.,-891.),Vector2(-300.,-905.),
		Vector2(-252.,-907.),Vector2(-204.,-908.),Vector2(-151.,-900.),Vector2(-103.,-904.),
		Vector2(-47.,-904.),Vector2(6.,-893.),Vector2(58.,-891.),Vector2(113.,-889.),finish_at]
	var route:=PackedVector2Array()
	var split:Array[PackedVector2Array]=[]
	for i in range(1,marks.size()):
		var a:=green_cell79(marks[i-1],2 if i==1 else 9)
		var b:=green_cell79(marks[i],2 if i==marks.size()-1 else 9)
		var piece:=PackedVector2Array()
		if a.x>=0 and b.x>=0:piece=graph.get_point_path(a,b)
		if piece.size()<2:
			if route.size()>=4:split.append(route)
			route=PackedVector2Array()
			continue
		for point in piece:
			if route.is_empty() or point.distance_squared_to(route[-1])>.10:route.append(point)
	if route.size()>=4:split.append(route)
	for raw in split:
		var plan:=PackedVector2Array()
		var physical:=PackedVector3Array()
		for i in raw.size():
			var p:=raw[i]
			if i>0 and i<raw.size()-1:
				var rounded:=raw[i-1]*.13+p*.74+raw[i+1]*.13
				if clear_path77(rounded,1.52):p=rounded
			if land.ground(p)<.64 or (i>0 and absf(land.ground(raw[i-1])-land.ground(p))>.57) or land.is_road_lane(p,.45):
				if plan.size()>=4:finish_walk81(plan,physical,mobile)
				plan=PackedVector2Array()
				physical=PackedVector3Array()
				continue
			plan.append(p)
			physical.append(land.at(p)+Vector3.UP*.141)
		if plan.size()>=4:finish_walk81(plan,physical,mobile)

func finish_walk81(plan:PackedVector2Array,physical:PackedVector3Array,mobile:bool) -> void:
	var total:=0.
	var painted:=0.
	var next_stop:=14.
	for i in range(1,plan.size()):
		var a:=plan[i-1]
		var b:=plan[i]
		var d:=a.distance_to(b)
		var forward:=a.direction_to(b)
		var width:=2.12 if i%18>13 else 3.34
		var lateral:=forward.orthogonal()
		var paver:=Color("#cebeaa")
		for lane in [-1,0,1]:
			var shift:=float(lane)*width*.36
			var u:=lateral*(shift-width*.182)
			var v:=lateral*(shift+width*.182)
			var points:=PackedVector2Array([a+u,b+u,b+v,a+v])
			var tone:=paver.lerp(Color("#907c78"),.36 if lane!=0 else .03)
			if not tile_path(points,tone,Vector2.INF,.141):continue
			if lane==0:
				painted+=d
				if i%2==0 and is_instance_valid(land.detail_dressing):
					land.detail_dressing.record_quad(land.at(points[0])+Vector3.UP*.141,land.at(points[3])+Vector3.UP*.141,
						land.at(points[1])+Vector3.UP*.141,land.at(points[2])+Vector3.UP*.141,1)
		total+=d
		if total>=next_stop:
			for side in [-1.,1.]:
				var foot:=a.lerp(b,.55)+lateral*float(side)*(width*.63+2.42)
				if shore_station79(foot,forward,lateral,roundi(total/17.),mobile):
					kiosks81+=1
					break
			next_stop+=19.0
	if painted<total*.91:return
	street_metres81+=painted
	if physical.size()>street81.size():street81=physical
	street_routes81.append(physical)
	land.walking_routes.append(plan)
	land.map_features.append({"kind":"paths","points":plan,"width":3.35})


func coastal_rooms81(mobile:bool) -> void:
	# Open loggias address the curved hotel row. Their footprints remain
	# beside the foot routes rather than placed within the free through lane.
	for k in 6:
		var place:Vector2=[Vector2(-396.,-892.),Vector2(-369.,-906.),Vector2(-251.,-913.),Vector2(-72.,-895.),
			Vector2(31.,-893.),Vector2(98.,-885.)][k]
		var accepted:=Vector2.INF
		var yaw:=0.0
		for radius:float in [0.,3.8,7.3,11.3,15.2,19.5]:
			for i in (1 if radius==0. else 12):
				var center:=place+Vector2.from_angle(float(i)*TAU/12.+.2)*radius
				if land.ground(center)<.86:continue
				var walk:=nearest_walk(center)
				if not walk.is_finite() or center.distance_to(walk)<3.74 or center.distance_to(walk)>25.:continue
				var turn:=center.direction_to(walk).orthogonal().angle()
				var t:=Transform2D(turn,center)
				var good:=true
				for o:Vector2 in [Vector2.ZERO,Vector2(-5.4,-1.55),Vector2(-5.4,1.55),Vector2(5.4,-1.55),Vector2(5.4,1.55)]:
					var here:=t*o
					if not clear_path77(here,.44) or land.point_reserved(here,.14) or land.ground(here)<.82 or absf(land.ground(here)-land.ground(center))>.56:
						good=false
						break
					for line:PackedVector3Array in street_routes81:
						for pt:Vector3 in line:
							if Vector2(pt.x,pt.z).distance_squared_to(here)<2.45:
								good=false
								break
						if not good:break
					if not good:break
				if not good:continue
				accepted=center
				yaw=-turn
				break
			if accepted.is_finite():break
		if not accepted.is_finite():continue
		var tint:Color=LIDO_PASTEL81[k%5]
		var sand:=Color("#dfc6a9")
		var base:Vector3=land.at(accepted)+Vector3.UP*.15
		var frame:=Transform3D(Basis(Vector3.UP,yaw),base)
		for linear in [-4.78,-1.58,1.58,4.78]:
			for side in [-1,1]:
				var foot:=frame*Vector3(float(linear),0,float(side)*1.31)
				var y:float=land.ground(Vector2(foot.x,foot.z))
				land.box(Vector3(foot.x,y+1.51,foot.z),Vector3(.23,3.04,.23),sand,false,yaw)
		land.box(frame*Vector3(0,3.17,0),Vector3(10.03,.22,3.06),sand,false,yaw)
		for beam in 15:
			var dx:float=(float(beam)-7.)*.65
			land.box(frame*Vector3(dx,3.34,0),Vector3(.38,.115,3.27),tint.lerp(sand,float(beam%2)*.48),false,yaw)
		for j in [-1,1]:
			var p:=frame*Vector3(2.62*float(j),.02,.52)
			land.bench(p,yaw)
			land.day_night_lamp_points.append(frame*Vector3(2.15*float(j),2.89,0))
		var apron:=Transform2D(-yaw,accepted)
		for x in range(-5,5):
			for z in [-2,-1,0,1]:
				var v:=Vector2(float(x),float(z))
				tile_path(PackedVector2Array([apron*v,apron*(v+Vector2(1,0)),apron*(v+Vector2.ONE),apron*(v+Vector2(0,1))]),sand,Vector2.INF,.155)
		arcades81+=1
