extends "res://scripts/island/marina_art_edge.gd"
## Landward Marina: two street walls with different uses and a civic court.
## Positions refer to existing roads; buildings never cover the lane.
const SITES := [
	[Vector2(1377,1100),Vector2(20,12),2.40,2,0,"PANIFICIO DELLA RIVA",Color("#cfac74")],
	[Vector2(1398,1089),Vector2(16,11),2.51,3,1,"CASE DI VIA DEL SALE",Color("#b97966")],
	[Vector2(1429,990),Vector2(19,12),.64,4,2,"BIBLIOTECA DEL SALE",Color("#8ca9a8")],
	[Vector2(1486,1049),Vector2(22,10),3.49,3,1,"CORTE DELLE OFFICINE",Color("#bfa581")],
	[Vector2(1511,1043),Vector2(17,10),3.34,2,0,"CICLI E RIPARAZIONI",Color("#8dab90")],
	[Vector2(1516,968),Vector2(16,10),.64,5,3,"LOGGE DELLA MARINA",Color("#afa49e")],
	[Vector2(1358,987),Vector2(17,11),2.55,3,3,"CASE DEGLI OLMI",Color("#c59b7f")],
]
const CIVIC_TRACE := [Vector2(1415,1003),Vector2(1421,1003),Vector2(1426,1002),
	Vector2(1432,1004),Vector2(1435,1014),Vector2(1440,1018),Vector2(1451,1021),Vector2(1457,1028)]
const INLAND_GREEN := Color("#405f50")
const PORPHYRY := Color("#8e756a")
const PALE_MORTAR := Color("#cabdb0")
const ZINC := Color("#626d6e")

static func attach(region:Node3D,mobile:bool) -> void:
	var work:=new()
	work.name="MarinaInland"
	region.add_child(work)
	work.land=region
	work.mount_inland(mobile)

func mount_inland(mobile:bool) -> void:
	var profiles:Array[Dictionary]=[]
	for index in SITES.size():
		var spec:Array=SITES[index]
		if not footprint_clear(spec[0],spec[1],spec[2]):
			continue
		var b:=new()
		add_child(b)
		b.land=land
		b.setup_mats()
		b.global_position=land.to_global(land.at(spec[0]))
		b.begin("ViaDelSale_%02d" % index,mobile)
		b.glazing=b.batch_stream()
		b.street_building(spec[1],spec[2],spec[3],spec[4],spec[5],spec[6])
		b.node_mesh(b.glazing,"Lit facade windows",b.glass_mat)
		for key in b.surface_batches:
			var surface:Dictionary=b.surface_batches[key]
			b.node_mesh(surface.stream,surface.label,surface.material)
		b.finish()
		var base:Vector3=land.at(spec[0])
		profiles.append({"center":spec[0],"footprint":spec[1],"angle":spec[2],"family":spec[4],"floors":spec[3]})
		land.record(spec[5],&"edificio",base)
	build_civic_walk(mobile)
	land.flush()
	set_meta("inland_profiles",profiles)

func footprint_clear(q:Vector2,dims:Vector2,yaw:float) -> bool:
	for i in 7:
		for j in 5:
			var p:=q+Vector2((float(i)/6.-.5)*(dims.x+1.6),(float(j)/4.-.5)*(dims.y+1.6)).rotated(-yaw)
			if land.point_reserved(p,.10) or land.is_road_lane(p,1.0) or land.ground(p)<.77:
				return false
	return true

func build_civic_walk(mobile:bool) -> void:
	setup_mats()
	begin("SaltLibrarySquare",mobile)
	name="MarinaInland"
	var tile_stream:=batch_stream()
	var route:=PackedVector3Array()
	var palette:=[Color("#bbb4a1"),Color("#c9bea6"),Color("#aea99a"),Color("#c1b19d")]
	for q:Vector2 in CIVIC_TRACE:
		route.append(land.at(q)+Vector3.UP*.11)
	var edges:Array[Vector3]=[]
	for i in route.size():
		var a:=route[maxi(i-1,0)]
		var b:=route[mini(i+1,route.size()-1)]
		var axis:=(b-a).normalized()
		var width:=5.8 if i in [2,3] else (3.4 if i<6 else 2.8)
		edges.append(Vector3(-axis.z,0,axis.x).normalized()*width*.5)
	for j in range(1,route.size()):
		var first:=route[j-1]
		var last:=route[j]
		var n:=edges[j].normalized()
		var width:=edges[j].length()*2.
		for i in range(ceili(first.distance_to(last))):
			var count:=float(ceili(first.distance_to(last)))
			var p:=first.lerp(last,float(i)/count)
			var q:=first.lerp(last,float(i+1)/count)
			var e0:=edges[j-1].lerp(edges[j],float(i)/count)
			var e1:=edges[j-1].lerp(edges[j],float(i+1)/count)
			for k in 6:
				var a:=(float(k)/6.-.5)*2.
				var b:=(float(k+1)/6.-.5)*2.
				var tint:Color=palette[posmod(i*7+k*19+j,4)]
				if k in [0,5]: tint=PORPHYRY
				put_quad(tile_stream,p+e0*a,q+e1*a,q+e1*b,p+e0*b,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,tint)
		var y:float=first.y-.067
		# Fill turns without laying a second coplanar slab at their centres.
		if j in [3,4,5]:
			var edge:=first+n*(width*.5+1.3)
			var q:=Vector2(edge.x,edge.z)
			if footprint_clear(q,Vector2(.6,.6),0.):
				var root:Vector3=land.at(q)
				box(Vector3(edge.x,y+.20,edge.z),Vector3(1.45,.42,1.47),ZINC)
				solid(Vector3(edge.x,y+.20,edge.z),Vector3(1.45,.42,1.47))
				prop("hedge_broad",root+Vector3.UP*.38,Vector3(1.40,.72,1.36),0.,false,84.)
				if j in [3,5]: prop(("maple_04" if j==3 else "maple_05"),root+Vector3.UP*.33,Vector3(6.6,6.8,6.6),.61,true,180.)
	node_mesh(tile_stream,"Porphyry and limestone civic walk",quay_mat)
	paved_apron(Vector2(1418,1007),Vector2(15.,8.))
	landscaped_court(Vector2(1377,996),Vector2(12.,6.2),-.46,0)
	landscaped_court(Vector2(1443,1024),Vector2(13.0,6.1),-.29,1)
	landscaped_court(Vector2(1470,1023),Vector2(13.6,6.3),-.19,2)
	var entry:=route[2]
	var seat:=entry+Vector3(5.3,-.08,-1.7)
	if footprint_clear(Vector2(seat.x,seat.z),Vector2(1.1,1.1),0.):
		prop("street_seat",seat,Vector3(2.26,.94,.72),.55,true)
	land.record("PIAZZA DEL SALE",&"struttura",route[4])
	set_meta("inland_walk",route)
	finish()

func paved_apron(center:Vector2,dims:Vector2) -> void:
	if not footprint_clear(center,dims,0.):
		return
	var apron:=batch_stream()
	var t:=Transform3D(Basis.IDENTITY,land.at(center))
	for x in 12:
		for z in 8:
			var a:=Vector3((float(x)/12.-.5)*dims.x,0,(float(z)/8.-.5)*dims.y)
			var b:=a+Vector3(dims.x/12.,0,0)
			var c:=b+Vector3(0,0,dims.y/8.)
			var d:=a+Vector3(0,0,dims.y/8.)
			var shade:Color=Color("#b9aa94").lightened(float(posmod(x*31+z*13,5))*.027)
			if x in [0,11] or z in [0,7]:
				shade=Color("#826e62")
			elif x in [5,6] or z in [3,4]:
				shade=Color("#a99c8c")
			var is_edge:=x in [0,11] or z in [0,7]
			var a0:=ground_court(t,a,.064 if is_edge else .078)
			var b0:=ground_court(t,b,.064 if is_edge else .078)
			var c0:=ground_court(t,c,.064 if is_edge else .078)
			var d0:=ground_court(t,d,.064 if is_edge else .078)
			put_quad(apron,a0,b0,c0,d0,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,shade)
	node_mesh(apron,"Library forecourt with a porphyry border",quay_mat)
	set_meta("apron_m2",dims.x*dims.y)

func landscaped_court(q:Vector2,dims:Vector2,yaw:float,pattern:int) -> void:
	if not footprint_clear(q,dims,yaw):
		return
	var bed:=batch_stream()
	var frame:=Transform3D(Basis(Vector3.UP,yaw),land.at(q))
	for step in 12:
		var s:=TAU*float(step)/12.
		var e:=TAU*float(step+1)/12.
		var a:=Vector3(cos(s)*dims.x*.5,0.,sin(s)*dims.y*.5)
		var b:=Vector3(cos(e)*dims.x*.5,0.,sin(e)*dims.y*.5)
		var inner_a:=a*.74
		var inner_b:=b*.74
		var low_a:=ground_court(frame,a,.06)
		var low_b:=ground_court(frame,b,.06)
		var high_a:=ground_court(frame,inner_a,.25)
		var high_b:=ground_court(frame,inner_b,.25)
		put_quad(bed,low_a,low_b,high_b,high_a,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,PALE_MORTAR)
		var center:=ground_court(frame,Vector3.ZERO,.21)
		put_quad(bed,high_a,high_b,center,center,Vector2.ZERO,Vector2.RIGHT,Vector2(.6,.65),Vector2(.6,.65),INLAND_GREEN)
	node_mesh(bed,"Planted crescent %s" % pattern,quay_mat,true)
	for j in 3:
		var loc:=Vector3(float(j-1)*dims.x*.225,0.,(.59 if j%2==0 else -.76))
		var p:=ground_court(frame,loc,.22)
		var key:String=["maple_04","birch_04","maple_05"][(pattern+j)%3]
		prop(key,p,Vector3(5.3+float(j)*.42,6.1+float(j)*.59,5.4),yaw+float(j),true,215.)
		solid(p+Vector3.UP*.89,Vector3(.34,1.78,.34),0.)
		for side in [-1,1]:
			var bush:=ground_court(frame,loc+Vector3(.32,0,float(side)*1.12),.20)
			prop("flowering_low" if (j+pattern)%3==0 else "hedge_broad",bush,Vector3(1.48,.63,1.05),yaw,false,94.)
	for j in [-1,1]:
		var place:=ground_court(frame,Vector3(float(j)*dims.x*.20,0.,dims.y*.37),.14)
		prop("street_seat",place,Vector3(2.15,.85,.58),yaw+PI,false,100.)
	land.record("GIARDINI DI VIA DEL SALE" if pattern==0 else "CORTE VERDE",&"struttura",frame.origin)

func ground_court(t:Transform3D,p:Vector3,offset:float) -> Vector3:
	var w:=t*p
	return land.at(Vector2(w.x,w.z))+Vector3.UP*offset

func street_building(dim:Vector2,yaw:float,storeys:int,shape:int,copy:String,tone:Color) -> void:
	var frame:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	var lobby:=3.88 if shape!=2 else 4.65
	var story:=2.91
	var height:=lobby+float(storeys-1)*story
	var crown:=dim*Vector2(.95,.90)
	var cap_color:Color=Color("#916050") if shape in [0,1] else ZINC
	var top_deck:=height
	var top_floor:=storeys-1
	solid(frame*Vector3(0,lobby*.5-.24,0),Vector3(dim.x,lobby+.48,dim.y),yaw)
	if shape==3:
		solid(frame*Vector3(0.,lobby+float(storeys-2)*story*.5,-.35),Vector3(crown.x,float(storeys-2)*story,crown.y),yaw)
		solid(frame*Vector3(.34,height-story*.5,-.80),Vector3(crown.x*.69,story,crown.y*.78),yaw)
		box(frame*Vector3(0,height-story-.05,-.35),Vector3(crown.x+.25,.22,crown.y+.33),PALE_MORTAR,yaw,true,245.)
	else:
		solid(frame*Vector3(0.,lobby+float(storeys-1)*story*.5,-.35),Vector3(crown.x,float(storeys-1)*story,crown.y),yaw)
	for face in 4:
		var angle:=yaw+PI*.5*float(face)
		var basis:=Basis(Vector3.UP,angle)
		var w:=dim.x if face%2==0 else dim.y
		var d:=dim.y if face%2==0 else dim.x
		var facade:=Transform3D(basis,basis*Vector3(0,0,d*.5))
		skin(facade*Vector3(0,lobby*.5-.28,0),Vector2(w,lobby+.56),false,angle,masonry,"Workshop plinth",tone.darkened(.16),Vector2(w/4.5,1.25))
		box(facade*Vector3(0,.29,.12),Vector3(w,.56,.25),ZINC,angle)
		box(facade*Vector3(0,lobby-.12,.19),Vector3(w+.20,.22,.48),PALE_MORTAR,angle,true,190.)
		var bays:=maxi(2,roundi(w/(4.7 if shape in [0,2] else 3.3)))
		var pitch:=w/float(bays)
		for j in bays:
			var xx:float=(float(j)+.5)*pitch-w*.5
			var door:=face==0 and j==bays/2
			fit_window(facade,xx,1.79,Vector2(pitch*.68,2.50 if door else 1.98),angle,true)
			if shape==2:
				box(facade*Vector3(xx-pitch*.45,lobby*.48,.30),Vector3(.26,lobby*.96,.48),PALE_MORTAR,angle)
			elif shape==1 and j%2==0:
				arc_trim(facade,xx,pitch*.34,2.22,angle)
			if door:
				box(facade*Vector3(xx,.14,.53),Vector3(pitch*.75,.25,1.08),PALE_MORTAR,angle)
		if face==0:
			var awning:Color=INLAND_GREEN if shape in [0,2] else cap_color
			var canopy:float=1.36 if shape!=2 else 2.5
			box(facade*Vector3(0,2.97,canopy*.39),Vector3(w*.84,.20,canopy),awning,angle,true,180.)
			for j in [-1,1]:
				box(facade*Vector3(float(j)*w*.40,1.47,canopy*.85),Vector3(.13,2.95,.13),ZINC,angle)
			box(facade*Vector3(0,lobby-.55,.28),Vector3(w*.80,.39,.19),awning,angle)
			label(copy,facade*Vector3(0,lobby-.54,.39),.25,angle)
			land.day_night_lamp_points.append(land.to_local(to_global(facade*Vector3(w*.30,3.12,canopy*.78))))
		if shape==2 and face in [0,3]:
			# The civic portico turns the corner instead of ending at a blank side.
			if face==3:
				box(facade*Vector3(0,3.06,.75),Vector3(w*.97,.26,1.66),INLAND_GREEN,angle,true,214.)
				for j in [-1,1]:
					box(facade*Vector3(float(j)*w*.43,1.49,1.34),Vector3(.20,3.02,.24),PALE_MORTAR,angle)
			for j in [-1,1]:
				box(facade*Vector3(float(j)*w*.438,lobby+story*1.23,.04),Vector3(.31,story*2.50,.88),PALE_MORTAR,angle,true,240.)
		for floor_index in range(1,storeys):
			var loft:=shape==3 and floor_index==top_floor
			var dims:=crown*Vector2(.69,.78) if loft else crown
			var this_w:=dims.x if face%2==0 else dims.y
			var this_d:=dims.y if face%2==0 else dims.x
			var center:=frame*Vector3(.34 if loft else 0.,0,-.80 if loft else -.35)
			var upstairs:=Transform3D(basis,center+basis*Vector3(0,0,this_d*.5))
			var yy:=lobby+(float(floor_index)-.5)*story
			# One grounded skin per floor; neither glass nor trim is coplanar with it.
			skin(upstairs*Vector3(0,yy,0),Vector2(this_w,story),false,angle,
				terra_mat if shape==1 and face in [0,3] else masonry,
				"Painted masonry and old brick",tone.lightened(.20),Vector2(this_w/4.3,.86))
			var windows:=maxi(2,roundi(this_w/(2.8 if shape==1 else 3.6)))
			var rhythm:=this_w/float(windows)
			for bay in windows:
				var xx:=((float(bay)+.5)-float(windows)*.5)*rhythm
				var opening:=Vector2(rhythm*(.62 if shape==2 else .49),1.63 if shape!=0 else 1.34)
				fit_window(upstairs,xx,yy,opening,angle,false)
				if shape==1:
					for side in [-1,1]:
						box(upstairs*Vector3(xx+float(side)*opening.x*.67,yy,.17),Vector3(.34,opening.y,.13),INLAND_GREEN,angle,false)
				elif shape==3 and face in [0,1] and (bay+floor_index)%2==0:
					box(upstairs*Vector3(xx,yy-1.05,.51),Vector3(opening.x+.51,.21,1.14),PALE_MORTAR,angle,true)
					box(upstairs*Vector3(xx,yy-.67,1.01),Vector3(opening.x+.39,.52,.09),ZINC,angle)
				elif shape==2:
					box(upstairs*Vector3(xx-rhythm*.40,yy,.17),Vector3(.15,story*.95,.19),PALE_MORTAR,angle)
			if floor_index==top_floor:
				box(upstairs*Vector3(0,yy+story*.47,.11),Vector3(this_w+.17,.20,.27),PALE_MORTAR,angle,true,222.)
	var roof_dims:=crown*Vector2(.69,.78) if shape==3 else crown
	var rear:=-.80 if shape==3 else -.35
	var xoff:=.34 if shape==3 else 0.
	if shape in [0,1]:
		var slope:=.22 if shape==0 else .30
		var panel_depth:=roof_dims.y*.53
		for side in [-1,1]:
			var b:=frame.basis*Basis(Vector3.RIGHT,float(side)*slope)
			var loc:=frame*Vector3(0,top_deck+sin(slope)*panel_depth*.5,rear+float(side)*panel_depth*.45)
			make_cell("TiledGable",bevel,loc,b.scaled_local(Vector3(roof_dims.x+.80,.23,panel_depth*1.10)),terra_mat,true,257.,Color.WHITE)
		# Seal the gable rather than leaving a transparent attic below the roof.
		var gable:=batch_stream()
		for sign_value in [-1.,1.]:
			var a:=frame*Vector3(sign_value*roof_dims.x*.5,top_deck-.07,rear-roof_dims.y*.5)
			var b:=frame*Vector3(sign_value*roof_dims.x*.5,top_deck-.07,rear+roof_dims.y*.5)
			var c:=frame*Vector3(sign_value*roof_dims.x*.5,top_deck+sin(slope)*panel_depth,rear)
			put_quad(gable,a,b,c,c,Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.DOWN,tone.lightened(.17))
		node_mesh(gable,"Closed masonry gables",masonry)
		box(frame*Vector3(roof_dims.x*.2,top_deck+1.12,rear+.86),Vector3(.72,1.96,.79),PORPHYRY,yaw,true,212.)
	else:
		box(frame*Vector3(xoff,top_deck+.11,rear),Vector3(roof_dims.x+.33,.31,roof_dims.y+.43),ZINC,yaw,true,250.)
		for side in [-1,1]:
			box(frame*Vector3(xoff,top_deck+.39,rear+float(side)*roof_dims.y*.49),Vector3(roof_dims.x+.26,.45,.30),PALE_MORTAR,yaw,true,232.)
		box(frame*Vector3(xoff-roof_dims.x*.25,top_deck+.65,rear-.93),Vector3(roof_dims.x*.32,.94,roof_dims.y*.46),tone.darkened(.28),yaw,true,224.)
