extends "res://scripts/island/region_terrain.gd"

const AuthoredDistrict := preload("res://scripts/island/districts.gd")

const CONCRETE := Color("#b9bec1")
const PALE := Color("#e6ddd1")
const POOL := Color("#42bcca")
const GRASS := Color("#769c54")
const PASTELS := [Color("#edb6c4"),Color("#accfda"),Color("#ecd5a2"),Color("#a8d7ce")]
const PORT_OFFSET := Vector3(-1480,1.4,-800)
const AIR_OFFSET := Vector3(610,38,-520)
const DEPOT_OFFSET := Vector3(-452,1.4,505)
const CITY_GRID := Rect2(-1280,-535,280,320)
const MARINA_GRID := Rect2(1000,620,440,360)
const START := Vector3(-1108,1.45,-375)
const START_PARKING := Vector4(-1104,1.56,-378.6,-PI*.5)

var inventory: Array[Dictionary] = []
var glass_batches := {}
var facade_quad := QuadMesh.new()
var beach_route_stops: Array[Vector2] = []

func assemble() -> void:
	await world_slice()
	region_water()
	await world_slice()
	layout_district_streets()
	await world_slice()
	downtown()
	await world_slice()
	marina()
	await world_slice()
	hillside()
	await world_slice()
	valley()
	await world_slice()
	suburb()
	await world_slice()
	lido()
	await world_slice()
	airstrip()
	await world_slice()
	docks()
	await world_slice()
	depot()
	await world_slice()
	mountain()
	await world_slice()
	outer_neighborhoods()
	await world_slice()
	landscaping()
	await world_slice()
	flush()

func layout_district_streets() -> void:
	grid(CITY_GRID,4,4,13.4)
	grid(MARINA_GRID,5,4,12.0)

func record(name_value: String, kind: StringName, p: Vector3) -> void:
	inventory.append({"name":name_value,"kind":kind,"position":p})

func road(path: Array, width := 10.0) -> void:
	add_regional_road(smooth_route(path,false),width)

func path(path_points: Array, width: float, color: Color) -> void:
	add_walk(smooth_route(path_points,false),width,color)

func grid(bounds: Rect2, nx: int, nz: int, width: float) -> void:
	for i in nx+1:
		var x := lerpf(bounds.position.x,bounds.end.x,float(i)/nx)
		road([Vector2(x,bounds.position.y),Vector2(x,bounds.end.y)],width)
	for i in nz+1:
		var z := lerpf(bounds.position.y,bounds.end.y,float(i)/nz)
		road([Vector2(bounds.position.x,z),Vector2(bounds.end.x,z)],width)

func district_fragment(section: StringName, offset: Vector3) -> void:
	# Keep the original bespoke props, collisions and close-up composition.
	var fragment := AuthoredDistrict.new()
	fragment.name = section
	fragment.lean_rendering = lean_rendering
	fragment.detailed = detailed
	add_child(fragment)
	fragment.position = offset
	if has_meta(&"dedicated_radome"):
		fragment.set_meta(&"dedicated_radome",true)
	fragment.start_kit()
	fragment.outline = fragment.smooth_route(fragment.COAST,true)
	fragment.call(section)
	fragment.flush()
	for lamp in fragment.day_night_lamp_points:
		day_night_lamp_points.append(lamp+offset)
	for feature in fragment.map_features:
		var converted: Dictionary = feature.duplicate()
		for key in ["outline","points"]:
			if converted.has(key):
				var placed := PackedVector2Array()
				for point: Vector2 in converted[key]:
					placed.append(point+Vector2(offset.x,offset.z))
				converted[key] = placed
		map_features.append(converted)

func downtown() -> void:
	road([Vector2(-1280,-535),Vector2(-1240,-645)],13.4)
	road([Vector2(-1000,-535),Vector2(-960,-620)],12.0)
	road([Vector2(-1280,-215),Vector2(-1300,-147),Vector2(-1390,-20)],13.4)
	road([Vector2(-1000,-215),Vector2(-850,-205),Vector2(-786,-125)],13.2)
	for x in 4:
		for z in 4:
			var p := Vector2(-1245+x*70,-495+z*80)
			var origin := at(p)
			slab(origin,56,66,PALE)
			if Vector2i(x,z)==Vector2i(1,2):
				fountain(origin+Vector3(-5,.1,9))
				bank(origin+Vector3(0,.1,-18))
				landmark(origin,"PIAZZA DELLE MAREE",20)
				for k in 5:
					var west := origin+Vector3(-23,.13,-20+k*10)
					var east := origin+Vector3(20,.13,-20+k*10)
					planter(west)
					planter(east)
					if k%2==0:
						lamp(west+Vector3(2.4,0,2.1),PI*.5)
						bench(east+Vector3(-3.1,0,1.5),PI*.5)
					record("Arredo della piazza",&"arredo",west)
					record("Fioriera civica",&"arredo",east)
			elif Vector2i(x,z)==Vector2i(0,3):
				arena(origin,23,20,"PACIFIC ARENA")
			elif Vector2i(x,z)==Vector2i(3,3):
				station(origin,"WEST CENTRAL")
			else:
				var tier := 1.0-p.distance_to(Vector2(-1125,-416))/280.0
				var height := 47.0+tier*32+(x*19+z*27)%31
				if Vector2i(x,z)==Vector2i(2,1):
					height = 146.0
				modern_tower(origin+Vector3(-10,.11,-9),Vector2(23,26),height,(x+z)%3,false)
				if (x+z)%3!=0:
					modern_tower(origin+Vector3(15,.11,13),Vector2(14,17),height*.52,(x+2*z)%3,false)
			for i in 4:
				var offset := Vector3(-24.0,.13,(i-1.5)*15)
				palm(origin+offset,1.03)
				record("Palma sul viale",&"arredo",origin+offset)
			flush()

func tower_block(p: Vector3, w: float, d: float, h: float, stone: Color, blue: Color, style: int) -> void:
	if not lean_rendering:
		super.tower_block(p,w,d,h,stone,blue,style)
		return
	box(p+Vector3.UP*h*.5,Vector3(w,h,d),stone,true)
	box(p+Vector3.UP*(h+.16),Vector3(w+.42,.32,d+.42),stone.lightened(.11))
	var cache_key := [&"mobile_glass",blue]
	if not material_cache.has(cache_key):
		var windows := ShaderMaterial.new()
		windows.shader = preload("res://assets/island_glass.gdshader")
		windows.set_shader_parameter("tint",blue)
		windows.set_shader_parameter("facade_lines",true)
		material_cache[cache_key] = windows
	for i in 4:
		var frame := Basis(Vector3.UP,i*PI*.5)
		var width := w if i%2==0 else d
		var depth := d if i%2==0 else w
		var pose := frame.scaled_local(Vector3(width*.91,h-.55,1))
		if not glass_batches.has(cache_key):
			glass_batches[cache_key] = []
		glass_batches[cache_key].append(Transform3D(pose,p+frame*Vector3(0,h*.50,depth*.5+.024)))

func flush() -> void:
	super.flush()
	for key in glass_batches:
		var instances: Array = glass_batches[key]
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = facade_quad
		mesh.instance_count = instances.size()
		for index in instances.size():
			mesh.set_instance_transform(index,instances[index])
		var display := MultiMeshInstance3D.new()
		display.multimesh = mesh
		display.material_override = material_cache[key]
		display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(display)
	glass_batches.clear()

func modern_tower(p: Vector3, footprint: Vector2, height: float, style: int, coast: bool) -> void:
	var w := footprint.x
	var d := footprint.y
	var stone: Color = Color("#e5e9e9") if coast else [Color("#8b9faf"),Color("#d9d4c9"),Color("#637885")][style]
	var blue: Color = Color("#2c9db1") if coast else [Color("#235e97"),Color("#257da8"),Color("#2b6095")][style]
	box(p+Vector3.UP*2.7,Vector3(w+4,5.4,d+4),stone,true)
	box(p+Vector3(0,2.4,d*.5+2.03),Vector3(w*.84,3.8,.12),blue)
	if coast:
		var core := Basis.IDENTITY.scaled(Vector3(w*.5,1.0,d*.5))
		column(p+Vector3.UP*(5.2+height*.5),1.0,1.0,height,blue,16,core)
		box_collision(p+Vector3.UP*(5.2+height*.5),Vector3(w*.82,height,d*.82))
		for y in range(7,roundi(height),3):
			column(p+Vector3.UP*y,1.08,1.08,.22,stone,16,core)
		column(p+Vector3.UP*(height+5.25),1.0,.94,.9,stone,16,core)
		box(p+Vector3.UP*(height+5.7),Vector3(w*.49,.14,d*.30),POOL)
	else:
		var core_h := height*.78
		tower_block(p+Vector3.UP*5.4,w,d,core_h,stone,blue,style)
		tower_block(p+Vector3.UP*(5.4+core_h),w*(.65+.08*style),d*.69,height-core_h,stone,blue,style)
		if height>130.0:
			column(p+Vector3.UP*(height+14),.28,.13,18,PALE,8)
	record("Torre litorale" if coast else "Torre downtown",&"edificio",p)
	record("Basamento e facciata",&"dettaglio",p)

func marina() -> void:
	road([Vector2(1440,500),Vector2(1440,620)],12.2)
	road([Vector2(1000,620),Vector2(920,570),Vector2(850,375),Vector2(790,300)],12)
	road([Vector2(1000,980),Vector2(1010,1040),Vector2(1080,1150)],12)
	for x in 5:
		for z in 4:
			var origin := at(Vector2(1044+x*88,665+z*90))
			if origin.y<0.7:
				continue
			slab(origin,69,70,PALE)
			if z<2:
				modern_tower(origin+Vector3(0,.1,-7),Vector2(25,27),44+((x*23+z*11)%48),(x+z)%3,true)
				box(origin+Vector3(23,.16,17),Vector3(13,.25,17),POOL)
				record("Terrazza con piscina",&"dettaglio",origin)
			else:
				for n in 2:
					deco(origin+Vector3(-16+32*n,.10,0),(x+z+n)%4)
			for n in 3:
				palm(origin+Vector3(-25,.10,-26+n*24),1.25)
			flush()
	for n in 12:
		var p := at(Vector2(978+n*42.0,1004+(n%2)*18))
		if p.y<-.4:
			continue
		palm(p,1.58)
		bench(p+Vector3(3.2,0,2.1))
		record("Arredo del boulevard costiero",&"arredo",p)
	var shore := at(Vector2(1240,1055))
	slab(shore,146,78,PALE)
	sports(shore+Vector3(-44,0,9),false)
	box(shore+Vector3(36,.08,-12),Vector3(35,.16,29),Color("#c1bbc0"),true)
	for i in 3:
		column(shore+Vector3(27+i*8,.04,-14),3.7,3.7,.28,Color("#687480"),18)
		bench(shore+Vector3(29+i*6,.15,-24))
	landmark(shore+Vector3(25,0,-12),"SKATE PARK",12)
	path([Vector2(1080,1150),Vector2(1164,1106),Vector2(1253,1075),Vector2(1330,1064),Vector2(1440,1020),Vector2(1510,949)],5.4,PALE)
	var berth := Vector3(1530,-1.34,1193)
	for n in 5:
		var p := berth+Vector3(-78+n*23,0,n*-10)
		box(p,Vector3(4.5,.5,49),WOOD,true,-.56)
		for j in 3:
			sailboat(p+Vector3(8,SEA_LEVEL-p.y,j*11-10))
		record("Pontile della marina",&"struttura",p)
	for n in 15:
		var p := at(Vector2(1130+n*23,1157-n*8))
		if p.y>SEA_LEVEL+.2:
			umbrella(p,PASTELS[n%4],1.5)
			palm(p+Vector3(-6,0,-5),1.45)
			record("Ombrellone sud",&"arredo",p)
	flush()

func deco(p: Vector3, style: int) -> void:
	var color: Color = PASTELS[style]
	var trim := color.lerp(Color("#e2d7c3"),.48)
	var frame := Color("#555d62") if style%2==0 else Color("#646967")
	var glazing := Color("#557484")
	var base := at(Vector2(p.x,p.z))
	box(p+Vector3.UP*6,Vector3(27,12,22),color,true)
	# Detail belongs on the street AND at the beach-facing rear. Wrap the
	# cornice over all four corners. Remove the unsupported slabs.
	box(p+Vector3.UP*12.01,Vector3(27.5,.30,22.45),trim)
	var penthouse := Vector2(16.5+style,10.5)
	box(p+Vector3(0,12.67,-1.2),Vector3(penthouse.x,1.34,penthouse.y),color.lightened(.10))
	box(p+Vector3(0,13.39,-1.2),Vector3(penthouse.x+.31,.18,penthouse.y+.30),frame)
	for side in 4:
		var turn := side*TAU*.25
		var face := Transform3D(Basis(Vector3.UP,turn),p)
		var width := 27.0 if side%2==0 else 22.0
		var front := 11.0 if side%2==0 else 13.5
		var count := 5 if side%2==0 else 4
		var step := (width-3.0)/count
		var level := [4.57,7.36,10.04]
		box(face*Vector3(0,3.10,front+.10),Vector3(width-.13,.27,.25),trim,false,turn)
		for y: float in level:
			box(face*Vector3(0,y-.81,front+.12),Vector3(width-.22,.12,.32),trim,false,turn)
			for bay in count:
				var x := (bay+.5)*step-(width-3.0)*.5
				var breadth: float = step*[.49,.62,.56,.67][style]
				box(face*Vector3(x,y,front+.09),Vector3(breadth,1.34,.19),frame,false,turn)
				box(face*Vector3(x,y+.01,front+.196),Vector3(breadth-.22,1.11,.05),glazing,false,turn)
				if side%2==0 and (style+bay)%3==0:
					# Each balcony has a matching opening, solid edge and rail.
					box(face*Vector3(x,y-.89,front+.71),Vector3(breadth+.53,.20,1.40),trim,false,turn)
					box(face*Vector3(x,y-.43,front+1.40),Vector3(breadth+.47,.08,.08),frame,false,turn)
					for offset in [-1,0,1]:
						box(face*Vector3(x+(breadth+.32)*offset*.46,y-.64,front+1.40),Vector3(.07,.51,.08),frame,false,turn)
					for offset in [-1,1]:
						box(face*Vector3(x+(breadth+.39)*offset*.5,y-.43,front+.77),Vector3(.07,.08,1.25),frame,false,turn)
		var actual := face*Vector3(0,0,front+.31)
		var sill := ground(Vector2(actual.x,actual.z))
		var foundation := clampf(base.y-sill+.13,.15,3.5)
		box(face*Vector3(0,-foundation*.5+.03,front+.045),Vector3(width,foundation,.19),color.darkened(.22),false,turn)
		if side%2==0:
			box(face*Vector3(0,1.24,front+.096),Vector3(2.22,2.50,.19),frame,false,turn)
			box(face*Vector3(0,1.24,front+.204),Vector3(1.82,2.20,.06),glazing,false,turn)
			box(face*Vector3(0,2.77,front+.61),Vector3(3.66,.25,1.28),trim,false,turn)
			for x in [-1.57,1.57]:
				box(face*Vector3(x,1.24,front+1.14),Vector3(.14,2.49,.13),trim,false,turn)
		else:
			for x in [-.29,.29]:
				box(face*Vector3(width*x,1.60,front+.10),Vector3(step*.82,1.60,.18),frame,false,turn)
				box(face*Vector3(width*x,1.60,front+.20),Vector3(step*.82-.2,1.36,.06),glazing,false,turn)
	record("Fronte Art déco",&"edificio",p)
	record("Fronte Art déco su quattro lati",&"dettaglio",p)

func hillside() -> void:
	for row in 5:
		var z := 360+row*103
		var route := [Vector2(-1350+row*28,z),Vector2(-1240+row*24,z+23),Vector2(-1130+row*22,z+41),Vector2(-1040+row*25,z+55)]
		road(route,8.5)
		for n in 10:
			var p := at(Vector2(-1317+row*27+n*23,z-13+n*3.3))
			california_house(p,Color("#d6b398").lerp(PALE,(n%4)*.24),n%3)
			if n%2==0:
				palm(p+Vector3(10,0,7),.90)
		flush()
	road([Vector2(-1340,420),Vector2(-1314,465),Vector2(-1285,570),Vector2(-1256,676),Vector2(-1220,789),Vector2(-1150,660)],9)
	road([Vector2(-1040,415),Vector2(-1015,518),Vector2(-990,621),Vector2(-965,724),Vector2(-940,827),Vector2(-920,795)],9)
	hillside_amenities()

func hillside_amenities() -> void:
	var peak := at(Vector2(-1468,700))
	slab(peak,40,30,PALE)
	box(peak+Vector3.UP*3.4,Vector3(24,6.8,16),PALE,true)
	column(peak+Vector3.UP*7,8,8,3,IVORY,24)
	blob(peak+Vector3.UP*9,Vector3(16,10,16),Color("#a6bac5"))
	landmark(peak,"OSSERVATORIO",20)
	path([Vector2(-1470,538),Vector2(-1460,614),Vector2(-1468,700),Vector2(-1410,805)],3.3,PALE)
	var court := at(Vector2(-1060,762))
	sports(court,true)
	mural(court+Vector3(0,1.8,21),"COAST / WEST",1.3,Color("#fa9bae"))
	flush()

func california_house(p: Vector3, color: Color, style: int) -> void:
	var size := Vector3(12+style*2,4.0+style,10)
	box(p+Vector3.UP*(size.y*.5-.4),size,color,true)
	box(p+Vector3(0,size.y-.15,.9),Vector3(size.x+1.4,.42,size.z+1.2),Color("#64727a"))
	box(p+Vector3(-2,1.94,size.z*.5+.07),Vector3(6,1.9,.18),GLASS.darkened(.29))
	box(p+Vector3(3.2,1.12,size.z*.5+.12),Vector3(1.42,2.25,.25),METAL)
	box(p+Vector3(1.1,.10,size.z*.5+1.8),Vector3(8,.20,3.6),CONCRETE)
	record("Casa bassa moderna",&"edificio",p)
	record("Ingresso e vetrata",&"dettaglio",p)

func residential_walk(start: Vector3,finish: Vector3,color: Color) -> void:
	var delta := finish-start
	var yaw := -atan2(delta.z,delta.x)
	var pitch := atan2(delta.y,Vector2(delta.x,delta.z).length())
	var frame := Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,pitch)
	var mid := start.lerp(finish,.5)-frame.y*.09
	var dimensions := Vector3(delta.length()+.085,.18,2.24)
	piece(cube,mid,dimensions,color,frame)
	box_collision(mid,dimensions,frame)


func valley() -> void:
	var studios := at(Vector2(96,610))
	slab(studios,138,178,CONCRETE)
	for x in 2:
		for z in 3:
			var p := studios+Vector3(-31+x*59,.11,-56+z*53)
			dock_warehouse(p,38,28,Color("#dedbd0"),"STAGE %02d" % (x*3+z+1))
			record("Teatro di posa",&"edificio",p)
			record("Ingresso di carico dello studio",&"dettaglio",p)
	var stadium := at(Vector2(310,623))
	slab(stadium,150,122,PALE)
	arena(stadium,61,44,"UNHINGED / STADIUM")
	for n in 8:
		palm(stadium+Vector3(-62+n*16,.14,49),1.32)
	var stop := at(Vector2(-360,725))
	slab(stop,50,94,PALE)
	station(stop,"CANAL / UNION")
	for n in 8:
		var p := at(Vector2(-270-(n%2)*37,408+n*39))
		if n%2==0:
			tower_block(p,23,19,10.5,BRICK.lightened(.13),GLASS.darkened(.09),0)
			record("Loft sul canale",&"edificio",p)
		else:
			slab(p,19,18,GRASS)
			bench(p+Vector3(0,.12,3))
			palm(p,1.25)
		record("Fronte del parco lineare",&"dettaglio",p)
	for z in [345,855]:
		var crossing := Vector3(canal_x(z),1.58,z)
		for side in [-1,1]:
			box(crossing+Vector3(0,.45,side*6.2),Vector3(114,.9,.29),CONCRETE,true)
		for x in [-24.0,24.0]:
			box(crossing+Vector3(x,-3.22,0),Vector3(1.5,5,9),CONCRETE,true)
		record("Ponte in calcestruzzo",&"struttura",crossing)
	for bank in [-1,1]:
		var points: Array = []
		for z in range(362,1141,28):
			var x: float = canal_x(z)+bank*67.0
			var ground_point := at(Vector2(x,z))
			points.append(Vector2(x,z))
			if absi(z-855)<20:
				continue
			palm(ground_point+Vector3(bank*4.4,0,0),1.45)
			if z%3==0:
				bench(ground_point+Vector3(bank*5.7,.04,3.8),PI*.5)
				record("Sosta nel parco del canale",&"arredo",ground_point)
		path(points,4.2,PALE)
	var marsh := Vector3(-171,-1.05,1230)
	for i in 12:
		var p := marsh+Vector3(-i*5.1,0,i*3.3)
		box(p,Vector3(4.2,.37,7.2),WOOD,true,-1.0)
		blob(p+Vector3(-8,-.4,5),Vector3(8,3,10),Color("#578552"))
		record("Passerella della foce",&"struttura",p)
	flush()

func landmark(p: Vector3, title: String, offset: float) -> void:
	signboard(p+Vector3(0,.17,offset),title,0)
	record(title,&"dettaglio",p)

func arena(p: Vector3, rx: float, rz: float, title: String) -> void:
	for i in 36:
		var angle := TAU*i/36.0
		var pos := p+Vector3(sin(angle)*rx,0,cos(angle)*rz)
		var rh := 9.0+cos(2*angle)*2.1
		var w := TAU*(rx+rz)*.5/36+.12
		box(pos+Vector3.UP*(rh*.5),Vector3(w,rh,4),CONCRETE,true,angle)
		box(pos+Vector3.UP*(rh*.63)+Vector3(sin(angle),0,cos(angle))*2.02,Vector3(w,2.2,.12),GLASS, false,angle)
		box(pos+Vector3.UP*(rh+.42),Vector3(w,.84,5.2),PALE,false,angle)
	box(p+Vector3.UP*.15,Vector3(rx*1.35,.24,rz*1.25),GRASS)
	box(p+Vector3(0,2.8,rz+3.1),Vector3(rx*.72,5.6,2.6),GLASS)
	lettering(title,p+Vector3(0,4.35,rz+4.48),1.45)
	record(title,&"edificio",p)
	record("Gradinate e accessi dell'arena",&"dettaglio",p)

func station(p: Vector3, title: String) -> void:
	box(p+Vector3.UP*3.0,Vector3(34,6,14),GLASS.darkened(.22),true)
	for side in [-1,1]:
		box(p+Vector3(side*16.6,3,0),Vector3(.63,6.5,15),PALE)
	box(p+Vector3(0,6.3,1.8),Vector3(36,1.04,18),CONCRETE)
	for j in range(-2,3):
		box(p+Vector3(j*6.4,2.75,7.09),Vector3(.21,5.2,.30),CONCRETE)
	for n in [-1,1]:
		box(p+Vector3(n*8,1.25,7.12),Vector3(3.2,2.4,.3),GLASS.lightened(.28))
	lettering(title,p+Vector3(0,5.27,7.24),.83)
	for i in 5:
		bench(p+Vector3(-13+i*6,.13,12))
	box(p+Vector3(0,.20,-14),Vector3(42,.35,9),CONCRETE,true)
	for j in [-1,1]:
		box(p+Vector3(0,.24,-14+j*.73),Vector3(52,.07,.07),METAL)
	record(title,&"edificio",p)
	record("Vetrata, pensilina e banchina",&"dettaglio",p)

func sports(p: Vector3, basketball: bool) -> void:
	var width := 23.0 if basketball else 61.0
	var depth := 15.0 if basketball else 39.0
	slab(p,width+6,depth+6,PALE)
	box(p+Vector3.UP*.104,Vector3(width,.042,depth),GLASS if basketball else GRASS)
	for x in [-width*.481,0.0,width*.481]:
		box(p+Vector3(x,.133,0),Vector3(.126,.012,depth*.94),WHITE)
	for z in [-depth*.47,depth*.47]:
		box(p+Vector3(0,.133,z),Vector3(width*.98,.012,.12),WHITE)
	for x in [-width*.45,width*.45]:
		if basketball:
			box(p+Vector3(x,1.65,0),Vector3(.12,3.25,.12),METAL)
			box(p+Vector3(x,2.99,0),Vector3(.11,.84,1.21),PALE)
		else:
			for z in [-3.6,3.6]:
				box(p+Vector3(x,1.2,z),Vector3(.11,2.4,.11),WHITE)
			box(p+Vector3(x,2.41,0),Vector3(.11,.11,7.2),WHITE)
	record("Campo da basket" if basketball else "Campo sportivo",&"struttura",p)
	record("Tracciatura e attrezzatura sportiva",&"dettaglio",p)

func suburb() -> void:
	for block in 5:
		var x := 535+block*80
		road([Vector2(x,-60),Vector2(x+16,69),Vector2(x+43,155),Vector2(x+52,303)],8.7)
		for i in 8:
			var z := -31+i*30
			var lot := at(Vector2(x+23+float(i)*3.2,z))
			california_house(lot,PASTELS[(i+block)%4].lerp(PALE,.65),i%3)
			if i%2==0:
				shrub(lot+Vector3(9,0,7),1.4)
		flush()
	road([Vector2(500,-100),Vector2(535,-60),Vector2(855,-60),Vector2(1000,-140)],9.2)
	road([Vector2(480,315),Vector2(587,303),Vector2(667,303),Vector2(747,303),Vector2(827,303),Vector2(907,303),Vector2(1100,375)],9.2)
	suburb_amenities()

func suburb_amenities() -> void:
	var campus := at(Vector2(951,193))
	sports(campus,false)
	dock_warehouse(campus+Vector3(0,.1,-37),32,18,Color("#c5cac8"),"COAST / LICEO")
	record("Scuola del borgo",&"edificio",campus)
	var shop := at(Vector2(540,373))
	deco(shop,2)
	box(shop+Vector3(29,3.8,8),Vector3(18,.52,8),Color("#e96250"),true)
	for x in [22,36]:
		column(shop+Vector3(x,1.9,8),.24,.24,3.8,PALE)
	record("Pensilina distributore",&"struttura",shop)
	for j in 3:
		for i in 6:
			var p := at(Vector2(1000+i*5.5,244+j*6))
			pine(p,.55,.3)
	flush()

func lido() -> void:
	# Longitudinal promenade is a warm mineral path, not a pure white
	# ribbon. Its seven beach accesses end in timber slats under the sand.
	var spine := [Vector2(-478,-951),Vector2(-310,-919),Vector2(-180,-923),Vector2(-40,-950),Vector2(98,-991),Vector2(233,-1040)]
	var stone := Color("#a49b89")
	path(spine,5.25,stone)
	for i in range(-2,3):
		var access_x := -172.0+i*54.5
		var on_spine := Vector2(access_x,lido_z_at_x(spine,access_x))
		var tail := on_spine+Vector2(-3.0+2.0*sin(i),-16.0-i*1.7)
		beach_link(on_spine,tail,i+2)
		if i in [-2,0,2]:
			beach_service(tail+Vector2(6.6,-2.0),i+2)
	beach_meeting_place(Vector2(-145,-963),.19)
	beach_meeting_place(Vector2(17,-991),-.24)
	for i in 41:
		var x := -475.0+i*17.50
		var base_z := lido_z_at_x(spine,x)
		for side in [-1,1]:
			var q := Vector2(x,base_z+side*(7.9+3.1*sin(i*1.83)))
			beach_dune(q,i*3+side)

	for j in 10:
		var p := at(Vector2(-420+j*58,-970-j*4.8))
		if p.y>SEA_LEVEL+.2:
			umbrella(p,PASTELS[j%4],1.45)
			palm(p+Vector3(9,0,12),1.45)
			record("Zona ombrelloni",&"arredo",p)
	for j in 8:
		var p := at(Vector2(-420+j*65,-894))
		if j%2==0:
			deco(p,j%4)
		var bench_spot := Vector2(p.x+(6.4 if j%2==0 else .0),p.z-16.0)
		bench(at(bench_spot)+Vector3.UP*.075,PI)
		palm(at(Vector2(p.x+18,p.z-8)),1.35)
	var beacon := at(Vector2(268,-1199))
	for i in 5:
		var radius := 3.2-i*.23
		column(beacon+Vector3.UP*(1.5+i*2.9),radius,radius-.16,2.93,PALE if i%2==0 else RED,16)
	column(beacon+Vector3.UP*15.3,3.1,3.1,1.4,GLASS,16)
	column(beacon+Vector3.UP*16.5,3.3,.75,1.6,RED,16)
	record("Faro del lido",&"struttura",beacon)
	for n in 14:
		var p := at(Vector2(-298+n*9,-973+2.6*sin(n*.71)))
		if p.y<SEA_LEVEL:
			continue
		umbrella(p,PASTELS[(n+1)%4],1.18)
		for j in [-1,1]:
			box(p+Vector3(j*1.1,.19,.30),Vector3(.68,.34,1.68),WOOD)
		record("Ombrellone e lettini del lido",&"arredo",p)
	lido_stairs()
	flush()

func beach_meeting_place(center: Vector2,yaw: float) -> void:
	if ground(center)<SEA_LEVEL+.60 or is_road_lane(center,7.0):
		return
	var t := Transform3D(Basis(Vector3.UP,yaw),at(center))
	var pulse: Array[Color] = [Color("#8b6753"),Color("#bc9874"),Color("#d0b391")]
	var tile := Color("#a08b72")
	for rail in [-1,1]:
		var pier := t*Vector3(rail*2.35,.17,0)
		for z in [-2.7,2.7]:
			box(pier+t.basis*Vector3(0,1.30,z),Vector3(.16,2.61,.16),pulse[0],false,yaw)
		box(pier+t.basis*Vector3(0,2.64,0),Vector3(.19,.21,5.92),pulse[0],false,yaw)
	for z in 8:
		var board := t*Vector3(0,.085,(z-3.5)*.81)
		box(board,Vector3(5.35,.18,.791),tile.lightened(float(z%3)*.07),false,yaw)
		box(t*Vector3(0,2.89,(z-3.5)*.81),Vector3(5.62,.105,.211),pulse[0],false,yaw)
	for x in 9:
		var shadow := t*Vector3((x-4)*.60,2.99,0)
		box(shadow,Vector3(.318,.065,5.99),pulse[2],false,yaw)
	var broad := t*Vector3(-1.35,.14,-1.30)
	town_beach_bench(broad)
	town_beach_bench(t*Vector3(1.18,.14,1.69))
	var panel := Color("#4c7277")
	var view := t*Vector3(2.40,1.79,2.78)
	box(view,Vector3(1.25,1.03,.099),panel,false,yaw)
	box(view+t.basis*Vector3(0,.21,.057),Vector3(1.0,.13,.028),Color("#e7d8b8"),false,yaw)
	for y in range(3):
		box(view+t.basis*Vector3(-.14,-.02-y*.14,.06),Vector3(.72-y*.11,.031,.023),Color("#c1bcad"),false,yaw)
	var wash_xz := Vector2(center.x+11.5,center.y+4.9)
	beach_service(wash_xz,2)
	var zstart := lido_z_at_x([Vector2(-180,-923),Vector2(-40,-950),Vector2(98,-991)],center.x)
	beach_link(Vector2(center.x-1,zstart),Vector2(center.x-1,center.y+4.4),8)
	for i in 11:
		beach_dune(center+Vector2(7.7*cos(i*2.399),7.3*sin(i*2.399)),i+51)
	record("Pergolato e punto d'incontro sulla spiaggia",&"arredo",t.origin)

func lido_z_at_x(spine: Array, x: float) -> float:
	for i in range(1,spine.size()):
		var a: Vector2 = spine[i-1]
		var b: Vector2 = spine[i]
		if x<=b.x:
			return lerpf(a.y,b.y,clampf(inverse_lerp(a.x,b.x,x),0,1))
	return spine[-1].y

func beach_link(start: Vector2,end: Vector2,variant: int) -> void:
	var direction := start.direction_to(end)
	var lateral := direction.orthogonal()
	var yaw := atan2(direction.x,direction.y)
	var length := start.distance_to(end)
	var landing := start.lerp(end,.72)
	if ground(end)<SEA_LEVEL+.43:
		return
	beach_route_stops.append(end)
	walking_routes.append(PackedVector2Array([start,landing,end]))
	var width := 2.85
	for j in ceili(length/.48):
		var fraction := minf(1.0,(j+.5)*.48/length)
		var q := start.lerp(end,fraction)
		if is_road_lane(q,.40):
			continue
		var deck := at(q)
		var cut := smoothstep(.60,1.0,fraction)
		var fade := lerpf(1.0,.62,cut)
		var tread := Color("#99836a").lerp(Color("#b8a183"),float(posmod(j*7+variant,11))*.088)
		box(deck+Vector3.UP*(.144-.111*cut),Vector3(width*fade,.143,.468),tread,false,yaw)
		if j%8==0 and fraction<.79:
			for side in [-1.0,1.0]:
				var stake := at(q+lateral*side*(width*.5+.15))
				box(stake+Vector3.UP*.34,Vector3(.108,.71,.12),Color("#776451"),false,yaw)
				box(stake+Vector3.UP*.57,Vector3(.114,.077,.124),Color("#d0c0a1"),false,yaw)
	record("Passaggio pedonale del Lido",&"dettaglio",at(landing))

func beach_service(point: Vector2,variant: int) -> void:
	var p := at(point)
	if p.y<SEA_LEVEL+.6 or not away_from_road(point,4.0):
		return
	var accent := [Color("#ac715f"),Color("#779498"),Color("#c79b61")][variant%3] as Color
	# Rinse/post station and salvaged wood screen, grouped together rather
	# than evenly spreading unrelated furniture over the open swimming area.
	var metal := Color("#59646a")
	for x in [-1.40,1.40]:
		column(p+Vector3(x,1.38,0),.09,.075,2.72,metal,7)
	box(p+Vector3.UP*2.7,Vector3(3.13,.14,.31),metal)
	for k in 6:
		box(p+Vector3(-1.30+k*.44,1.28,-.078),Vector3(.40,2.02,.105),accent)
	for i in 7:
		box(p+Vector3(-1.51+i*.50,.06,1.16),Vector3(.475,.135,2.20),Color("#a89074"))
	column(p+Vector3(.93,1.08,1.42),.07,.064,2.12,metal,8)
	box(p+Vector3(.93,2.05,1.62),Vector3(.10,.091,.48),metal)
	box(p+Vector3(.93,1.99,1.87),Vector3(.27,.076,.25),metal)
	town_beach_bench(p+Vector3(-2.3,.0,1.65))
	record("Docce e appoggio del Lido",&"arredo",p)

func town_beach_bench(p: Vector3) -> void:
	var timber := Color("#917559")
	var metal := Color("#606971")
	for side in [-1.0,1.0]:
		box(p+Vector3(side*.63,.24,0),Vector3(.09,.49,.59),metal)
		box(p+Vector3(side*.63,.63,-.26),Vector3(.08,.57,.10),metal)
	for j in 3:
		box(p+Vector3(0,.51,-.22+j*.21),Vector3(1.76,.08,.19),timber)
	for j in 2:
		box(p+Vector3(0,.74+j*.17,-.28),Vector3(1.76,.13,.066),timber)

func beach_dune(point: Vector2,variant: int) -> void:
	if not away_from_road(point,5.1) or ground(point)<SEA_LEVEL+.6:
		return
	for k in range(2 if lean_rendering else 4):
		var offset := Vector2.from_angle(variant*1.71+k*2.399)*(1.35+.63*k)
		var place := point+offset
		if ground(place)<SEA_LEVEL+.57:
			continue
		var q := at(place)
		var skin := .59+.26*(.5+.5*sin(variant+k*1.1))
		if posmod(variant+k,4)!=0:
			grass_patch(q,skin,variant+k*1.8)
		else:
			crag(q+Vector3.UP*.11,Vector3(.36+.2*skin,.27,.25),Color("#bdaa8c"),variant)

func lido_stairs() -> void:
	var start := at(Vector2(-237,-927))
	var end := at(Vector2(-237,-963))
	port_ramp_section(start,end,IVORY)
	for i in 12:
		var p := start.lerp(end,(i+.5)/12.0)
		box(p-Vector3.UP*.09,Vector3(8,.24,3.02),PALE)
		for x in [-3.9,3.9]:
			box(p+Vector3(x,.51,0),Vector3(.18,.86,3.02),CONCRETE,true)
	record("Scale della baia",&"struttura",start)

func airstrip() -> void:
	district_fragment(&"airfield",AIR_OFFSET)
	slab(Vector3(733,AIRFIELD_HEIGHT,-525),345,32,ASPHALT,.0)
	for i in 24:
		var x := 570+i*14.25
		box(Vector3(x,AIRFIELD_HEIGHT+.026,-525),Vector3(6.6,.023,.24),WHITE)
		for z in [-540,-510]:
			box(Vector3(x,AIRFIELD_HEIGHT+.026,z),Vector3(13,.022,.14),PALE)
	road([Vector2(630,-460),Vector2(680,-461),Vector2(743,-489),Vector2(760,-515)],9.5)
	slab(Vector3(820,AIRFIELD_HEIGHT,-583),126,60,CONCRETE)
	hangar(Vector3(806,AIRFIELD_HEIGHT+.08,-598),29,28,"H-03")
	hangar(Vector3(845,AIRFIELD_HEIGHT+.08,-598),31,28,"H-04")
	record("Rimessa H-03",&"edificio",Vector3(806,AIRFIELD_HEIGHT,-598))
	record("Rimessa H-04",&"edificio",Vector3(845,AIRFIELD_HEIGHT,-598))
	record("Pista dell'aerodromo",&"struttura",Vector3(733,AIRFIELD_HEIGHT,-525))
	record("Hangar, velivolo statico e torre",&"dettaglio",Vector3(672,AIRFIELD_HEIGHT,-589))
	flush()

func docks() -> void:
	district_fragment(&"port",PORT_OFFSET)
	road([Vector2(-1610,-880),Vector2(-1635,-891)],9.3)
	var main_yard := Vector2(-1550,-1004)
	var yard := at(main_yard)
	slab(yard,122,92,CONCRETE)
	for i in 3:
		var p := yard+Vector3(-35+i*35,.12,-24)
		dock_warehouse(p,27,24,DOCK_BLUE.lightened(i*.085),"CARGO %02d" % (i+4))
		record("Magazzino doganale",&"edificio",p)
		record("Scaffali e campate numerate",&"dettaglio",p)
		for j in 6:
			container(p+Vector3(-11+j*4,0,42),[RED,DOCK_BLUE,TEAL][(i+j)%3],PI*.5)
			record("Container del piazzale",&"arredo",p)
	road([Vector2(-1610,-880),Vector2(-1581,-927),Vector2(-1550,-961)],9.4)
	var keel := Vector3(-1710,1.40,-935)
	slab(keel,29,69,CONCRETE)
	road([Vector2(-1610,-880),Vector2(-1630,-919),Vector2(-1685,-932),Vector2(-1710,-927)],9)
	crane(Vector3(-1712,1.49,-956))
	for n in 6:
		var p := keel+Vector3(5,.12,-16+n*6.5)
		container(p,[RED,DOCK_BLUE,TEAL][n%3],PI*.5)
		record("Container del molo nord",&"arredo",p)
	record("Seconda banchina",&"struttura",keel)
	record("Gru arancione del secondo molo",&"struttura",keel+Vector3(0,0,-22))
	flush()

func depot() -> void:
	district_fragment(&"southern_yard",DEPOT_OFFSET)
	road([Vector2(-325,580),Vector2(-405,586),Vector2(-451,576)],9)
	# In the unified world two earlier shells occupied the same ground as the
	# authored industrial street buildings. Keep DEP.15, leave the others to
	# the architecture pass so roofs and walls no longer intersect.
	for i in range(2 if has_meta(&"unified_outskirts") else 0,3):
		var p := at(Vector2(-542-i*38,544))
		dock_warehouse(p,25,19,BRICK.lightened(.05*i),"DEP. %d" % (13+i))
		record("Capannone del deposito",&"edificio",p)
		record("Portone, scaffali e segnale",&"dettaglio",p)
	flush()

func mountain() -> void:
	for range_center in [Vector2(855,-1140),Vector2(1130,-1170),Vector2(1390,-1126),Vector2(1510,-935)]:
		for n in 12:
			var p: Vector2 = range_center+Vector2(rng.randf_range(-120,120),rng.randf_range(-65,65))
			var origin := at(p)
			if not away_from_road(p,15):
				continue
			crag(origin+Vector3.UP*2,Vector3(rng.randf_range(24,56),rng.randf_range(12,48),rng.randf_range(28,66)),ROCK.lightened((n%4)*.03),n*.34)
			record("Sperone del massiccio",&"paesaggio",origin)
		flush()
	var bridge_at := Vector3(1240,3.4,-366)
	for n in 45:
		var x := bridge_at.x-56+n*2.55
		box(Vector3(x,bridge_at.y,-366),Vector3(2.57,.32,4),WOOD,true)
		if n%4==0:
			for z in [-368,-364]:
				box(Vector3(x,bridge_at.y+.57,z),Vector3(.20,1.14,.20),WOOD,true)
	for z in [-368,-364]:
		box(Vector3(1240,bridge_at.y+1.02,z),Vector3(114,.18,.18),WOOD)
	var west := at(Vector2(1115,-366))+Vector3.UP*.13
	var east := at(Vector2(1370,-366))+Vector3.UP*.13
	port_ramp_section(west,Vector3(1184,3.55,-366))
	port_ramp_section(Vector3(1296,3.55,-366),east)
	path([Vector2(1090,-342),Vector2(1115,-366)],3.5,WOOD)
	path([Vector2(1370,-366),Vector2(1390,-371),Vector2(1420,-400)],3.5,WOOD)
	var falls := Vector3(1220,3.0,-546)
	for i in 8:
		crag(falls+Vector3((i-3.5)*6.0,7,-4),Vector3(10,18+sin(i)*3,9),ROCK,.14*i)
	for i in 7:
		var point := falls+Vector3((i-3.0)*1.8,0,0)
		beam(point,point+Vector3(0,19,-4),1.94,Color("#48bdd5").lightened((i%3)*.07),.19)
		blob(point+Vector3(0,.56,2),Vector3(3.1,1.5,2.9),WHITE)
	record("Ponte del lago basso",&"struttura",bridge_at)
	record("Cascata e schiuma del lago",&"dettaglio",falls)
	forest_marker(at(Vector2(1090,-348)))
	flush()

func outer_neighborhoods() -> void:
	# Spread medium-height neighborhoods along the connectors, with parks between scales.
	apartment_district(Rect2(-1280,-205,322,198),6,4)
	apartment_district(Rect2(-970,-623,335,148),6,2)
	apartment_district(Rect2(-865,-437,267,223),5,4)
	apartment_district(Rect2(535,447,292,119),5,2)
	apartment_district(Rect2(897,374,392,171),7,3)
	for district in [Rect2(-532,-408,340,344),Rect2(212,-167,245,329),
			Rect2(-765,260,320,220),Rect2(-835,580,239,235),Rect2(547,915,315,144)]:
		for z in 6:
			for x in 7:
				var p: Vector2 = district.position+district.size*Vector2((x+.48)/7,(z+.5)/6)
				if not away_from_road(p,15):
					continue
				var origin := at(p)
				california_house(origin,PASTELS[(x+z)%4].lerp(PALE,.69),(x+z)%3)
				if x%2==0:
					palm(origin+Vector3(-8,0,10),1.1)
			flush()
	for p in [Vector2(-710,-220),Vector2(-700,612),Vector2(326,123),Vector2(660,940),Vector2(1000,566)]:
		pocket_park(at(p))
	var lead := Vector3(1373,1.51,1082)
	slab(lead,13,116,CONCRETE)
	landmark(lead,"LUNGOMARE / MARINA",12)
	for n in 19:
		var p := Vector2(1480-n*13.0,1100+n*4.9)
		var origin := at(p)
		if origin.y>-.8:
			palm(origin+Vector3(0,.1,0),1.5)
			bench(origin+Vector3(4,.05,4),-.34)
			if n%3==0:
				umbrella(origin+Vector3(-5,0,5),PASTELS[n%4],1.6)
			record("Arredo della passeggiata",&"arredo",origin)
	flush()

func apartment_district(bounds: Rect2, columns: int, rows: int) -> void:
	for y in rows:
		for x in columns:
			var p := bounds.position+bounds.size*Vector2((x+.5)/columns,(y+.5)/rows)
			if not away_from_road(p,24):
				continue
			var origin := at(p)
			var color: Color = PASTELS[(y+x)%4].lerp(CONCRETE,.68)
			var h := 11.0+((x*13+y*7)%7)*2.4
			slab(origin,36,37,PALE)
			tower_block(origin+Vector3(0,.10,-3),25,21,h,color,GLASS.darkened(.13),x%3)
			box(origin+Vector3(0,2.9,8.5),Vector3(24,.36,2.4),color.darkened(.21))
			for j in 3:
				palm(origin+Vector3(-13+j*13,.11,15),1.06)
			record("Isolato misto contemporaneo",&"edificio",origin)
			record("Fronte di ingresso e pensilina",&"dettaglio",origin)
		flush()

func pocket_park(origin: Vector3) -> void:
	slab(origin,50,37,GRASS)
	for z in [-12.0,12.0]:
		box(origin+Vector3(0,.09,z),Vector3(42,.11,2.4),PALE,true)
		for x in [-17.0,0.0,17.0]:
			var p := origin+Vector3(x,.12,z)
			bench(p)
			palm(p+Vector3(2,0,-1.7),1.3)
			record("Seduta del parco",&"arredo",p)
	for i in 5:
		shrub(origin+Vector3((i-2)*6,.10,0),2.6)
	record("Parco di quartiere",&"struttura",origin)
	record("Percorsi di sosta nel parco",&"dettaglio",origin)
	flush()

func landscaping() -> void:
	var timber := Rect2(515,-1330,1120,1380)
	for tile_z in 8:
		for tile_x in 7:
			for i in (84 if lean_rendering else 123):
				var cell_size := timber.size/Vector2(7,8)
				var local := Vector2(rng.randf(),rng.randf())*cell_size
				var pos := timber.position+Vector2(tile_x,tile_z)*cell_size+local
				var point := at(pos)
				if point.y<3.6 or point.y>166 or grounds_reserved(pos):
					continue
				pine(point,rng.randf_range(1.45,3.0),rng.randf())
				if i%8==0:
					record("Gruppo di conifere",&"paesaggio",point)
			flush()
	for tile_z in 6:
		for tile_x in 9:
			for i in 14:
				var point := Vector2(-1650+tile_x*355,-1050+tile_z*365)+Vector2(rng.randf()*355,rng.randf()*360)
				var pos := at(point)
				if pos.y<.5 or grounds_reserved(point):
					continue
				if pos.y<4:
					palm(pos,rng.randf_range(.8,1.7))
				else:
					shrub(pos,rng.randf_range(1.2,2.6))
				if i%4==0:
					record("Gruppo di vegetazione bassa",&"paesaggio",pos)
			flush()

func grounds_reserved(p: Vector2) -> bool:
	if not away_from_road(p,15):
		return true
	for bounds in [CITY_GRID.grow(20),MARINA_GRID.grow(15),Rect2(470,-650,490,260),
			Rect2(-1420,295,575,580),Rect2(-565,378,940,465),Rect2(491,-89,520,440)]:
		if bounds.has_point(p):
			return true
	return false
