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
