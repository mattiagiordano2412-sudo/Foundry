extends "res://scripts/island/county_places.gd"
## Connect everyday working streets to places with visible use. The original
## warehouse strips, roads, parking and stage corners remain where they are.
const DOCK_GATE := Vector2(-1407,-812.6)
const DEPOT_GATE := Vector2(-568.8,459.0)
const STUDIO_GATE := Vector2(231.5,689.2)
const TILE := Color("#9e9889")
const HEMLOCK := Color("#7d6b62")
const APRON := Color("#888276")

static func connect_workfronts(land: Node3D,mobile: bool) -> void:
	for entry in [[DOCK_GATE,"Dock","dock_gate"],[DEPOT_GATE,"Depot","rail_depot"],[STUDIO_GATE,"Studios","studio_edge"]]:
		var work := new()
		land.add_child(work)
		work.global_position=land.to_global(land.at(entry[0]))
		work.begin("Transit"+str(entry[1])+"_District_Atelier",mobile)
		work.call(entry[2],land)
		work.finish()

func surface_loop(land: Node3D,raw: Array[Vector2],wide: float,skin: Color,band: Color) -> void:
	var route: Array[Vector3]=[]
	for p: Vector2 in raw:
		route.append(to_local(land.to_global(land.at(p)))+Vector3.UP*.167)
	walking_link(route,wide,skin,band)

func lane_color(t: Transform3D,x: float,z: float,tone: Color) -> void:
	ground_tile(t,Vector3(x,.052,z),Vector2(.11,.74),tone)
	ground_tile(t,Vector3(x,.060,z),Vector2(.71,.102),tone)

func dock_gate(land: Node3D) -> void:
	var t:=Transform3D(Basis(Vector3.UP,-PI*.5),Vector3.UP*.125)
	var pale:=Color("#bcad93")
	var copper:=Color("#754e39")
	var petrol:=Color("#537273")
	for j in 17:
		for i in 12:
			var pad := Vector3((j-8)*.81,.043,(i-5.5)*.81)
			ground_tile(t,pad,Vector2(.799,.794),TILE.lightened(float((j*9+i*19)%7)*.026))
	# Three deep bays are open at ground, housed under separate brick piers.
	for x in [-6.25,-2.16,2.16,6.25]:
		for z in [-3.02,3.24]:
			block(t,Vector3(x,1.51,z),Vector3(.32,3.02,.37),copper,true)
			block(t,Vector3(x,.315,z),Vector3(.52,.63,.54),pale)
			block(t,Vector3(x,2.96,z),Vector3(.53,.21,.56),pale)
		block(t,Vector3(x,3.16,0),Vector3(.23,.23,7.15),copper)
		rail(t*Vector3(x,2.69,3.21),t*Vector3(x,3.13,2.50),.15,copper)
	for side in [-1,1]:
		var z: float = 3.28*side
		block(t,Vector3(0,3.29,z),Vector3(13.44,.37,.31),petrol)
		for j in 10:
			var x: float=(j-4.5)*1.32
			block(t,Vector3(x,3.26,z+float(side)*.18),Vector3(.56,.066,.059),pale)
	silo_roof(t,13.50,7.2,3.43,Color("#687e77"))
	for side in [-1,1]:
		var x:=4.47*float(side)
		block(t,Vector3(x,1.54,-2.02),Vector3(2.40,3.08,.22),petrol,true)
		block(t,Vector3(x,3.12,-2.02),Vector3(2.51,.14,.29),pale)
		block(t,Vector3(x,.55,-1.03),Vector3(2.0,1.10,1.01),pale,true)
		block(t,Vector3(x,1.14,-1.03),Vector3(2.21,.16,1.24),copper)
		for peg in [-1,0,1]:
			block(t,Vector3(x+float(peg)*.49,1.22,-1.09),Vector3(.53,.095,.64),HEMLOCK)
		block(t,Vector3(x,1.94,.37),Vector3(1.37,1.12,.15),pale)
		for j in 4:
			block(t,Vector3(x,2.24-float(j)*.187,.456),Vector3(.91,.028,.017),petrol)
	paint_label(t,"BANCHINA NORD",Vector3(0,3.32,3.468),.26,pale)
	paint_label(t,"MESSAGGERIA  /  MAPPA DEI MOLI",Vector3(0,3.31,-3.48),.17,pale)
	var approach: Array[Vector2] = [Vector2(-1414.3,-802.4),Vector2(-1413.3,-808.1),Vector2(-1411.2,-812.6)]
	surface_loop(land,approach,2.63,APRON,pale)
	new_traversable.append([t*Vector3(0,.27,3.88),t*Vector3(0,.27,-3.88)])
	people_route(8,"Messaggeria della banchina",t*Vector3(0,0,-2.65),t*Vector3(0,0,2.88),.61,[0,1,2],[8,10,12,17],3)
	land.day_night_lamp_points.append(land.to_local(to_global(t*Vector3(.0,3.32,.24))))
	land.record("Banchina Nord con passaggio sotto il portico",&"struttura",land.to_local(to_global(t.origin)))
	authored["Banchina Nord"]=1
	dock_craft64(land,t)

# Timber, net repair and packed freight live at the old counter bays.
# Leave the original central crosscut and deck colliders completely alone.
func dock_craft64(land:Node3D,t:Transform3D) -> void:
	var wood:=Color("#79503b")
	var bright:=Color("#a2734e")
	var steel:=Color("#425757")
	var bone:=Color("#d0c0a0")
	var brass:=Color("#cc9f63")
	var glaze:=Color("#e2bc78")
	for x:float in [-6.25,-2.16,2.16,6.25]:
		for z:float in [-3.02,3.24]:
			block(t,Vector3(x,.12,z),Vector3(.65,.24,.65),bone.darkened(.25))
			for f:float in [-1.,1.]:
				block(t,Vector3(x+f*.171,1.78,z),Vector3(.047,2.38,.32),wood.lightened(.09))
				block(t,Vector3(x,1.88,z+f*.193),Vector3(.31,2.03,.022),bright.darkened(.12))
			block(t,Vector3(x,2.86,z),Vector3(.49,.11,.51),steel)
			for f:float in [-1.,1.]:
				block(t,Vector3(x+f*.153,2.86,z+.263),Vector3(.064,.061,.049),brass)
			var into:float=1. if z<0. else -1.
			rail(t*Vector3(x,2.63,z),t*Vector3(x,3.12,z+into*.96),.146,bright)
	for z:float in [-2.34,0.,2.34]:
		for f:float in [-1.,1.]:
			rail(t*Vector3(0,4.03,z),t*Vector3(f*6.48,3.36,z),.126,bright)
		block(t,Vector3(0,3.29,z),Vector3(12.70,.12,.105),wood)
	for z:float in [-3.61,3.61]:
		for f:float in [-1.,1.]:
			rail(t*Vector3(0,4.24,z),t*Vector3(6.86*f,3.38,z),.17,steel)
			rail(t*Vector3(0,4.14,z),t*Vector3(6.65*f,3.31,z),.065,bright)
	var pendant:=TorusMesh.new()
	pendant.inner_radius=.107
	pendant.outer_radius=.203
	pendant.rings=18
	pendant.ring_segments=8
	for x:float in [-4.40,0.,4.43]:
		var z:float=.29 if x==0. else .84
		rail(t*Vector3(x,3.24,z),t*Vector3(x,2.93,z),.040,steel)
		block(t,Vector3(x,2.92,z),Vector3(.47,.106,.38),steel)
		block(t,Vector3(x,2.855,z),Vector3(.335,.032,.268),glaze)
	for f:float in [-1.,1.]:
		var x:=f*4.47
		for y:float in [1.61,2.22]:
			block(t,Vector3(x,y,-1.761),Vector3(1.99,.092,.35),bright)
		for j in 4:
			var d:=x+(float(j)-1.50)*.425
			block(t,Vector3(d,1.80,-1.75),Vector3(.27,.28,.27),[bone,bright,steel,brass][j])
			block(t,Vector3(d,1.92,-1.599),Vector3(.22,.060,.035),bone)
		for j in [-1,0,1]:
			var pos:=t*Vector3(x+float(j)*.54,2.45,-1.61)
			make_cell("DockRope",pendant,pos,t.basis*Basis(Vector3.RIGHT,PI*.5),
				paint_batch(),false,94.0,brass.darkened(.11*float(j+1)))
		# Hardware stays inside the plan of the existing storage-counter bay.
		for i in 6:
			var u:=x+(float(i)-2.5)*.31
			block(t,Vector3(u,.72,-.50),Vector3(.048,.69,.048),steel)
		for y:float in [.45,.68,.91]:
			block(t,Vector3(x,y,-.49),Vector3(1.78,.044,.046),steel)
		for i in 3:
			var u:=x+(float(i)-1.)*.53
			block(t,Vector3(u,1.17,-.496),Vector3(.23,.085,.059),bronze64(i))
			block(t,Vector3(u,1.294,-.98),Vector3(.38,.21,.28),[Color("#a76448"),Color("#4b6b66"),Color("#887b5c")][i])
	# Apron plates follow the existing grade. Horizontal recess is purely visual.
	var slab_count:=0
	for z_index in range(-10,11):
		for x_index in range(-11,12):
			if z_index>8 and abs(x_index)>7: continue
			if z_index< -7 and abs(x_index)>8: continue
			if abs(z_index)<=5 and abs(x_index)<=8: continue
			var p:=t*Vector3(float(x_index)*.78,0,float(z_index)*.77)
			var rel:Vector3=land.to_local(to_global(p))
			var q:=Vector2(rel.x,rel.z)
			if land.is_road_lane(q,.45) or land.ground(q)<-.85: continue
			var anchor:Vector3=to_local(land.to_global(land.at(q)))
			var edge:bool=absi(z_index) in [8,10] or absi(x_index)==11
			var band:=Color("#c3b298").lerp(TILE,.52+float(posmod(x_index*7+z_index,4))*.071)
			if edge:band=band.darkened(.16)
			plate("Paved harbor apron",anchor+Vector3.UP*.184,Vector2(.764,.756),band,t.basis.get_euler().y)
			if edge and posmod(x_index+z_index,3)==0:
				plate("Maintenance apron contrast ties",anchor+Vector3.UP*.189,Vector2(.169,.77),bone.darkened(.20),t.basis.get_euler().y)
			slab_count+=1
	for z_index in range(-21,22):
		var z:=float(z_index)*.245
		var q:=Vector3(1.58,.083,z)
		if absf(z)>3.9:
			var local:Vector3=land.to_local(to_global(t*q))
			if land.is_road_lane(Vector2(local.x,local.z),.45): continue
		ground_tile(t,q,Vector2(.171,.252),steel.darkened(.16))
		ground_tile(t,q+Vector3.UP*.004,Vector2(.123,.069),steel.lightened(.25))
	# Sectioned cobble band near the loading end. Protect the port canopy
	# footing, approaching walkway and right-of-way from taller objects.
	for row in [[-8.7,2.38],[8.55,4.91],[6.98,-6.54]]:
		var center:=t*Vector3(float(row[0]),0,float(row[1]))
		var point:Vector3=land.to_local(to_global(center))
		var q:=Vector2(point.x,point.z)
		if land.is_road_lane(q,2.1) or land.ground(q)<-.85:continue
		center=to_local(land.to_global(land.at(q)))
		var bed:=Transform3D(t.basis,center)
		block(bed,Vector3(0,.175,0),Vector3(1.84,.43,.88),bone.darkened(.37))
		block(bed,Vector3(0,.392,0),Vector3(1.91,.08,.97),bone.darkened(.18))
		block(bed,Vector3(0,.438,0),Vector3(1.69,.023,.76),Color("#77745d"))
		for j in 4:
			prop("shore_leaf" if j%2==0 else "flowers_gold",bed*Vector3((float(j)-1.5)*.42,.435,0),
				Vector3(.56,.52,.47),t.basis.get_euler().y+j*.56)
	set_meta("dock_apron64",slab_count)
	set_meta("dock_rigging64",6)

func bronze64(i:int) -> Color:
	return [Color("#ac8563"),Color("#a06d55"),Color("#b3916f")][i]

func rail_depot(land: Node3D) -> void:
	var t:=Transform3D(Basis(Vector3.UP,PI*.5),Vector3.UP*.10)
	var moss:=Color("#6b7165")
	var valve:=Color("#6e4a40")
	for i in 22:
		for j in 12:
			ground_tile(t,Vector3((i-10.5)*.66,.047,(j-5.5)*.68),Vector2(.639,.662),APRON.lightened(float((i*3+j*41)%8)*.021))
	var width := 13.9
	var depth := 7.7
	opening(t,-width*.50,width*.50,3.32,depth*.50,3.52,moss,SILL)
	var rear:=Transform3D(t.basis*Basis(Vector3.UP,PI),t*Vector3(0,0,-depth*.50))
	opening(rear,-width*.50,width*.50,3.32,0,3.52,moss,SILL)
	for side in [-1,1]:
		var wall := Transform3D(t.basis*Basis(Vector3.UP,PI*.5*float(side)),t*Vector3(width*.50*float(side),0,0))
		glazewall(wall,0,0,depth,3.52,moss,SHADE)
	block(t,Vector3(0,3.56,0),Vector3(width+.68,.21,depth+.57),ROOF)
	for x in [-4.56,4.56]:
		block(t,Vector3(x,4.03,-.20),Vector3(2.71,.78,3.97),SHADE)
		block(t,Vector3(x,4.47,-.20),Vector3(2.92,.17,4.21),ROOF)
		block(t,Vector3(x,4.12,1.79),Vector3(2.49,.42,.12),GLASS_WARM)
		for d in [-2.,2.]:
			block(t,Vector3(x,.69,d),Vector3(2.59,1.38,1.21),valve,true)
			block(t,Vector3(x,1.44,d),Vector3(2.77,.16,1.37),SILL)
			for i in 3:
				block(t,Vector3(x-1.0+i*.96,1.55,d),Vector3(.55,.14,.76),moss)
		for j in [-1,1]:
			rail(t*Vector3(x,3.26,j*4.4),t*Vector3(x,3.01,j*5.2),.136,ROOF)
		ground_tile(t,Vector3(x,.079,4.75),Vector2(2.7,.83),valve)
	block(t,Vector3(0,2.88,4.15),Vector3(5.85,.30,.15),valve)
	paint_label(t,"DEPOSITO  /  ATRIO DEI TURNISTI",Vector3(0,2.87,4.237),.24)
	var a:=t*Vector3(0,.12,4.92)
	var b:=t*Vector3(0,.12,-4.58)
	new_traversable.append([a+Vector3.UP*.20,b+Vector3.UP*.20])
	surface_loop(land,[Vector2(-564.40,455.8),Vector2(-564.09,457.44),Vector2(-563.99,459.0)],1.80,SILL,valve)
	for x in [-2.4,2.4]:
		lane_color(t,x,4.25,SILL)
	land.day_night_lamp_points.append(land.to_local(to_global(t*Vector3(0,3.25,.25))))
	land.record("Atrio del deposito con doppio accesso",&"struttura",land.to_local(to_global(t.origin)))
	authored["Atrio del deposito"]=1

func studio_edge(land: Node3D) -> void:
	# Leave the very wide stadium apron mostly traversable. A widening with
	# two gates begins a short, usable concourse instead of a wall of stands.
	var t:=Transform3D(Basis(Vector3.UP,.115),Vector3.UP*.105)
	var cream:=Color("#c1ac89")
	var slate:=Color("#576574")
	for i in 20:
		for j in 8:
			var q:=(i-9.5)*1.04
			var z:=(j-3.5)*1.0
			ground_tile(t,Vector3(q,.065,z),Vector2(1.012,.981),cream.lerp(APRON,.18+((i*7+j)%5)*.10))
	for bay in [-7.2,7.2]:
		var x:=float(bay)
		for z in [-2.1,2.4]:
			block(t,Vector3(x-1.87,1.53,z),Vector3(.19,3.04,.21),slate,true)
			block(t,Vector3(x+1.87,1.53,z),Vector3(.19,3.04,.21),slate,true)
			block(t,Vector3(x,3.11,z),Vector3(4.05,.32,.19),slate)
		for i in 12:
			block(t,Vector3(x-2.03+i*.37,3.32,.18),Vector3(.206,.13,5.25),cream)
		block(t,Vector3(x,1.06,-2.11),Vector3(3.47,2.11,.22),Color("#987c66"),true)
		block(t,Vector3(x,.85,-.59),Vector3(2.68,1.60,.79),slate,true)
		block(t,Vector3(x,1.74,-.59),Vector3(2.85,.19,.91),cream)
		block(t,Vector3(x,2.11,-2.10),Vector3(3.57,.14,.33),cream)
		for j in [-1,0,1]:
			block(t,Vector3(x+float(j)*.87,1.89,-1.947),Vector3(.62,.27,.12),slate.darkened(.17))
		paint_label(t,"CASTING" if x<0 else "BIGLIETTERIA",Vector3(x,2.63,2.53),.24)
	for x in [-2.12,2.12]:
		block(t,Vector3(x,1.65,-2.42),Vector3(.22,3.30,.26),slate,true)
		block(t,Vector3(x,.39,-2.42),Vector3(.42,.77,.41),cream)
	block(t,Vector3(0,3.19,-2.42),Vector3(4.70,.47,.35),slate)
	paint_label(t,"STUDI  /  ATRIO PUBBLICO",Vector3(0,3.19,-2.229),.235)
	surface_loop(land,[Vector2(222.0,681.2),Vector2(227.1,685.0),Vector2(231.0,685.6)],2.72,TILE,slate)
	new_traversable.append([t*Vector3(0,.31,-3.9),t*Vector3(0,.31,3.5)])
	land.day_night_lamp_points.append(land.to_local(to_global(t*Vector3(0,3.13,-2.41))))
	people_route(17,"Atrio degli Studi",t*Vector3(-3.85,.02,.7),t*Vector3(3.85,.02,.7),.64,[0,1,2],[6,9,10,12,18],4)
	land.record("Atrio pubblico degli Studi",&"struttura",land.to_local(to_global(t.origin)))
	authored["Atrio degli Studi"]=1
