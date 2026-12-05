extends "res://scripts/island/marina_art_edge.gd"
## Via del Campo: an ordinary street with three different frontages.
## All positions are in the original Hood district, not another scene.
const BLOCKS_WALK := [
	Vector2(8.2,34.3),Vector2(39.2,58.4),Vector2(62.2,68.3),
	Vector2(73.4,88.6),Vector2(93.8,103.7)]
const STONE_COURT := preload("res://assets/environment/art_marina/court-stone.jpg")
const SILL_CREAM := Color("#d6bf9e")
const WALK_GRAY := Color("#c4bcb0")
const REPAIR_GRAY := Color("#777577")
const BRICK_HOOD := Color("#a16b57")
const OLIVE := Color("#5e7260")
const SHOP_BLUE := Color("#4b6f78")
const PLUM := Color("#796275")
const CORE := Color("#434755")
const SUN_TRIM := Color("#d7ad6e")
const STOOPS := [
	[Vector2(7.15,-16.74),13.55,9.19,0,Color("#d39967"),"MINIMARKET"],
	[Vector2(7.15,-28.31),9.34,8.72,1,Color("#b28a79"),"FORNO 24"],
	[Vector2(7.17,-43.72),8.65,7.16,2,Color("#a1bcb0"),"LAVANDERIA"],
	[Vector2(7.18,-53.43),10.60,9.66,3,Color("#c98270"),"CASE DEL CAMPO"],
	[Vector2(-7.265,-46.94),13.32,7.03,4,Color("#c3b0a5"),"CIRCOLO DI VIA DEL CAMPO"],
	[Vector2(-7.205,-56.93),6.25,9.03,5,Color("#94aa7e"),"NUMERI 21–23"]
]
const WEST_APPROACH := [
	Vector3(-6.01,.135,-9.6),Vector3(-5.90,.13,-13.1),Vector3(-5.89,.13,-16.85),
	Vector3(-6.52,.087,-17.07),Vector3(-7.9,.05,-17.07),Vector3(-8.97,.055,-17.07)]
const CORNER_STREET := [
	Vector3(5.74,.136,-31.0),Vector3(5.42,.135,-32.1),Vector3(5.42,.135,-33.7),Vector3(5.97,.048,-35.20),
	Vector3(6.01,.025,-36.92),Vector3(6.08,.053,-38.6),Vector3(6.1,.135,-40.2)]
const BARBER_APPROACH := [
	Vector3(-6.18,.128,-9.28),Vector3(-6.80,.09,-8.44),Vector3(-7.82,.095,-7.42),
	Vector3(-8.61,.12,-6.76),Vector3(-9.46,.10,-6.25),Vector3(-10.49,.12,-6.25)]

static func attach(town:Node3D,mobile:bool) -> void:
	var work:=new()
	town.district.add_child(work)
	work.begin("ViaDelCampo",mobile)
	work.setup_mats()
	work.build_street(town,mobile)

func build_street(town:Node3D,mobile:bool) -> void:
	dress_cross_section()
	for spec in STOOPS:
		frontage(spec)
		var q:Vector2=spec[0]
		town.day_night_lamp_points.append(town.to_local(to_global(Vector3(q.x+(-.78 if q.x>0 else .78),3.35,q.y+1.6))))
	barber()
	basket_threshold()
	court_shelter()
	pocket_steps()
	street_crowns()
	var root:=Vector3(-10.65,.025,-10.50)
	planter_garden(root,Vector2(3.21,1.3),0,mobile)
	planter_garden(Vector3(-16.15,.027,-36.54),Vector2(3.78,1.52),1,mobile)
	planter_garden(Vector3(11.82,.021,-62.87),Vector2(4.16,1.28),2,mobile)
	approach(PackedVector3Array(BARBER_APPROACH),1.90,SHOP_BLUE)
	set_meta("court_approach",PackedVector3Array(WEST_APPROACH))
	set_meta("corner_street",PackedVector3Array(CORNER_STREET))
	set_meta("barber_approach",PackedVector3Array(BARBER_APPROACH))
	set_meta("hood_fronts",STOOPS.size())
	set_meta("sidewalk_sections",BLOCKS_WALK.size()*2)
	finish()

func uv_quads(stream:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,scale_value:=.48) -> void:
	put_quad(stream,a,b,c,d,Vector2(a.x,a.z)*scale_value,Vector2(b.x,b.z)*scale_value,
		Vector2(c.x,c.z)*scale_value,Vector2(d.x,d.z)*scale_value,tint)

func dress_cross_section() -> void:
	var paving:=batch_stream()
	var seams:=batch_stream()
	var repairs:=batch_stream()
	var drains:=batch_stream()
	for band in BLOCKS_WALK.size():
		var extent:Vector2=BLOCKS_WALK[band]
		for side in [-1,1]:
			var sign_value:=float(side)
			var steps:=ceili((extent.y-extent.x)/1.28)
			for i in steps:
				var z0:=-lerpf(extent.x,extent.y,float(i)/float(steps))-.012
				var z1:=-lerpf(extent.x,extent.y,float(i+1)/float(steps))+.012
				for j in 3:
					var ax:=(5.115+float(j)*.635)*sign_value
					var bx:=(5.115+float(j+1)*.635-.011)*sign_value
					var tone:=WALK_GRAY.lightened(float(posmod(i*43+j*13+side*7,6))*.041)
					if j==2:
						tone=tone.lerp(Sunwalk(band,side),.31)
					if (i+side+j+band)%9==0:
						tone=tone.darkened(.16)
					uv_quads(paving,Vector3(ax,.137,z0),Vector3(bx,.137,z0),Vector3(bx,.137,z1),Vector3(ax,.137,z1),tone)
				if i%6==4:
					var ax:=sign_value*5.25
					var bx:=sign_value*6.32
					var z:=lerpf(z1,z0,.37)
					uv_quads(seams,Vector3(ax,.139,z-.055),Vector3(bx,.139,z+.021),
						Vector3(bx,.139,z-.002),Vector3(ax,.139,z-.096),REPAIR_GRAY)
				if i%8==4 and band<3:
					var s0:=-lerpf(extent.x,extent.y,float(i)/float(steps))-.32
					var u:=4.47*sign_value
					var v:=4.73*sign_value
					uv_quads(drains,Vector3(u,.035,s0),Vector3(v,.035,s0),Vector3(v,.035,s0-.61),Vector3(u,.035,s0-.61),CORE)
					for slot in 6:
						var zz:=s0-.071*float(slot+1)
						uv_quads(drains,Vector3(u,.036,zz),Vector3(v,.036,zz),Vector3(v,.036,zz-.025),Vector3(u,.036,zz-.025),REPAIR_GRAY)
	# Repairs follow the gutter and old utility cuts rather than randomly
	# decorating the entire road. These layers never add collision.
	for p:Vector3 in [Vector3(3.62,.023,-20.4),Vector3(-3.9,.025,-29.85),
			Vector3(4.14,.026,-48.42),Vector3(-4.18,.027,-64.7),
			Vector3(3.78,.025,-83.9),Vector3(-3.93,.025,-99.3)]:
		var a:=p+Vector3(-.44,0,-.75)
		var b:=p+Vector3(.32,0,-.61)
		var c:=p+Vector3(.49,0,.60)
		var d:=p+Vector3(-.51,0,.48)
		uv_quads(repairs,a,b,c,d,REPAIR_GRAY.darkened(.24))
	node_mesh(paving,"Concrete slabs, paving stripes and threshold patina",finish_material(STONE_COURT,Color("#f1e8d8")))
	node_mesh(seams,"Hand-set joints and lateral concrete repairs",masonry)
	node_mesh(repairs,"Road resurfacing around sidewalk and drainage cuts",masonry)
	node_mesh(drains,"Drain sockets set into the original road",masonry)
	for site:Vector2 in [Vector2(-34.3,-39.2),Vector2(-58.4,-62.2)]:
		for side in [-1,1]:
			var sign_value:=float(side)
			tactile_corner(Vector2(6.09*sign_value,site.x),-1)
			tactile_corner(Vector2(6.09*sign_value,site.y),1)

func Sunwalk(band:int,side:int) -> Color:
	if band==0 and side>0: return Color("#cfa183")
	if band>=3:return Color("#a09684")
	return SILL_CREAM

func tactile_corner(q:Vector2,direction:int) -> void:
	var ramp:=batch_stream()
	var slabs:=batch_stream()
	var d:=float(direction)
	# Grade comes down from the real 12 cm curb. It joins at the curb's
	# end face, not half a metre away on the roadway.
	var tip_z:=q.y-.035*d
	var tail_z:=q.y+1.14*d
	var width:=.89
	var a:=Vector3(q.x-width,.128,tip_z)
	var b:=Vector3(q.x+width,.128,tip_z)
	var c:=Vector3(q.x+width,-.024,tail_z)
	var e:=Vector3(q.x-width,-.024,tail_z)
	if direction<0:uv_quads(ramp,b,a,e,c,WALK_GRAY)
	else:uv_quads(ramp,a,b,c,e,WALK_GRAY)
	var middle_z:=lerpf(tip_z,tail_z,.61)
	var middle_y:=lerpf(.128,-.024,.61)+.005
	uv_quads(slabs,Vector3(q.x-width*.7,middle_y,middle_z),Vector3(q.x+width*.7,middle_y,middle_z),
		Vector3(q.x+width*.7,.021,lerpf(tip_z,tail_z,.72)),Vector3(q.x-width*.7,.021,lerpf(tip_z,tail_z,.72)),SUN_TRIM.darkened(.13))
	node_mesh(ramp,"Ramp physically joined to the original sidewalk",masonry,true)
	node_mesh(slabs,"Tactile warning at the crossing",masonry)

func frontage(spec:Array) -> void:
	var site:Vector2=spec[0]
	var width:float=spec[1]
	var top:float=spec[2]
	var mode:int=spec[3]
	var tone:Color=spec[4]
	var copy:String=spec[5]
	var yaw:=-PI*.5 if site.x>0. else PI*.5
	var frame:=Transform3D(Basis(Vector3.UP,yaw),Vector3(site.x,0,site.y))
	# Existing windows and fire escapes remain. New pieces deliberately
	# terminate under the original first-floor sills.
	if mode in [0,1,2]:
		var ink:=SHOP_BLUE if mode==0 else (PLUM if mode==1 else OLIVE)
		var cover:=4.7 if mode==0 else (3.85 if mode==1 else 4.30)
		var badge:=frame*Vector3(-width*.39,3.19,.29)
		box(badge,Vector3(.58,.58,.07),ink,yaw,true,160.)
		label(["01","03","07"][mode],badge+frame.basis.z*.046,.140,yaw)
		for i in [-1,1]:
			var side:=float(i)
			var pier:=frame*Vector3(side*(minf(width*.44,3.72)),1.44,.075)
			box(pier,Vector3(.64,2.88,.21),tone,yaw)
			box(pier+Vector3.UP*1.41,Vector3(.78,.22,.33),SILL_CREAM,yaw)
			box(frame*Vector3(side*(cover*.5-.19),3.27,.766),Vector3(.18,.22,.83),ink,yaw)
		if mode==0:
			var corner_sign:=frame*Vector3(-width*.37,2.33,.23)
			box(corner_sign,Vector3(1.34,.82,.11),OLIVE,yaw)
			label("PANE / LATTE",corner_sign+frame.basis.z*.065,.127,yaw)
		elif mode==1:
			var window:=frame*Vector3(-width*.37,1.18,.151)
			box(window,Vector3(1.32,.22,.44),SILL_CREAM,yaw)
			for i in 3:
				box(frame*Vector3(-width*.37+(float(i)-1.)*.32,.945,.139),Vector3(.065,.34,.31),PLUM,yaw)
		else:
			var slats:=frame*Vector3(width*.37,1.34,.15)
			for i in 11:
				box(slats+Vector3.UP*(float(i-5)*.11),Vector3(1.16,.06,.12),Color("#8b8b82"),yaw,false)
		door_paving(frame,cover+.64,1.00,ink)
	else:
		var inset:=OLIVE if mode==5 else (FADED_PLUM() if mode==3 else SHOP_BLUE)
		var span:=2.65 if mode!=4 else 3.65
		for i in [-1,1]:
			var side:=float(i)
			box(frame*Vector3(side*span*.50,1.33,.152),Vector3(.32,2.67,.33),tone,yaw)
			box(frame*Vector3(side*span*.50,.21,.23),Vector3(.47,.42,.45),SILL_CREAM,yaw)
		box(frame*Vector3(0,2.82,.28),Vector3(span+.23,.23,.64),inset,yaw,true,210.)
		box(frame*Vector3(0,2.60,.29),Vector3(span*.84,.24,.18),inset,yaw)
		label(copy,frame*Vector3(0,2.61,.397),.169,yaw)
		door_paving(frame,span+.65,.79,inset)
		for index in [-1,1]:
			var k:=float(index)
			var x:=k*width*.43
			box(frame*Vector3(x,top*.43,.14),Vector3(.112,top*.79,.165),inset,yaw,true,191.)
			box(frame*Vector3(x,top*.87,.17),Vector3(.27,.29,.21),SILL_CREAM,yaw)
	var wall_cap:=frame*Vector3(0,top-.24,.075)
	box(wall_cap,Vector3(width+.22,.15,.23),tone.lightened(.20),yaw,true,222.)

func FADED_PLUM() -> Color:
	return Color("#806e76")

func door_paving(frame:Transform3D,width:float,depth:float,tone:Color) -> void:
	var apron:=batch_stream()
	var a:=frame*Vector3(-width*.50,.149,.007)
	var b:=frame*Vector3(width*.50,.149,.007)
	var c:=frame*Vector3(width*.50,.141,depth)
	var d:=frame*Vector3(-width*.50,.141,depth)
	uv_quads(apron,a,b,c,d,SILL_CREAM.lerp(tone,.26))
	uv_quads(apron,a+Vector3.UP*.003,b+Vector3.UP*.003,b.lerp(c,.13)+Vector3.UP*.003,a.lerp(d,.13)+Vector3.UP*.003,tone)
	node_mesh(apron,"Threshold ties to the original sidewalk slabs",finish_material(STONE_COURT,Color("#dbd0bf")))

func approach(path:PackedVector3Array,width:float,tone:Color) -> void:
	var apron:=batch_stream()
	for i in range(1,path.size()):
		var first:=path[i-1]
		var last:=path[i]
		var d:=Vector2(last.x-first.x,last.z-first.z).normalized()
		var lateral:=Vector3(-d.y,0,d.x)*width*.5
		uv_quads(apron,first-lateral,last-lateral,last+lateral,first+lateral,
			SILL_CREAM.lerp(tone,.23))
	node_mesh(apron,"Approach returning to the sidewalk",finish_material(STONE_COURT,Color("#e6d9bf")))

func barber() -> void:
	var pos:=Vector3(-15.15,.015,-5.80)
	var dim:=Vector2(7.52,8.20)
	var yaw:=PI*.5
	var frame:=Transform3D(Basis(Vector3.UP,yaw),pos)
	var pale:=Color("#aeac8c")
	var height:=3.58
	solid(pos+Vector3.UP*height*.51,Vector3(dim.y,height,dim.x),0)
	var glass_parts:=batch_stream()
	var original:=glazing
	glazing=glass_parts
	for face in 4:
		var angle:=yaw+PI*.5*float(face)
		var b:=Basis(Vector3.UP,angle)
		var w:=dim.x if face%2==0 else dim.y
		var deep:=dim.y if face%2==0 else dim.x
		var wall:=Transform3D(b,pos+b*Vector3(0,0,deep*.5))
		skin(wall*Vector3(0,height*.50,0.),Vector2(w,height),false,angle,masonry,"Painted plaster with masonry skirting",
			pale,Vector2(w/4.2,1.0))
		box(wall*Vector3(0,.21,.104),Vector3(w+.24,.42,.28),BRICK_HOOD,angle)
		if face==0:
			pane(wall*Vector3(.5,1.33,.15),Vector2(1.38,2.35),angle)
			fit_window(wall,-1.47,1.44,Vector2(2.11,1.54),angle,true)
			box(wall*Vector3(.96,2.57,.66),Vector3(4.01,.19,1.52),SHOP_BLUE,angle)
			box(wall*Vector3(0,3.06,.22),Vector3(4.25,.39,.19),SHOP_BLUE,angle)
			label("BARBIERE DEL CAMPO",wall*Vector3(0,3.06,.33),.199,angle)
			for j in [-.81,2.69]:
				var foot:=wall*Vector3(j,.04,1.34)
				box(foot+Vector3.UP*1.24,Vector3(.13,2.49,.14),SHOP_BLUE,angle)
				solid(foot+Vector3.UP*1.23,Vector3(.13,2.46,.14),angle)
			var door_span:=PackedVector3Array([wall*Vector3(0,.055,2.11),wall*Vector3(0,.12,.33)])
			approach(door_span,3.65,SHOP_BLUE)
			box(wall*Vector3(2.66,1.52,.47),Vector3(.16,.42,.16),SILL_CREAM,angle)
		else:
			fit_window(wall,0.,1.56,Vector2(1.49,1.03),angle,false)
		box(wall*Vector3(0,height-.15,.17),Vector3(w+.23,.24,.40),SILL_CREAM,angle,true,190.)
	for side in [-1,1]:
		var k:=float(side)
		var basis:=frame.basis*Basis(Vector3.RIGHT,k*.24)
		var p:=frame*Vector3(0,height+.50,k*dim.y*.25)
		make_cell("Tiled barber roof",bevel,p,basis.scaled_local(Vector3(dim.x+.67,.21,dim.y*.572)),terra_mat,true,224.,Color.WHITE)
	var gables:=batch_stream()
	for side in [-1.,1.]:
		var a:=frame*Vector3(side*dim.x*.5,height-.035,-dim.y*.50)
		var b:=frame*Vector3(side*dim.x*.5,height-.035,dim.y*.50)
		var c:=frame*Vector3(side*dim.x*.5,height+1.01,0.)
		uv_quads(gables,a,b,c,c,pale)
	node_mesh(gables,"Closed timber-framed gables under the roof",masonry)
	glazing=original
	node_mesh(glass_parts,"Glazing in the barber entrance",glass_mat)
	for key in surface_batches:
		var surface:Dictionary=surface_batches[key]
		node_mesh(surface.stream,surface.label,surface.material)

func basket_threshold() -> void:
	var apron:=batch_stream()
	uv_quads(apron,Vector3(-5.95,.139,-15.86),Vector3(-7.91,.083,-15.86),
		Vector3(-7.91,.081,-18.28),Vector3(-5.95,.139,-18.28),SUN_TRIM.lightened(.08))
	node_mesh(apron,"Paving ramp into the existing basket gate",finish_material(STONE_COURT,Color("#d7cabe")))
	for k in [-1,1]:
		var z:float=-17.07+float(k)*1.69
		box(Vector3(-7.11,.105,z),Vector3(1.29,.17,.34),SILL_CREAM)
		box(Vector3(-7.55,.37,z),Vector3(.56,.71,.22),SHOP_BLUE)
	box(Vector3(-6.48,2.84,-17.07),Vector3(.24,.25,2.72),SHOP_BLUE)
	label("VIA DEL CAMPO",Vector3(-6.351,2.845,-17.07),.19,PI*.5)

func court_shelter() -> void:
	# Two bays inside the fence. They use the setback outside the marked
	# court, not the sidewalk and not the gate swing.
	var sky:=batch_stream()
	for center_z in [-23.25,-28.70]:
		var root:=Vector3(-8.04,.04,center_z)
		for j in [-1,1]:
			for side in [-1,1]:
				var foot:=root+Vector3(.79*float(side),0.,2.15*float(j))
				box(foot+Vector3.UP*1.41,Vector3(.125,2.82,.14),SHOP_BLUE)
				solid(foot+Vector3.UP*1.41,Vector3(.127,2.82,.14))
		var roof_tint:=SHOP_BLUE if center_z>-25. else Color("#76867b")
		var near:=root+Vector3(1.02,2.97,2.34)
		var far:=root+Vector3(-1.11,2.76,-2.34)
		uv_quads(sky,near,Vector3(far.x,far.y,near.z),far,Vector3(near.x,near.y,far.z),roof_tint)
		for x in [-1,1]:
			box(root+Vector3(float(x)*.94,2.83 if x<0 else 2.98,0),
				Vector3(.14,.20,4.78),SILL_CREAM)
		box(root+Vector3(-.14,.42,0),Vector3(.43,.17,3.02),BRICK_HOOD)
		for j in [-1,1]:
			var foot:=root+Vector3(-.14,.19,float(j)*1.12)
			box(foot,Vector3(.42,.38,.26),CORE)
		solid(root+Vector3(-.14,.25,0),Vector3(.46,.51,3.04))
	node_mesh(sky,"Two shade canopies inside the original court fence",masonry)
	var p:=Vector3(-7.93,.069,-11.94)
	box(p+Vector3.UP*.17,Vector3(1.14,.34,.92),BRICK_HOOD)
	solid(p+Vector3.UP*.17,Vector3(1.14,.34,.92))
	prop("maple_05",p+Vector3.UP*.33,Vector3(5.2,6.42,5.08),.39,true,166.)
	solid(p+Vector3.UP*1.08,Vector3(.32,1.49,.31))

func pocket_steps() -> void:
	var root:=Vector3(-12.29,.032,-37.72)
	var pad:=batch_stream()
	uv_quads(pad,root+Vector3(-3.66,.08,-1.58),root+Vector3(3.79,.08,-1.58),
		root+Vector3(3.79,.08,1.49),root+Vector3(-3.66,.08,1.49),SILL_CREAM)
	node_mesh(pad,"Shared stoop after the basketball court",masonry)
	for j in [-1,1]:
		var pos:=root+Vector3(float(j)*2.92,0.,-.91)
		box(pos+Vector3.UP*1.4,Vector3(.162,2.82,.18),OLIVE)
		solid(pos+Vector3.UP*1.40,Vector3(.162,2.82,.18))
	box(root+Vector3(0,2.81,-.77),Vector3(6.32,.18,.24),OLIVE)
	for i in 13:
		box(root+Vector3((float(i)-6.)*.475,2.91,-.054),Vector3(.21,.16,2.13),Color("#a58a69"))
	box(root+Vector3(-.64,.37,-.81),Vector3(3.12,.15,.58),BRICK_HOOD)
	solid(root+Vector3(-.64,.26,-.81),Vector3(3.12,.52,.58))

func street_crowns() -> void:
	# Leave the smaller houses low; the commercial corner has a raised
	# parapet and service lantern, not the same flat copied roof.
	var centre:=Vector3(11.62,9.42,-14.05)
	box(centre+Vector3.UP*.43,Vector3(4.4,.91,4.85),Color("#c79b70"),0.,true,230.)
	box(centre+Vector3.UP*.90,Vector3(4.69,.195,5.08),SHOP_BLUE,0.,true,227.)
	for j in 3:
		box(centre+Vector3(-2.218,.46,(float(j)-1.)*1.35),Vector3(.044,.27,.87),CORE,0.,true,188.)
	var back:=Vector3(11.74,9.495,-19.45)
	box(back,Vector3(6.08,.27,2.06),SILL_CREAM,0.,true,208.)
	var courtyard:=Vector3(-13.65,7.26,-45.42)
	box(courtyard+Vector3.UP*.41,Vector3(3.2,.83,4.25),Color("#b19d80"),0.,true,206.)
	box(courtyard+Vector3.UP*.83,Vector3(3.52,.184,4.43),OLIVE,0.,true,208.)
	for j in [-1,1]:
		var root:=Vector3(-17.23,.019,-48.50+float(j)*4.89)
		box(root+Vector3.UP*.23,Vector3(1.29,.46,3.98),BRICK_HOOD)
		solid(root+Vector3.UP*.23,Vector3(1.29,.46,3.98))
		for p in 5:
			var q:=root+Vector3(.02,.46,(float(p)-2.)*.71)
			prop("flowering_low" if p%2 else "hedge_broad",q,Vector3(1.01,.54,1.49),float(p)*.71)

func planter_garden(p:Vector3,dims:Vector2,style:int,_mobile:bool) -> void:
	box(p+Vector3.UP*.23,Vector3(dims.x,.46,dims.y),BRICK_HOOD if style!=2 else SILL_CREAM)
	solid(p+Vector3.UP*.23,Vector3(dims.x,.46,dims.y))
	box(p+Vector3.UP*.47,Vector3(dims.x-.17,.078,dims.y-.18),OLIVE)
	for i in 4:
		var q:=p+Vector3((float(i)-1.5)*dims.x*.22,.49,.02)
		prop("flowering_low" if i%2==0 else "hedge_broad",q,Vector3(dims.x*.24,.60,dims.y*.81),float(i)*.53)
