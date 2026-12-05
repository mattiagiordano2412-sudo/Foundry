extends "res://scripts/island/marina_art_edge.gd"
## Build 61 artwork: permanent finishes and purpose-built fixtures around the
## exact build-60 blocks. The backbone, entrances and wall colliders stay.
const INK61 := Color("#343c41")
const LIME61 := Color("#c8bba2")
const WALNUT61 := Color("#533a2e")
const COPPER61 := Color("#906349")
const LAUREL61 := Color("#526f67")
const BRASS61 := Color("#b89054")
const CERAMIC61 := preload("res://assets/environment/art_marina/ceramic.jpg")
const TILE61 := preload("res://assets/environment/art_marina/court-stone.jpg")
var contracts:Array[Dictionary] = []
var facade_mounts:=0

static func attach(region:Node3D,mobile:bool)->void:
	var art:=new()
	art.land=region
	region.add_child(art)
	art.begin("StreetArtNight",mobile)
	art.setup_mats()
	art.east_service()
	art.valle_sidehouse()
	art.marina_sailmaker()
	art.marina_shop_base()
	art.marina_joinery()
	art.set_meta("street_art_61",art.contracts)
	art.set_meta("street_art_mounts_61",art.facade_mounts)
	art.finish()

func align(q:Vector2,yaw:float,lift:=.0)->Transform3D:
	var pos:Vector3=land.at(q)
	pos.y+=lift
	return Transform3D(Basis(Vector3.UP,yaw),pos)

func face(t:Transform3D,x:float,z:float,dir:float)->Transform3D:
	return t*Transform3D(Basis(Vector3.UP,dir),Vector3(x,0,z))

func mount(t:Transform3D,p:Vector3,dim:Vector3,tone:Color,shadow:=true)->void:
	box(t*p,dim,tone,t.basis.get_euler().y,shadow,145.)
	facade_mounts+=1

func item_p(p:Vector2,radius:float)->bool:
	return land.ground(p)>.2 and not land.is_road_lane(p,radius)

func face_pilaster(t:Transform3D,x:float,height:float,tone:Color)->void:
	mount(t,Vector3(x,height*.5,.087),Vector3(.28,height,.20),tone)
	mount(t,Vector3(x,.26,.115),Vector3(.37,.45,.26),tone.darkened(.11))
	mount(t,Vector3(x,height-.17,.13),Vector3(.36,.23,.28),tone.lightened(.11))

func metal_door(t:Transform3D,x:float,width:float,h:float,shade:Color,index:int)->void:
	# Two nested levels leave a real shadow reveal without a hole in a wall.
	mount(t,Vector3(x,h*.5+.14,.077),Vector3(width+.22,h+.21,.13),INK61)
	mount(t,Vector3(x,h*.5+.14,.128),Vector3(width,h,.12),shade)
	mount(t,Vector3(x,.12,.19),Vector3(width+.21,.145,.31),INK61.lightened(.28))
	mount(t,Vector3(x,h+.18,.20),Vector3(width+.36,.119,.32),LIME61.darkened(.24))
	mount(t,Vector3(x,h+.55,.39),Vector3(width+.27,.14,.56),shade.darkened(.26))
	for vx in [-1,1]:
		var px:=x+float(vx)*(width*.50-.08)
		rail(t*Vector3(px,h+.52,.57),t*Vector3(px,h+.20,.17),.062,INK61)
	mount(t,Vector3(x,h+.28,.34),Vector3(.26,.108,.13),BRASS61.lightened(.20),false)
	for rail in [-1,1]:
		mount(t,Vector3(x+float(rail)*(width*.5-.07),h*.5+.13,.197),Vector3(.065,h-.10,.086),shade.lightened(.24))
	for vane in range(1,10):
		mount(t,Vector3(x,.21+float(vane)*h*.092,.183),Vector3(width-.17,.032,.066),shade.darkened(.22),false)
	mount(t,Vector3(x-width*.24,h+.42,.12),Vector3(width*.48,.18,.073),INK61)
	for j in 3:
		mount(t,Vector3(x-width*.38+float(j)*.16,h+.42,.166),Vector3(.06,.069,.018),BRASS61.lightened(float((j+index)%3)*.10),false)

func util_pipe(t:Transform3D,x:float,h:float,tone:Color)->void:
	var yaw:=t.basis.get_euler().y
	barrel(t*Vector3(x,h*.5+.33,.27),Vector3(.082,h*.5,.082),tone)
	for y in [.54,1.18,h+.25]:
		mount(t,Vector3(x,y,.15),Vector3(.14,.060,.24),INK61)
	barrel(t*Vector3(x,.35,.32),Vector3(.082,.135,.082),tone)
	var ft:=t*Vector3(x,0,.49)
	var q:=Vector2(ft.x,ft.z)
	if not item_p(q,.10):return
	var ground:Vector3=land.at(q)
	ground.y+=.159
	box(ground,Vector3(.30,.028,.33),INK61,yaw,false)
	for i in 4:
		var shift:=t.basis*Vector3(-.096+float(i)*.063,.017,0)
		box(ground+shift,Vector3(.021,.012,.27),tone.lightened(.19),yaw,false)

func east_service()->void:
	var main:=align(Vector2(845.4648,166.4651),-1.811118)
	var east_facade:=face(main,0,-7.246,PI)
	# Original small personnel door is kept at the far end of this wall.
	for i in 3:
		var u:float=[-3.35,-.10,3.15][i]
		metal_door(east_facade,u,2.38,2.14,[LAUREL61,Color("#6b7371"),Color("#7d6a53")][i],i)
	for u in [-4.80,-1.69,1.50,4.76]:
		face_pilaster(east_facade,float(u),2.88,Color("#89918a").darkened(.13))
	mount(east_facade,Vector3(0,2.94,.119),Vector3(9.71,.16,.29),LIME61.darkened(.28))
	mount(east_facade,Vector3(0,.35,.034),Vector3(9.75,.39,.066),INK61.lightened(.24))
	util_pipe(east_facade,5.49,3.03,Color("#646c65"))
	var ret:=face(main,-6.91,0,-PI*.5)
	for u in [-4.42,-.50,3.89]:
		var color:=Color("#74857b").lightened(float(posmod(roundi(u*10.),3))*.055)
		mount(ret,Vector3(float(u),.92,.074),Vector3(1.48,1.40,.142),color)
		mount(ret,Vector3(float(u),1.52,.149),Vector3(1.54,.102,.218),INK61)
		for j in 5:
			mount(ret,Vector3(float(u),.40+float(j)*.13,.151),Vector3(1.26,.041,.046),INK61.lightened(.16),false)
	util_pipe(ret,-5.80,2.96,Color("#798477"))
	contracts.append({"name":"Fronte di servizio est","point":main.origin,"mounts":facade_mounts,"kind":"service"})

func valle_sidehouse()->void:
	var main:=align(Vector2(123.8614,373.7018),-3.106507)
	var side:=face(main,6.886,0,PI*.5)
	var prior:=facade_mounts
	metal_door(side,-5.83,2.90,2.11,Color("#74574a"),2)
	metal_door(side,5.34,2.90,2.11,Color("#70858a"),1)
	for u in [-8.03,-3.86,3.48,7.83]:
		face_pilaster(side,float(u),2.86,Color("#c6a889"))
	mount(side,Vector3(0,2.97,.099),Vector3(17.80,.151,.239),Color("#c1a17f"))
	mount(side,Vector3(0,.36,.038),Vector3(18.10,.42,.070),Color("#766458"))
	util_pipe(side,8.52,2.93,Color("#7a766b"))
	var front:=face(main,0,10.18,0.)
	# Preserve existing street windows and access. A base band plus frame caps
	# defines the grade without making false doors across the active frontage.
	for u in [-5.91,5.91]:
		face_pilaster(front,float(u),2.83,Color("#b79778"))
	mount(front,Vector3(0,.26,.018),Vector3(12.12,.24,.055),Color("#8e7768"))
	mount(front,Vector3(0,2.93,.107),Vector3(12.08,.14,.275),Color("#c1a17f"))
	for bed in [Vector2(113.6,371.1),Vector2(113.9,379.4)]:
		bounded_bed(bed,Vector2(1.17,4.7),.02)
	contracts.append({"name":"Officine della Valle","point":main.origin,"mounts":facade_mounts-prior,"kind":"brick"})

func bounded_bed(q:Vector2,dims:Vector2,yaw:float)->void:
	if not item_p(q,1.0):return
	var t:=align(q,yaw,.12)
	mount(t,Vector3(0,.18,0),Vector3(dims.x,.36,dims.y),LIME61.darkened(.27))
	mount(t,Vector3(0,.365,0),Vector3(dims.x-.16,.045,dims.y-.18),Color("#605346"),false)
	for end in [-1,1]:
		var site:=t*Vector3(0,.38,float(end)*(dims.y*.5-.38))
		prop("shore_bloom",site,Vector3(.66,.65,.82),.9*float(end),false,105.)
	for i in 4:
		var site:=t*Vector3(0,.38,-dims.y*.31+float(i)*dims.y*.185)
		prop("shore_leaf" if i%2==0 else "ground_body",site,Vector3(.69,.46+float(i%2)*.21,.77),float(i)*.78,false,105.)

func veranda_lamp(t:Transform3D,x:float,h:float)->void:
	var y:=t.basis.get_euler().y
	mount(t,Vector3(x,h,.13),Vector3(.105,.18,.228),INK61)
	mount(t,Vector3(x,h+.08,.28),Vector3(.29,.067,.21),INK61)
	barrel(t*Vector3(x,h-.04,.27),Vector3(.19,.084,.162),Color("#dca465"),false)
	mount(t,Vector3(x,h-.115,.275),Vector3(.218,.044,.18),INK61)
	rail(t*Vector3(x-.10,h+.02,.325),t*Vector3(x-.10,h-.10,.325),.023,INK61)
	rail(t*Vector3(x+.10,h+.02,.325),t*Vector3(x+.10,h-.10,.325),.023,INK61)

func marina_sailmaker()->void:
	var main:=align(Vector2(1365.80,1137.52),-PI*.5,.39)
	var broad:=face(main,0,4.74,0.)
	var prior:=facade_mounts
	for x in [-4.4,-1.52,1.52,4.40]:
		face_pilaster(broad,float(x),2.64,Color("#b1c0ae"))
	mount(broad,Vector3(0,.365,.095),Vector3(9.76,.43,.075),Color("#618e87"))
	mount(broad,Vector3(0,.58,.13),Vector3(9.80,.060,.135),LIME61)
	for x in [-4.02,-1.59,1.59,4.02]:
		veranda_lamp(broad,float(x),2.78)
	mount(broad,Vector3(0,2.95,.187),Vector3(10.31,.16,.36),COPPER61)
	for joist in 11:
		mount(broad,Vector3(-4.65+float(joist)*.93,2.89,.36),Vector3(.11,.12,.43),WALNUT61)
	var d:=face(main,5.35,0,PI*.5)
	util_pipe(d,3.22,3.37,Color("#657f7a"))
	mount(d,Vector3(0,.24,.072),Vector3(9.20,.31,.093),Color("#648780"))
	mount(d,Vector3(0,.402,.104),Vector3(9.20,.053,.134),LIME61)
	contracts.append({"name":"Veleria di Ponente","point":main.origin,"mounts":facade_mounts-prior,"kind":"coast"})

func marina_shop_base()->void:
	var main:=align(Vector2(1365.9169,1154.4435),.62,.12)
	var prior:=facade_mounts
	# Use the mesh's visible extents, not the inset collision proxy.
	shop_return(face(main,0,6.17,0.),13.85)
	shop_return(face(main,-7.30,0,-PI*.5),11.75)
	contracts.append({"name":"Botteghe della Marina","point":main.origin,"mounts":facade_mounts-prior,"kind":"harbor-retail"})

func shop_return(view:Transform3D,width:float)->void:
	for u in [-.44,-.16,.16,.44]:
		face_pilaster(view,width*float(u),2.73,Color("#c99173"))
	mount(view,Vector3(0,.27,.075),Vector3(width*.93,.25,.13),Color("#8c9d91"))
	mount(view,Vector3(0,2.83,.115),Vector3(width*.93,.15,.22),Color("#dbc3a3"))
	for bay in [-.303,0.,.303]:
		var u:=float(bay)*width
		for rib in 9:
			var piece_width:=width*.025
			var x:=u-piece_width*4.+float(rib)*piece_width
			var textile:=LIME61 if rib%2==0 else LAUREL61.lightened(.22)
			mount(view,Vector3(x,2.58,.47),Vector3(piece_width+.002,.092,.70),textile,false)
			mount(view,Vector3(x,2.51,.817),Vector3(piece_width+.002,.18,.088),textile,false)
		rail(view*Vector3(u-width*.098,2.55,.69),view*Vector3(u-width*.098,2.20,.155),.061,INK61)
		rail(view*Vector3(u+width*.098,2.55,.69),view*Vector3(u+width*.098,2.20,.155),.061,INK61)
	for u in [-.455,-.153,.153,.455]:
		veranda_lamp(view,width*float(u),2.20)

func marina_joinery()->void:
	# Public square furnishing runs down the margins only. Clear passages
	# stay on the pre-existing routes and new continuous shore junction.
	var prior:=facade_mounts
	for row in [
		[Vector2(1347.5,1182.2),-.17,0],
		[Vector2(1354.2,1183.25),-.19,0],
		[Vector2(1377.5,1175.65),-.43,1],
		[Vector2(1382.7,1173.51),-.42,1]
	]:
		var q:Vector2=row[0]
		if not item_p(q,1.12):continue
		var t:=align(q,float(row[1]),.227)
		if int(row[2])==0:
			mount(t,Vector3(0,.12,0),Vector3(1.95,.24,.53),LIME61.darkened(.20))
			mount(t,Vector3(0,.34,0),Vector3(1.80,.10,.46),WALNUT61)
			for i in 5:
				mount(t,Vector3(0,.40,-.19+float(i)*.094),Vector3(1.83,.061,.071),COPPER61.lightened(float(i)*.035))
		else:
			mount(t,Vector3(0,.13,0),Vector3(.42,.25,.42),LIME61.darkened(.13))
			barrel(t*Vector3(0,.46,0),Vector3(.13,.31,.13),LAUREL61)
			barrel(t*Vector3(0,.76,0),Vector3(.18,.045,.18),BRASS61)
	contracts.append({"name":"Arredo della Terrazza","point":Vector3(1358,1.63,1175),"mounts":facade_mounts-prior,"kind":"public"})
