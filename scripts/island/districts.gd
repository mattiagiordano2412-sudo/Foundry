extends "res://scripts/island/terrain.gd"

const BRICK := Color("#b86548")
const TEAL := Color("#128b87")
const ORANGE := Color("#ec772e")
const RED := Color("#b9483d")
const DOCK_BLUE := Color("#436780")
var palm_canopy: ArrayMesh
var palm_canopy_near: ArrayMesh
var palm_trunk: ArrayMesh
var cooperative_build := false
var next_world_slice := 0

func world_slice(force := false) -> void:
	if not cooperative_build:
		return
	var now:=Time.get_ticks_msec()
	if force or now>=next_world_slice:
		await get_tree().process_frame
		next_world_slice=Time.get_ticks_msec()+23

func assemble() -> void:
	assemble_core()
	if detailed:
		countryside()
	flush()

func assemble_core() -> void:
	port()
	flush()
	city()
	flush()
	industry()
	flush()
	beach()
	flush()
	forest()
	flush()
	airfield()
	flush()
	southern_yard()
	flush()
	small_town()
	flush()
	if detailed:
		quarter_edges()
	flush()

func slab(p: Vector3, w: float, d: float, color: Color, lift := .08) -> void:
	box(p+Vector3.UP*(lift-.17),Vector3(w,.34,d),color,true)
	if detailed and color!=TEAL:
		paving(p+Vector3.UP*(lift+.008),Vector2(w,d),color)
	var a := Vector2(p.x-w*.5,p.z-d*.5)
	var b := Vector2(p.x+w*.5,p.z+d*.5)
	map_features.append({"kind":"paving","outline":PackedVector2Array([a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)])})

func paving(center: Vector3, dimensions: Vector2, color: Color) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = dimensions
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/island_paving.gdshader")
	material.set_shader_parameter("finish_library",FINISH_LIBRARY)
	material.set_shader_parameter("finish_detail",SCENERY_DETAIL)
	material.set_shader_parameter("exterior_materials",EXTERIOR_MATERIALS)
	material.set_shader_parameter("base_color",color if color!=ASPHALT else ASPHALT.lightened(.025))
	material.set_shader_parameter("tile_size",Vector2(1.25,1.08) if color!=ASPHALT else Vector2(11.0,8.0))
	material.set_shader_parameter("joints",.32 if color!=ASPHALT else .013)
	var plane := surface(mesh,material)
	plane.position = center
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func dock_warehouse(p: Vector3, w: float, depth: float, color: Color, title: String, yaw := 0.0) -> void:
	var tr := Transform3D(Basis(Vector3.UP,yaw),p)
	var h := 6.4
	for side in [-1,1]:
		box(tr*Vector3(side*(w*.5-.24),h*.5,0),Vector3(.48,h,depth),color,true,yaw)
		box(tr*Vector3(side*(w*.25+2.2),h*.5,depth*.5),Vector3(w*.5-4.4,h,.5),color,true,yaw)
		box(tr*Vector3(side*4.05,2.4,depth*.5+.29),Vector3(.27,4.8,.29),IVORY,false,yaw)
	box(tr*Vector3(0,h*.5,-depth*.5),Vector3(w,h,.45),color,true,yaw)
	box(tr*Vector3(0,h-.6,depth*.5),Vector3(w,1.2,.52),color,true,yaw)
	box(tr*Vector3(0,h+.19,0),Vector3(w+.55,.39,depth+.72),METAL,true,yaw)
	box(tr*Vector3(0,4.84,depth*.5+.21),Vector3(8.5,.28,.48),IVORY,false,yaw)
	if not detailed:
		return
	var focus_brick := color.r>color.b*1.52
	var facade := ShaderMaterial.new()
	facade.shader = preload("res://assets/island_facade.gdshader")
	facade.set_shader_parameter("finish_detail",SCENERY_DETAIL)
	facade.set_shader_parameter("base_color",color)
	facade.set_shader_parameter("brick",focus_brick)
	for side in [-1,1]:
		facade_panel(tr*Vector3(side*(w*.25+2.2),h*.5,depth*.5+.255),Vector2(w*.5-4.39,h),yaw,facade)
		facade_panel(tr*Vector3(side*(w*.5+.005),h*.5,0),Vector2(depth,h),yaw+side*PI*.5,facade)
		var wall_x: float = side*(w*.5+.055)
		box(tr*Vector3(wall_x,.45,0),Vector3(.138,.91,depth+.12),IVORY.darkened(.11),false,yaw)
		for station in [-.29,0.0,.29]:
			box(tr*Vector3(wall_x,3.54,depth*station),Vector3(.23,1.08,2.77),IVORY,false,yaw)
			box(tr*Vector3(wall_x+side*.13,3.54,depth*station),Vector3(.05,.81,2.48),GLASS,false,yaw)
			box(tr*Vector3(wall_x+side*.17,3.55,depth*station),Vector3(.065,.87,.073),METAL,false,yaw)
	facade_panel(tr*Vector3(0,h-.6,depth*.5+.266),Vector2(8.81,1.21),yaw,facade)
	box(tr*Vector3(0,h+.14,depth*.5+.34),Vector3(w+.46,.35,.27),IVORY,false,yaw)
	lettering(title,tr*Vector3(0,5.42,depth*.5+.35),.52,WHITE,yaw)
	for x in [-w*.32,w*.32]:
		var window_w := minf(3.2,(w-8.5)*.49)
		box(tr*Vector3(x,4.81,depth*.5+.31),Vector3(window_w,1.34,.14),IVORY,false,yaw)
		box(tr*Vector3(x,4.81,depth*.5+.41),Vector3(window_w-.29,1.06,.08),GLASS.darkened(.32),false,yaw)
		for frame in [-.24,0,.24]:
			box(tr*Vector3(x+window_w*frame,4.81,depth*.5+.47),Vector3(.072,1.11,.072),METAL,false,yaw)
		box(tr*Vector3(x,4.81,depth*.5+.47),Vector3(window_w-.26,.076,.078),METAL,false,yaw)
		box(tr*Vector3(x,4.10,depth*.5+.42),Vector3(window_w+.09,.12,.17),IVORY,false,yaw)
	for side in [-1,1]:
		for z in [-depth*.35,0.0,depth*.35]:
			var x: float = side*(w*.5-.99)
			for y in [1.32,2.68]:
				box(tr*Vector3(x,y,z),Vector3(1.63,.105,3.55),ORANGE,false,yaw)
				box(tr*Vector3(x-.15,y+.33,z+.52),Vector3(.66,.59,.78),Color("#be996d"),false,yaw)
			for brace_z in [-1.52,1.52]:
				box(tr*Vector3(x,1.70,z+brace_z),Vector3(1.62,3.28,.115),METAL,false,yaw)
		pallet(tr*Vector3(side*(w*.5-1.10),.12,depth*.47))
	for z in [-depth*.32,0.0,depth*.31]:
		box(tr*Vector3(0,h-.26,z),Vector3(3.0,.13,.35),METAL,false,yaw)
		luminous_box(tr*Vector3(0,h-.34,z),Vector3(2.84,.045,.24),yaw)
		for stripe in [-2.7,2.7]:
			box(tr*Vector3(stripe,h+.44,z),Vector3(.7,.5,.75),METAL,false,yaw)
	for x in [-4.24,4.24]:
		column(tr*Vector3(x,.48,depth*.5+.64),.14,.135,.82,YELLOW,12)
		luminous_box(tr*Vector3(x,4.43,depth*.5+.40),Vector3(.36,.14,.12),yaw)
	for i in 12:
		box(tr*Vector3((i-5.5)*.51,.157,depth*.5+1.26),Vector3(.31,.018,.32),YELLOW,false,yaw)

func facade_panel(p: Vector3,dims: Vector2,yaw: float,material: ShaderMaterial) -> void:
	var panel := QuadMesh.new()
	panel.size = dims
	var face := surface(panel,material)
	face.position = p
	face.rotation.y = yaw

func luminous_box(p: Vector3,dims: Vector3,yaw: float) -> void:
	var body := BoxMesh.new()
	body.size = dims
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#ffefd1")
	material.emission_enabled = true
	material.emission = Color("#ffda98")
	material.emission_energy_multiplier = .42
	var panel := surface(body,material)
	panel.position = p
	panel.rotation.y = yaw
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func pallet(p: Vector3) -> void:
	for i in 5:
		box(p+Vector3((i-2)*.24,.08,0),Vector3(.20,.105,1.0),WOOD)
	box(p+Vector3(-.25,.48,0),Vector3(.61,.70,.87),Color("#c79a5e"),true)
	box(p+Vector3(.37,.33,-.14),Vector3(.53,.43,.60),Color("#d4ae75"),true)

func container(p: Vector3, color: Color, yaw := 0.0, collides := true) -> void:
	var tr := Transform3D(Basis(Vector3.UP,yaw),p)
	box(tr*Vector3(0,1.29,0),Vector3(2.55,2.58,6.1),color,collides,yaw)
	for z in [-2.95,2.95]:
		box(tr*Vector3(0,1.29,z),Vector3(2.63,2.63,.18),color.lightened(.11),false,yaw)
	if detailed:
		for side in [-1,1]:
			for index in 12:
				box(tr*Vector3(side*1.29,1.29,(index-5.5)*.49),Vector3(.13,2.40,.095),color.lightened(.12),false,yaw)
		var end_z := 3.053
		box(tr*Vector3(0,1.30,end_z),Vector3(2.40,2.44,.05),color.darkened(.12),false,yaw)
		for side in [-1,1]:
			box(tr*Vector3(side*.62,1.33,end_z+.033),Vector3(1.13,2.26,.058),color.lightened(.025),false,yaw)
			box(tr*Vector3(side*.39,1.27,end_z+.078),Vector3(.052,2.29,.068),METAL.lightened(.17),false,yaw)
			box(tr*Vector3(side*.37,.89,end_z+.12),Vector3(.27,.064,.071),METAL,false,yaw)
			for y in [.41,2.18]:
				box(tr*Vector3(side*1.12,y,end_z+.082),Vector3(.17,.115,.09),METAL,false,yaw)
		lettering("U N  /  CARGO",tr*Vector3(.64,1.68,end_z+.066),.147,WHITE,yaw)

func port() -> void:
	slab(Vector3(-180,0,-94),38,59,Color("#a5a6a4"))
	slab(Vector3(-182,.10,-94),35,55,ASPHALT)
	slab(Vector3(-201.3,0,-103),5.0,28.0,Color("#a5a6a4"))
	slab(Vector3(-176.8,.178,-94),9.2,53.0,ASPHALT,.035)
	slab(Vector3(-170.8,.196,-112.25),2.65,16.5,Color("#b9b4ae"),.061)
	slab(Vector3(-170.8,.196,-81.5),2.65,24.5,Color("#b9b4ae"),.061)
	port_access()
	slab(Vector3(-184.4,.187,-94),3.7,53,Color("#b9b4ae"),.063)
	for i in 10:
		var z := -117.0+i*5.2
		bollard(Vector3(-198.7,.13,z))
		if i<8:
			bollard(Vector3(-186.0,.25,z))
		box(Vector3(-176.7,.222,z),Vector3(.13,.027,2.84),YELLOW)
	dock_warehouse(Vector3(-166.0,.16,-109.4),14.1,7.15,DOCK_BLUE,"03", -PI*.5)
	dock_warehouse(Vector3(-146.4,.10,-90.0),17,14.4,Color("#985f57"),"04  ·  MERCI", -PI*.5)
	dock_warehouse(Vector3(-140,.10,-70),15,15,Color("#667982"),"05  ·  OFFICINA", -PI*.5)
	for i in 4:
		container(Vector3(-192+i*2.85,.19,-76),[RED,DOCK_BLUE,TEAL,RED][i])
		if i<2:
			container(Vector3(-192+i*2.85,2.77,-76),DOCK_BLUE,0.0,false)
	for i in 3:
		container(Vector3(-195+i*2.86,.19,-118),[TEAL,RED,DOCK_BLUE][i])
	crane(Vector3(-191.7,.20,-88.8))
	ship(Vector3(-207.4,SEA_LEVEL,-78.0))
	signal_silo(Vector3(-155.8,0,-66))
	signal_silo(Vector3(-151.9,0,-62.3))
	if detailed:
		for z in [-117,-107,-93,-82]:
			lamp(Vector3(-170.7,.25,z),0.0)
		for index in 9:
			box(Vector3(-180.5+index*.8,.244,-105.6),Vector3(.44,.018,1.84),WHITE)
		for point in [Vector3(-170.5,.25,-115.7),Vector3(-171.21,.25,-114.8),Vector3(-182,.25,-89)]:
			barrel(point,RED if point.x> -171 else DOCK_BLUE)
		for p in [Vector3(-170.77,.25,-116.24),Vector3(-149,0,-72),Vector3(-191,.16,-88)]:
			pallet(p)
		for n in 8:
			var p := Vector3(-180.0+n*.48,0,-63.6+n*.49)
			crag(p+Vector3.UP*2.6,Vector3(6.7,8.7,5.6),ROCK,n*.5)
			pine(p+Vector3.UP*6.6,.69+n%3*.16,n%4*.21)
		water_tower(Vector3(-178,5.0,-60),.90)
		blimp(Vector3(-159,21,-40))

func port_access() -> void:
	# Leave the eastern sidewalk open at the turning bay and cover the
	# stepped slab edges with a single shallow ramp down to the perimeter.
	var west := Vector3(-172.66,.214,-101.0)
	var lip := Vector3(-161.1,.179,-100.35)
	var east := Vector3(-158.85,-.055,-100.21)
	port_ramp_section(west,lip)
	port_ramp_section(lip,east)

func port_ramp_section(start: Vector3,finish: Vector3,tread := ASPHALT) -> void:
	var direction := finish-start
	var yaw := -atan2(direction.z,direction.x)
	var pitch := atan2(direction.y,Vector2(direction.x,direction.z).length())
	var frame := Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,pitch)
	var length := direction.length()
	var top := (start+finish)*.5
	box_collision(top-frame.y*.105,Vector3(length,.21,7.2),frame)
	piece(cube,top-frame.y*.105,Vector3(length,.212,7.2),tread,frame)
	var corner := frame.z*3.65
	var outline := PackedVector2Array([Vector2((start-corner).x,(start-corner).z),Vector2((finish-corner).x,(finish-corner).z),
		Vector2((finish+corner).x,(finish+corner).z),Vector2((start+corner).x,(start+corner).z)])
	map_features.append({"kind":"paving","outline":outline})

func signal_silo(p: Vector3) -> void:
	column(p+Vector3.UP*4.25,1.52,1.52,8.5,Color("#b9bec2"),20)
	column(p+Vector3.UP*7.31,1.54,1.54,.48,RED,20)
	column(p+Vector3.UP*8.81,1.53,.61,.65,Color("#d2d3cb"),20)
	column(p+Vector3.UP*9.15,.62,.44,.28,Color("#d2d3cb"),20)

func bollard(p: Vector3) -> void:
	column(p+Vector3.UP*.075,.33,.32,.15,Color("#816f54"),14)
	column(p+Vector3.UP*.39,.195,.184,.60,YELLOW,16)
	column(p+Vector3.UP*.70,.191,.135,.125,Color("#ffd158"),16)

func barrel(p: Vector3,color: Color) -> void:
	column(p+Vector3.UP*.47,.318,.318,.92,color,16)
	for height in [.08,.32,.61,.92]:
		column(p+Vector3.UP*height,.34,.34,.059,color.lightened(.11),16)
	column(p+Vector3.UP*.48,.323,.323,.17,IVORY,16)
	column(p+Vector3(.10,.945,.08),.048,.047,.03,METAL,10)

func water_tower(p: Vector3,size_value: float) -> void:
	for x in [-1,1]:
		for z in [-1,1]:
			var foot := p+Vector3(1.75*x,0,1.75*z)*size_value
			var cap := p+Vector3(1.06*x,6.1,1.06*z)*size_value
			beam(foot,cap,.24*size_value,METAL)
			beam(foot,p+Vector3(-1.06*x,5.7,1.06*z)*size_value,.15*size_value,METAL)
			beam(foot,p+Vector3(1.06*x,5.4,-1.06*z)*size_value,.15*size_value,METAL)
	column(p+Vector3.UP*6.16*size_value,1.03*size_value,1.83*size_value,1.06*size_value,Color("#818d98"),16)
	column(p+Vector3.UP*7.83*size_value,1.83*size_value,1.82*size_value,2.40*size_value,Color("#aeb6bf"),16)
	column(p+Vector3.UP*9.22*size_value,1.94*size_value,1.27*size_value,.38*size_value,Color("#c1c6cb"),16)
	column(p+Vector3.UP*9.51*size_value,1.27*size_value,.28*size_value,.47*size_value,Color("#c1c6cb"),16)

func crane(p: Vector3) -> void:
	for offset in [-5.0,5.0]:
		var foot := p+Vector3(0,.6,offset)
		box(foot,Vector3(3.0,1.2,2.8),METAL,true)
		box(p+Vector3(0,7.4,offset),Vector3(1.22,14.4,1.24),ORANGE,true)
		beam(p+Vector3(0,13.7,offset),p+Vector3(-2,19.5,0),.64,ORANGE)
	box(p+Vector3(-6,13.9,0),Vector3(23.5,1.52,2.85),ORANGE)
	box(p+Vector3(-2,12.0,3.1),Vector3(3.4,2.6,2.6),IVORY)
	box(p+Vector3(-2,12.32,4.43),Vector3(3.15,1.25,.11),GLASS)
	beam(p+Vector3(-2,19.5,0),p+Vector3(-17.7,14.45,0),.15,METAL)
	beam(p+Vector3(-2,19.5,0),p+Vector3(5.5,14.45,0),.15,METAL)
	for side in [-1,1]:
		beam(p+Vector3(-13.1,13.2,side),p+Vector3(-13.1,9.25,side),.08,METAL)
	container(p+Vector3(-13.1,6.55,0),RED,PI*.5,false)
	if detailed:
		for side in [-1.38,1.38]:
			beam(p+Vector3(-17.5,15.38,side),p+Vector3(5.4,15.38,side),.08,YELLOW)
			for i in 13:
				beam(p+Vector3(-17+i*1.83,14.65,side),p+Vector3(-17+i*1.83,15.38,side),.07,YELLOW)
		for y in range(1,13):
			box(p+Vector3(.8,y,5),Vector3(.075,.08,.65),YELLOW)
		for z in [-5.0,5.0]:
			beam(p+Vector3(.25,1.2,z),p+Vector3(-6.3,13.2,0),.38,ORANGE)
			box(p+Vector3(0,2.08,z),Vector3(3.24,.39,3.11),ORANGE)
		for i in 12:
			var x := 1.10+sin(i*1.6)*.72
			box(p+Vector3(x,2.35+i*.86,-5.1),Vector3(1.43,.12,.92),ORANGE)
		beam(p+Vector3(-.72,1.0,-6.1),p+Vector3(2.18,13.60,-5.1),.115,YELLOW)
		box(p+Vector3(-13.1,9.30,0),Vector3(2.4,.30,4.0),YELLOW)
		box(p+Vector3(-13.1,14.82,0),Vector3(2.9,.76,1.77),METAL)
		for z in [-.55,.55]:
			box(p+Vector3(-16.1,15.77,z),Vector3(2.40,.56,.52),ORANGE.darkened(.18))
		for y in [12.26,12.81]:
			box(p+Vector3(-2,y,4.50),Vector3(3.14,.051,.041),METAL)
		for x in [-2.87,-1.84,-.81]:
			box(p+Vector3(x,12.34,4.504),Vector3(.07,1.25,.056),METAL)

func ship(p: Vector3) -> void:
	var facing := Basis(Vector3.UP,PI)
	var tr := Transform3D(facing,p)
	var hull := PackedVector2Array([Vector2(-4.6,-21),Vector2(3.5,-21),Vector2(5,-16),Vector2(5,14),Vector2(2.9,20),Vector2(0,22.4),Vector2(-3,19.4),Vector2(-5,13),Vector2(-5,-17)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in hull.size():
		var a := hull[i]
		var b := hull[(i+1)%hull.size()]
		var aa := tr*Vector3(a.x,3.75+maxf(0.0,a.y-7.5)*.064,a.y)
		var bb := tr*Vector3(b.x,3.75+maxf(0.0,b.y-7.5)*.064,b.y)
		var bottom_a := tr*Vector3(a.x*.83,-.18,a.y*.95)
		var bottom_b := tr*Vector3(b.x*.83,-.18,b.y*.95)
		var split_a := bottom_a.lerp(aa,.30)
		var split_b := bottom_b.lerp(bb,.30)
		st.set_color(Color("#253a56"))
		for v in [aa,bb,split_b,aa,split_b,split_a,aa,p+Vector3.UP*3.75,bb]:
			st.add_vertex(v)
		st.set_color(RED)
		for v in [split_a,split_b,bottom_b,split_a,bottom_b,bottom_a]:
			st.add_vertex(v)
	st.generate_normals()
	var hull_mat := StandardMaterial3D.new()
	hull_mat.vertex_color_use_as_albedo = true
	hull_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface(st.commit(),hull_mat)
	box(tr*Vector3(0,5.3,-13.7),Vector3(8.3,3.3,6.5),IVORY)
	box(tr*Vector3(0,7.2,-13),Vector3(9.2,1.75,5.1),IVORY)
	box(tr*Vector3(0,7.4,-10.42),Vector3(8.6,.86,.10),GLASS)
	column(tr*Vector3(2.8,8.9,-15),.62,.62,2.38,RED)
	column(tr*Vector3(2.8,10.05,-15),.65,.65,.38,METAL)
	for n in 3:
		for side in [-2,1]:
			container(tr*Vector3(side,3.72,n*6.2-5.9),[RED,DOCK_BLUE,TEAL][n],PI,false)
			if side==1 and n<2:
				container(tr*Vector3(side,6.3,n*6.2-5.9),RED,PI,false)
	if detailed:
		for end in [-1,1]:
			beam(tr*Vector3(0,4.0,19*end),tr*Vector3(0,9.3,19*end),.16,WHITE)
			beam(tr*Vector3(-1.4,7.4,19*end),tr*Vector3(1.4,7.4,19*end),.10,WHITE)
		beam(tr*Vector3(3.3,2.0,17),Vector3(-198,.63,p.z-17),.075,Color("#c5a674"))
		lettering("MAREA",tr*Vector3(-4.65,2.68,13.3),.79,WHITE,PI*.5)
		for side in [-1,1]:
			for i in 12:
				var z := -5.0+i*1.80
				var x: float = side*(4.80-maxf(0,z-13)*.24)
				var rail_y := 3.80+maxf(0,z-7.5)*.064
				beam(tr*Vector3(x,rail_y,z),tr*Vector3(x,rail_y+.6,z),.045,IVORY)
				if i<11:
					beam(tr*Vector3(x,rail_y+.57,z),tr*Vector3(x,rail_y+.62,z+1.77),.043,IVORY)

func tower(p: Vector3, w: float, d: float, h: float, mode: int) -> void:
	var stone := IVORY.lerp(Color("#b3adab"),mode*.12)
	if mode==0:
		tower_block(p,w,d,h,stone,Color("#28699e"),mode)
		return
	var podium := 4.2+h*.16
	tower_block(p,w,d,podium,stone,Color("#286c98"),mode)
	var core := p+Vector3.UP*podium+Vector3(w*.055,0,-d*.04)
	var main_height := h-podium
	tower_block(core,w*.74,d*.77,main_height,stone,Color("#1c6098"),mode)
	if mode==2:
		var crown := core+Vector3.UP*main_height+Vector3(-w*.058,0,0)
		tower_block(crown,w*.48,d*.56,3.8,stone.lightened(.10),Color("#286492"),mode)
		column(crown+Vector3.UP*5.25,.085,.065,3.2,METAL,8)

func tower_block(p: Vector3, w: float, d: float, h: float, stone: Color, blue: Color, style: int) -> void:
	box(p+Vector3.UP*h*.5,Vector3(w,h,d),stone,true)
	box(p+Vector3.UP*.205,Vector3(w+.24,.42,d+.24),stone.darkened(.17))
	box(p+Vector3.UP*(h+.12),Vector3(w+.41,.26,d+.46),stone.lightened(.20))
	box(p+Vector3.UP*(h+.31),Vector3(w*.84,.20,d*.82),stone.darkened(.10))
	var windows := ShaderMaterial.new()
	windows.shader = preload("res://assets/island_glass.gdshader")
	windows.set_shader_parameter("tint",blue)
	for i in 4:
		var rotation := i*PI*.5
		var face := Basis(Vector3.UP,rotation)
		var width := w if i%2==0 else d
		var front := d if i%2==0 else w
		var depth := front*.5+.053
		var glass_span := width*.91
		var pane := BoxMesh.new()
		pane.size = Vector3(glass_span,h-.83,.11)
		var window := surface(pane,windows)
		window.position = p+face*Vector3(0,h*.50,depth)
		window.rotation.y = rotation
		var bays := maxi(2,roundi(width/1.76))
		for j in range(1,bays):
			var x := glass_span*(float(j)/bays-.5)
			var fin := .115 if style==0 else .19 if j%2==0 else .076
			box(p+face*Vector3(x,h*.50,depth+.07),Vector3(fin,h-.60,.19),stone.darkened(.10),false,rotation)
		var floors := maxi(1,roundi(h/2.5))
		for j in range(1,floors):
			var band := .13 if style==0 else .26 if j%3==0 else .087
			box(p+face*Vector3(0,h*j/floors,depth+.071),Vector3(glass_span,band,.19),stone.darkened(.12),false,rotation)
		for edge in [-.5,.5]:
			box(p+face*Vector3(edge*glass_span,h*.50,depth+.072),Vector3(.34,h,.27),stone.lightened(.06),false,rotation)

func city() -> void:
	slab(Vector3(-76,0,-55),34,33,Color("#c5b7ad"))
	sidewalk(Vector3(-107,0,-60),2.6,99)
	sidewalk(Vector3(-93,0,-60),2.6,99)
	for entry in [[-122,-79,19,17,28,2],[-121,-52,17,19,16,0],[-124,-25,19,16,23,1],[-77,-85,18,16,24,1],
		[-55,-77,14,16,33,2],[-77,-25,20,19,13,0],[-43,-44,17,15,20,1],[-124,-101,14,12,12,0],
		[-66,-99,12,11,19,1],[-47,-99,15,12,24,2],[-33,-81,14,14,21,0],[-29,-65,11,13,33,2],
		[-130,-58,10,12,12,1],[-137,-85,12,13,20,2],[-128,-8,14,14,15,1],
		[-69,-11,11,10,11,0],[-51,-24,14,14,16,1],[-30,-33,10,13,12,0]]:
		tower(Vector3(entry[0],0,entry[1]),entry[2],entry[3],entry[4],entry[5])
	fountain(Vector3(-80.1,.09,-52.5))
	bank(Vector3(-56,0,-47.6))
	if not detailed:
		return
	slab(Vector3(-73.0,.079,-59),51,7.15,ASPHALT,.031)
	for i in 10:
		box(Vector3(-95+i*4.52,.125,-59),Vector3(1.72,.016,.105),YELLOW)
	for x in [-93.0,-52.0]:
		for i in 7:
			box(Vector3(x,.124,-61.8+i*.94),Vector3(1.65,.018,.48),WHITE)
	tower(Vector3(-84.5,.08,-72.6),13.1,10.5,8.0,0)
	for x in [-89,-85.8,-82.6,-79.4]:
		box(Vector3(x,1.30,-67.28),Vector3(2.77,2.52,.18),GLASS.darkened(.22))
		box(Vector3(x,2.82,-66.98),Vector3(3.0,.19,.67),Color("#d3c7b5"))
		box(Vector3(x,1.54,-67.13),Vector3(.09,2.31,.10),Color("#cabcab"))
		box(Vector3(x,.25,-66.95),Vector3(2.87,.36,.56),IVORY)
	for x in [-91.8,-77.7,-68.5,-59.4]:
		lamp(Vector3(x,.10,-65.0),0.0)
		civic_flag(Vector3(x,.10,-65.0),PI*.5)
	for p in [Vector3(-91.4,.11,-65.7),Vector3(-85,.11,-65.5),Vector3(-71.8,.11,-65.1),
		Vector3(-62.4,.11,-64.7),Vector3(-65.2,.11,-53.6)]:
		planter(p)
	for p in [Vector3(-72.3,.12,-50.2),Vector3(-59.7,.12,-55.7),Vector3(-48.3,.12,-52.7),
		Vector3(-71.0,.12,-70.3),Vector3(-58.0,.12,-66.3),Vector3(-91.6,.12,-52.8)]:
		box(p+Vector3.UP*.21,Vector3(2.30,.42,2.05),IVORY,true)
		broadleaf(p+Vector3.UP*.39,1.12)
	bench(Vector3(-88.8,.10,-65.55),0.0)
	for p in [Vector3(-68,.08,-52),Vector3(-58,.08,-63.9)]:
		bench(p)
	for z in [-91,-73,-55,-37,-20]:
		lamp(Vector3(-107,.12,z))
		civic_flag(Vector3(-107,.12,z),0.0)
	for z in [-68.5,-40.0]:
		for x in range(-104,-95):
			box(Vector3(x,.049,z),Vector3(.55,.017,2.4),WHITE)

func civic_flag(p: Vector3, yaw: float) -> void:
	var tr := Transform3D(Basis(Vector3.UP,yaw),p)
	beam(tr*Vector3(.01,3.21,.02),tr*Vector3(.82,3.21,.02),.057,METAL)
	box(tr*Vector3(.44,2.64,.02),Vector3(.65,1.14,.043),Color("#245284"),false,yaw)
	for y in [2.12,3.14]:
		box(tr*Vector3(.44,y,.03),Vector3(.65,.12,.064),YELLOW,false,yaw)
	lettering("✦",tr*Vector3(.44,2.64,.05),.47,YELLOW,yaw)

func bank(p: Vector3) -> void:
	var facade := Color("#dcd0bf")
	box(p+Vector3.UP*3.1,Vector3(9.8,6.2,12.4),facade,true)
	box(p+Vector3.UP*6.37,Vector3(10.3,.40,12.92),WHITE)
	box(p+Vector3.UP*.22,Vector3(10.07,.45,12.67),facade.darkened(.17))
	box(p+Vector3(-4.95,2.39,0),Vector3(.16,4.52,10.7),Color("#225b88"))
	box(p+Vector3(-5.4,.14,0),Vector3(1.15,.26,10.6),IVORY)
	box(p+Vector3(-5.4,4.92,0),Vector3(1.34,.49,11.1),WHITE)
	for z in [-5.0,-2.62,2.62,5.0]:
		column(p+Vector3(-5.35,2.59,z),.38,.33,4.55,facade,12)
		column(p+Vector3(-5.35,.35,z),.53,.52,.33,WHITE,12)
		column(p+Vector3(-5.35,4.64,z),.42,.51,.26,WHITE,12)
	box(p+Vector3(-5.04,1.38,0),Vector3(.09,2.54,2.65),Color("#204b62"))
	for z in [-1.22,0.0,1.22]:
		box(p+Vector3(-5.11,1.36,z),Vector3(.12,2.6,.075),Color("#bc944a"))
	box(p+Vector3(-5.12,2.63,0),Vector3(.12,.078,2.56),Color("#bc944a"))
	for x in [-2.7,.0,2.7]:
		box(p+Vector3(x,2.52,-6.24),Vector3(1.72,3.12,.13),Color("#1d5987"))
		box(p+Vector3(x,2.52,-6.34),Vector3(.081,3.15,.07),METAL)
	box(p+Vector3(-4.98,5.61,0),Vector3(.22,.85,6.6),facade.darkened(.24))
	lettering("BANCA DELLA RIVA",p+Vector3(-5.105,5.62,0),.55,Color("#ffce66"),-PI*.5)

func sidewalk(p: Vector3, w: float, depth: float) -> void:
	box(p+Vector3.UP*.015,Vector3(w,.16,depth),IVORY,false)
	if detailed:
		paving(p+Vector3.UP*.101,Vector2(w,depth),Color("#c8b9ae"))
	# The beveled collision strip allows the stock character to step over the curb.
	var slope := .16/(w*.5)
	for side in [-1,1]:
		box_collision(p+Vector3(side*w*.25,.007,0),Vector3(w*.5,.06,depth),Basis(Vector3.BACK,-side*atan(slope)))

func planter(p: Vector3) -> void:
	box(p+Vector3.UP*.2,Vector3(2.15,.4,1.15),IVORY,true)
	box(p+Vector3.UP*.43,Vector3(1.94,.085,.99),Color("#536932"))
	for i in 5:
		blob(p+Vector3((i-2)*.35,.62,sin(i)*.21),Vector3(.43,.47,.47),Color("#f18c9e").darkened((i%3)*.10))

func fountain(p: Vector3) -> void:
	basin_ring(p,[[3.48,.01],[3.58,.15],[3.58,.66],[3.54,.76],[3.42,.88],[3.20,.88],[3.16,.77],[3.16,.48]])
	basin_ring(p,[[.68,.46],[.72,.71],[.52,.88],[.45,1.32],[.83,1.57],[1.29,1.65],[1.46,1.79],[1.47,1.94],[1.34,2.01],[1.20,1.93],[1.20,1.82]])
	basin_ring(p,[[.38,1.79],[.34,2.02],[.26,2.33],[.52,2.49],[.77,2.59],[.8,2.75],[.69,2.81],[.58,2.72],[.58,2.61]])
	for level in [[3.17,.738],[1.33,1.925],[.69,2.733]]:
		fountain_water(p+Vector3.UP*level[1],level[0])
	var collision := CylinderShape3D.new()
	collision.radius = 3.58
	collision.height = .84
	var collider := CollisionShape3D.new()
	collider.shape = collision
	collider.position = p+Vector3.UP*.42
	solid.add_child(collider)
	var curtain := ShaderMaterial.new()
	curtain.shader = preload("res://assets/island_cascade.gdshader")
	if detailed:
		for i in 6:
			fountain_fall(p,1.37,1.90,1.90,.73,i*TAU/6.0,.21,curtain)
		for i in 5:
			fountain_fall(p,.71,2.73,.98,1.91,(i+.27)*TAU/5.0,.16,curtain)
	column(p+Vector3.UP*3.03,.095,.047,.59,Color("#7fe4ee"),10)

func basin_ring(p: Vector3, profile: Array) -> void:
	const SECTIONS := 36
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(1,profile.size()):
		var low: Array = profile[row-1]
		var high: Array = profile[row]
		for i in SECTIONS:
			var start := Vector3(cos(i*TAU/SECTIONS),0,sin(i*TAU/SECTIONS))
			var finish := Vector3(cos((i+1)*TAU/SECTIONS),0,sin((i+1)*TAU/SECTIONS))
			var a : Vector3 = p+start*low[0]+Vector3.UP*low[1]
			var b : Vector3 = p+finish*low[0]+Vector3.UP*low[1]
			var c : Vector3 = p+finish*high[0]+Vector3.UP*high[1]
			var d : Vector3 = p+start*high[0]+Vector3.UP*high[1]
			for v in [a,b,c,a,c,d]:
				st.add_vertex(v)
	st.generate_normals()
	surface(st.commit(),mat(Color("#cfcbc3")))

func fountain_water(p: Vector3, radius: float) -> void:
	var disk := CylinderMesh.new()
	disk.top_radius = radius
	disk.bottom_radius = radius
	disk.height = .032
	disk.radial_segments = 48
	disk.rings = 0
	var water_material := ShaderMaterial.new()
	water_material.shader = ocean_shader
	water_material.set_shader_parameter("terrain_detail",GROUND_DETAIL)
	water_material.set_shader_parameter("teal",Color("#17c4d2"))
	water_material.set_shader_parameter("deep",Color("#0d8caa"))
	water_material.set_shader_parameter("tiling",2.5)
	var node := surface(disk,water_material)
	node.position = p
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func fountain_fall(p: Vector3,r1: float,y1: float,r2: float,y2: float,angle: float,width: float,material: ShaderMaterial) -> void:
	var surface_tool := SurfaceTool.new()
	surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 4:
		var start := float(row)/4.0
		var finish := float(row+1)/4.0
		var a := fall_point(p,r1,y1,r2,y2,angle-width,start)
		var b := fall_point(p,r1,y1,r2,y2,angle+width,start)
		var c := fall_point(p,r1,y1,r2,y2,angle+width,finish)
		var d := fall_point(p,r1,y1,r2,y2,angle-width,finish)
		for vertex in [a,b,c,a,c,d]:
			surface_tool.add_vertex(vertex)
	surface_tool.generate_normals()
	surface(surface_tool.commit(),material).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func fall_point(p: Vector3,r1: float,y1: float,r2: float,y2: float,angle: float,amount: float) -> Vector3:
	var radius := lerpf(r1,r2,amount)
	return p+Vector3(radius*cos(angle),lerpf(y1,y2,amount*amount),radius*sin(angle))

func industry() -> void:
	# End the raised yard before the main road, leaving the full lane flush with the terrain.
	slab(Vector3(-123.9,0,59),39.2,53,ASPHALT)
	dock_warehouse(Vector3(-128,.08,44),23,16,BRICK,"07  ·  OFFICINE",0.0)
	dock_warehouse(Vector3(-144,.08,61),15,21,BRICK.darkened(.11),"02  ·  DEPOSITO",PI*.5)
	dock_warehouse(Vector3(-126,.08,83),18,11,BRICK.lightened(.10),"08  ·  RICAMBI",PI)
	for pos in [Vector3(-109.9,.10,65),Vector3(-110.5,.10,70),Vector3(-110.5,2.68,70)]:
		container(pos,TEAL if pos.y>2.0 else RED)
	for i in 5:
		var x := -143.0+i*9.15
		var z := 106.0+i%2*4.2
		house(Vector3(x,0,z),8.0,8.7,5.2+(i%3)*.9,[BRICK,Color("#bba578"),Color("#bc8d82")][i%3],PI)
	slab(Vector3(-81,0,70),20,13,TEAL)
	if detailed:
		for side in [-1,1]:
			box(Vector3(-81,.09,70+side*6.35),Vector3(19.9,.015,.11),WHITE)
			box(Vector3(-81+side*9.88,.09,70),Vector3(.11,.015,12.8),WHITE)
			beam(Vector3(-81+side*8.6,.1,70),Vector3(-81+side*8.6,2.55,70),.09,METAL)
			box(Vector3(-81+side*8.45,2.58,70),Vector3(.11,.66,1.02),WHITE)
		box(Vector3(-81,.09,70),Vector3(.11,.015,12.9),WHITE)
		fence(Vector3(-141,0,74),Vector3(-132,0,74))
		fence(Vector3(-114,0,74),Vector3(-107,0,74))
		fence(Vector3(-143,0,47),Vector3(-143,0,54))
		var wall := Vector3(-122.2,.09,76.4)
		box(wall+Vector3.UP*2.7,Vector3(.34,5.4,8.7),BRICK,true)
		var brick_material := ShaderMaterial.new()
		brick_material.shader = preload("res://assets/island_facade.gdshader")
		brick_material.set_shader_parameter("finish_detail",SCENERY_DETAIL)
		brick_material.set_shader_parameter("base_color",BRICK)
		brick_material.set_shader_parameter("brick",true)
		facade_panel(wall+Vector3(.176,2.7,0),Vector2(8.7,5.4),PI*.5,brick_material)
		box(wall+Vector3.UP*5.45,Vector3(.65,.25,8.85),IVORY)
		for z in [-2.84,.85]:
			box(wall+Vector3(.27,4.0,z),Vector3(.14,1.34,2.66),IVORY)
			box(wall+Vector3(.36,4.0,z),Vector3(.11,1.14,2.43),GLASS.darkened(.40))
			box(wall+Vector3(.43,4.0,z),Vector3(.065,1.12,.09),METAL)
		paint_decal(Vector3(-116.986,2.33,80.8), preload("res://assets/island/onda.svg"),Vector2(5.1,2.47),PI*.5)
		paint_decal(Vector3(-120.5,2.55,52.296),preload("res://assets/island/riva.svg"),Vector2(4.72,2.63),0.0)
		barrel(Vector3(-116.16,.11,80.3),DOCK_BLUE)
		barrel(Vector3(-116.28,.11,81.10),TEAL)
		pallet(wall+Vector3(1.02,0,-1.7))
		var pipe_base := wall+Vector3(.34,0,3.8)
		for z in [-.12,.12]:
			beam(pipe_base+Vector3(0,.14,z),pipe_base+Vector3(0,3.0,z),.12,METAL)
			beam(pipe_base+Vector3(0,3.0,z),pipe_base+Vector3(-.25,3.21,z-.32),.12,METAL)
		box(pipe_base+Vector3(.10,1.6,-.19),Vector3(.23,.71,.61),METAL)
		fence(Vector3(-132,0,68.9),Vector3(-122.5,0,72.1))
		fence(Vector3(-113.4,0,71.8),Vector3(-106,0,71.8))
		for p in [Vector3(-121.9,.10,71.1),Vector3(-112.9,.10,72.3)]:
			bollard(p)
		lamp(Vector3(-120.5,.1,74.9))
		lamp(Vector3(-110.5,.1,57.7),PI)
		pallet(Vector3(-137,.1,54))
		pallet(Vector3(-117,.1,52))
		for x in [-137,-119,-115]:
			column(Vector3(x,.48,54),.18,.18,.79,YELLOW,10)
		for z in [55.0,58.,61.,64.0,67.1,70.5,74.5]:
			box(Vector3(-118.4,.109,z),Vector3(.12,.012,1.4),WHITE)
		water_tower(Vector3(-112,0,41),1.25)
		for x in range(-147,-106,4):
			crag(Vector3(x,1.6,32.8+cos(x)*1.1),Vector3(6.7,5.2,6.2),ROCK,x)
			pine(Vector3(x,4.1,31.8),.9+rng.randf()*.42,rng.randf())

	signboard(Vector3(-108,.09,80),"OFFICINE  /  QUARTIERE SUD",PI*.5)

func paint_decal(p: Vector3,texture: Texture2D,dims: Vector2,yaw: float) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.alpha_scissor_threshold = .21
	material.roughness = 1.0
	var panel := QuadMesh.new()
	panel.size = dims
	var face := surface(panel,material)
	face.position = p
	face.rotation.y = yaw
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func mural(p: Vector3, text: String, h: float, accent: Color, yaw := 0.0) -> void:
	for i in text.length():
		var point := p+Vector3((i-1.5)*h*.66,sin(i*2.0)*.20,0).rotated(Vector3.UP,yaw)
		blob(point,Vector3(.77,1.33,.04),Color("#423455"),yaw)
		lettering(text[i],point+Vector3(0,0,.042).rotated(Vector3.UP,yaw),h,accent,yaw)

func beach() -> void:
	var sand_z := -145.0
	box(Vector3(-13,-.09,-127),Vector3(41,.30,4.0),IVORY)
	if detailed:
		paving(Vector3(-13,.069,-127),Vector2(41,4.0),Color("#c3b4a9"))
	for side in [-1,1]:
		var start := STAIR_TOP+Vector3(side*2.69,.035,-1.23)
		var finish := STAIR_BOTTOM+Vector3(side*2.69,.06,.32)
		beam(start+Vector3.UP*.62,finish+Vector3.UP*.62,.13,IVORY)
		beam(start+Vector3.UP*.14,finish+Vector3.UP*.14,.16,IVORY)
		for index in 26:
			var p := start.lerp(finish,index/25.0)
			box(p+Vector3.UP*.38,Vector3(.105,.57,.10),IVORY)
		for endpoint in [start,finish]:
			box(endpoint+Vector3.UP*.35,Vector3(.43,.88,.44),IVORY)
			box(endpoint+Vector3.UP*.82,Vector3(.56,.15,.57),WHITE)
		var rail_pitch := -atan2(start.y-finish.y,start.z-finish.z)
		box_collision(start.lerp(finish,.5)+Vector3.UP*.37,Vector3(.16,.76,start.distance_to(finish)),Basis(Vector3.RIGHT,rail_pitch))
		beam(Vector3(-13+side*3,.74,-129.3),Vector3(-13+side*19.7,.74,-129.3),.16,IVORY)
		for index in 11:
			box(Vector3(-13+side*(3.25+index*1.6),.42,-129.3),Vector3(.13,.74,.15),IVORY)
		box_collision(Vector3(-13+side*11.35,.43,-129.3),Vector3(16.7,.78,.15))
	var stair_length := STAIR_TOP.distance_to(STAIR_BOTTOM)
	for index in 15:
		var center := STAIR_TOP.lerp(STAIR_BOTTOM,(index+.5)/15.0)
		var tread := Color("#cebbab").darkened((index%2)*.04)
		box(center-Vector3.UP*.13,Vector3(5.30,.25,stair_length/15.0),tread)
		box(center+Vector3(0,-.013,-stair_length/30.0+.04),Vector3(5.3,.018,.062),tread.darkened(.16))
	var ramp_pitch := -atan2(STAIR_TOP.y-STAIR_BOTTOM.y,STAIR_TOP.z-STAIR_BOTTOM.z)
	var ramp_basis := Basis(Vector3.RIGHT,ramp_pitch)
	box_collision((STAIR_TOP+STAIR_BOTTOM)*.5-ramp_basis.y*.07,Vector3(5.30,.14,stair_length),ramp_basis)
	signboard(Vector3(-33,.10,-127),"SPIAGGIA  /  LIDO",0.0)
	coastal_headland()
	for entry in [[-36,-139],[-27,-147],[-5,-147],[8,-146],[18,-139]]:
		var p := Vector2(entry[0],entry[1])
		palm(Vector3(p.x,ground(p),p.y),rng.randf_range(.85,1.14))
	for i in 6:
		var p := Vector2(-40+i*7.7,sand_z-2.8+sin(i*2.0)*2.1)
		if absf(p.x+13)>3.5:
			umbrella(Vector3(p.x,ground(p),p.y),[RED,Color("#df668f"),ORANGE,TEAL][i%4])
	if detailed:
		for x in [-30,-21,-5,2]:
			lamp(Vector3(x,.1,-126.5),PI*.5)
			bench(Vector3(x,.10,-127.6),0.0)
		for x in [-40,-31,-22]:
			house(Vector3(x,0,-110),7.2,8.4,4.5,[Color("#d79560"),Color("#c8685c"),Color("#6f9fa4")][abs(x)%3],PI)
		lido_promenade()
		for p in [Vector3(-16.65,-.75,-132.6),Vector3(-7.37,-.63,-131.6)]:
			box(p+Vector3.UP*.29,Vector3(1.76,.67,1.81),IVORY,true)
			palm(p+Vector3.UP*.62,1.06)
			shrub(p+Vector3.UP*.65,.98)
		umbrella(Vector3(-16.1,ground(Vector2(-16.1,-143.5)),-143.5),Color("#db669a"),1.35)
		umbrella(Vector3(1.2,ground(Vector2(1.2,-146.0)),-146.0),ORANGE,1.20)
		sailboat(Vector3(24,SEA_LEVEL,-185))
		blimp(Vector3(11,26,-201))
		blob(Vector3(-7.3,ground(Vector2(-7.3,-146.0))+.27,-146),Vector3(.54,.54,.54),Color("#eb9750"))
		for i in 7:
			var p := Vector2(18+i*2.6,-146+sin(i)*2.1)
			blob(Vector3(p.x,ground(p)+.1,p.y),Vector3(3.2+i*.34,1.8+i*.18,2.4+i*.25),ROCK,i)

func coastal_headland() -> void:
	var crown := Vector3(21.3,9.4,-169.4)
	for i in 9:
		var z := -177.5+i*2.55
		var point := Vector3(21.3+sin(i*.67)*2.0,2.3,z)
		crag(point,Vector3(7.5,14.2+sin(i*1.6)*2.35,7.7),ROCK,i*.68)
		blob(point+Vector3(-3.2,-2.36,0),Vector3(4.5,3.8,5.8),ROCK.lightened(.08),i)
		var upper := Vector3(24.4+sin(i*.91)*1.9,8.35,z)
		crag(upper,Vector3(8.7,2.00,9.1),Color("#849e4a"),i*.4)
		pine(upper+Vector3.UP*.85,.75+i%3*.13,i%4*.18)
	for i in 6:
		crag(Vector3(31.3+(i%2)*4.5,3.0,-176+i*3.6),Vector3(7.8,10.5,7.8),ROCK.darkened(.06),i)
	for i in 4:
		crag(Vector3(29.0+i*1.7,.36,-151.4-i*2.35),Vector3(8.7,7.3,9.5),ROCK.darkened(.054),i*.5)
	lighthouse(crown)

func lido_promenade() -> void:
	slab(Vector3(-24.4,0,-147.1),6.2,36.4,Color("#c5b8af"),.11)
	box(Vector3(-21.28,-1.03,-147.1),Vector3(.32,2.22,36.4),IVORY,true)
	beam(Vector3(-21.12,.97,-129.4),Vector3(-21.12,.97,-164.9),.16,IVORY)
	for i in 62:
		box(Vector3(-21.12,.5,-129.4-i*.574),Vector3(.11,.88,.12),IVORY)
	for i in 5:
		var p := Vector3(-31.7,.08,-134.5-i*6.05)
		var color: Color = [Color("#dca468"),Color("#c97465"),Color("#769dac"),Color("#d6aa73"),Color("#a1a982")][i]
		house(p,6.1,7.8,4.0+(i%3)*.65,color,PI*.5)
		box(p+Vector3(4.0,1.14,0),Vector3(.12,2.12,4.8),GLASS.darkened(.22))
		for j in 10:
			var stripe := Color("#d86760") if j%2==0 else WHITE
			piece(cube,p+Vector3(4.68,2.29,(j-4.5)*.49),Vector3(1.47,.10,.49),stripe,Basis(Vector3.BACK,-.24))
		lamp(Vector3(-22.7,.11,p.z-1.6),PI*.5)
		bench(Vector3(-23.3,.11,p.z+1.6),PI*.5)
		if i<4:
			palm(Vector3(-19.6,ground(Vector2(-19.6,p.z-2.2)),p.z-2.2),.73+(i%3)*.09)

func sailboat(p: Vector3) -> void:
	column(p+Vector3.UP*.10,.64,.85,.67,RED,6,Basis(Vector3.UP,PI*.5).scaled_local(Vector3(3.1,1,1)))
	column(p+Vector3.UP*.36,.82,.79,.13,WHITE,6,Basis(Vector3.UP,PI*.5).scaled_local(Vector3(3.06,1,1)))
	beam(p+Vector3.UP*.39,p+Vector3.UP*5.15,.066,METAL)
	var canvas := SurfaceTool.new()
	canvas.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in [Vector3(.07,.55,0),Vector3(.07,4.92,0),Vector3(2.42,.62,.18),
		Vector3(-.12,.52,0),Vector3(-.12,3.55,0),Vector3(-1.75,.52,.06)]:
		canvas.add_vertex(p+vertex)
	canvas.generate_normals()
	var fabric := mat(WHITE)
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface(canvas.commit(),fabric)

func palm(p: Vector3, factor: float) -> void:
	if palm_canopy==null:
		palm_canopy = build_palm_canopy()
		palm_trunk = build_palm_trunk()
		if has_meta(&"unified_outskirts"):
			palm_canopy_near = build_folded_palm58()
	var yaw := fposmod(p.x*.62+p.z*.38,TAU)
	var basis := Basis(Vector3.UP,yaw)
	var green := Color("#577c3a").lerp(Color("#a2bc55"),.5+.5*sin(p.z*.41+p.x*.15))
	piece(palm_trunk,p,Vector3.ONE*factor,WOOD,basis)
	piece(palm_canopy_near if palm_canopy_near else palm_canopy,p+basis*Vector3(.66,4.55,.18)*factor,Vector3.ONE*factor,green,basis)

func build_palm_trunk() -> ArrayMesh:
	var trunk := SurfaceTool.new()
	trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	var segments := 8 if lean_rendering else 11
	for row in segments+1:
		var t := float(row)/segments
		var sway := Vector3(.66*t*t,4.55*t,.18*t)
		var radius := lerpf(.30,.155,t)*(.94 if row%3==2 else 1.06)
		var ring := PackedVector3Array()
		for i in 8:
			var edge := Vector2.from_angle(i*TAU/8.0)*radius
			ring.append(sway+Vector3(edge.x,.03*cos(i*TAU/8.0),edge.y))
		rings.append(ring)
	for row in range(1,rings.size()):
		for i in 8:
			var next := (i+1)%8
			trunk.set_smooth_group(-1)
			trunk.set_color(Color.WHITE.darkened(.24 if row%3==2 else .06*(i%3)))
			for corner in [rings[row-1][i],rings[row-1][next],rings[row][next],
					rings[row-1][i],rings[row][next],rings[row][i]]:
				trunk.add_vertex(corner)
	trunk.generate_normals()
	return trunk.commit()

func build_palm_canopy() -> ArrayMesh:
	var crown := SurfaceTool.new()
	crown.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := 6 if lean_rendering else 8
	var segments := 5 if lean_rendering else 6
	for leaf in leaves:
		var yaw := TAU*leaf/leaves+.12*sin(leaf*4.5)
		var size_value := .78+.23*sin(leaf*2.7)+leaf%3*.045
		var lift := .24 if leaf%3==0 else -.10
		for row in segments:
			for side in [-1.0,1.0]:
				var start := float(row)/segments
				var finish := (row+1.0)/segments
				var a := frond_point(yaw,size_value,start,0,lift)
				var b := frond_point(yaw,size_value,start,side,lift)
				var c := frond_point(yaw,size_value,finish,side,lift)
				var d := frond_point(yaw,size_value,finish,0,lift)
				crown.set_smooth_group(-1)
				crown.set_color(Color.WHITE.darkened(.10 if side<0.0 else .025))
				for vertex in [a,b,c,a,c,d]:
					crown.add_vertex(vertex)
				crown.set_color(Color.WHITE.darkened(.25 if side<0.0 else .17))
				for vertex in [c,b,a,d,c,a]:
					crown.add_vertex(vertex+Vector3.DOWN*.026)
	crown.generate_normals()
	return crown.commit()

func build_folded_palm58() -> ArrayMesh:
	# Two age layers. Rounded folded blades have an actual thickness and
	# continuous normals, not a row of saw-shaped, paper-thin quads.
	var surface58:=SurfaceTool.new()
	surface58.begin(Mesh.PRIMITIVE_TRIANGLES)
	for leaf in 10:
		var outer:=leaf<7
		var yaw:=TAU*float(leaf)/7.+.135*sin(float(leaf)*4.91) if outer else TAU*float(leaf-7)/3.+.24
		var extent:=2.70+.39*sin(float(leaf)*2.71) if outer else 1.63+.14*sin(float(leaf)*3.40)
		var raise:=.72+float(leaf%3)*.10 if outer else 1.01
		var sag:=.97+.16*float(leaf%3) if outer else .17
		var arch_tip:=.0 if outer else .84
		var tint:=Color("#eaf3bb").lightened(float(leaf%3)*.053) if outer else Color("#edffc3")
		var rings:=9 if outer else 7
		var previous:Array[Vector3]=[]
		var previous_normals:Array[Vector3]=[]
		for segment_index in rings+1:
			var u:=float(segment_index)/float(rings)
			var profile:=maxf(.065,sin(pow(u,.78)*PI)*(.70 if outer else .42))
			if segment_index==rings: profile=.022
			if segment_index==0: profile=.19 if outer else .13
			var arc:=sin(u*PI)*raise-u*u*sag+u*arch_tip
			var arc_slope:float=(cos(u*PI)*PI*raise-2.*u*sag+arch_tip)/extent
			var drift:=sin(u*1.83)*(.16 if leaf%2==0 else -.15)
			var thickness:=lerpf(.056,.013,u)+profile*.105
			var crown:Array[Vector3]=[]
			var normals:Array[Vector3]=[]
			for j in 8:
				var theta:=TAU*float(j)/8.
				var lateral:=cos(theta)
				var rise:=sin(theta)
				var local:=Vector3(u*extent+.05*absf(lateral)*u,arc+rise*thickness-absf(lateral)*profile*.29,drift+lateral*profile)
				var n:=Vector3(-arc_slope*rise,rise,lateral*.73+rise*signf(lateral)*.20).normalized()
				crown.append(local.rotated(Vector3.UP,yaw))
				normals.append(n.rotated(Vector3.UP,yaw))
			if segment_index>0:
				for ring_index in 8:
					var next: int=(ring_index+1)%8
					var points:Array[Vector3]=[previous[ring_index],crown[ring_index],crown[next],previous[next]]
					var norms:Array[Vector3]=[previous_normals[ring_index],normals[ring_index],normals[next],previous_normals[next]]
					var side:=Vector3.UP.dot(norms[0]+norms[1]+norms[2]+norms[3])*.25
					var ink:=tint.darkened(.12-.075*side)
					var face_normal:Vector3=(points[2]-points[0]).cross(points[1]-points[0])
					var order:=[0,1,2,0,2,3] if face_normal.dot(norms[0]+norms[1]+norms[2]+norms[3])>0. else [0,2,1,0,3,2]
					for v in order:
						surface58.set_color(ink)
						surface58.set_normal(norms[v])
						surface58.add_vertex(points[v])
			previous=crown
			previous_normals=normals
	surface58.index()
	var crown58:=surface58.commit()
	crown58.resource_name="Rounded layered palm crown"
	return crown58

func frond_point(yaw: float, factor: float, t: float, side: float, lift: float) -> Vector3:
	var wing := sin(t*PI)*(.30+.24*float(roundi(t*(5 if lean_rendering else 6))%2))
	var arc := sin(t*PI)*.74-t*t*(.94-lift)-absf(side)*wing*.64+t*lift
	return Vector3(t*3.06,arc,side*wing).rotated(Vector3.UP,yaw)*factor

func umbrella(p: Vector3, color: Color, span := 1.0) -> void:
	var lively := [Color("#be386b"),Color("#e6803b"),Color("#298b99"),Color("#7f659f")]
	if color.s<.42:
		color = color.lerp(lively[posmod(floori(p.x*.62+p.z*.29),lively.size())],.79)
	column(p+Vector3.UP*.91,.06,.06,1.82,WOOD,8)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var a := TAU*i/8.0
		var b := TAU*(i+1)/8.0
		var edge := p+Vector3(cos(a)*1.20*span,1.59,sin(a)*1.20*span)
		var next := p+Vector3(cos(b)*1.20*span,1.59,sin(b)*1.20*span)
		var crown := p+Vector3.UP*2.09
		var back := crown.lerp(edge,.54)+Vector3.UP*.105
		var front := crown.lerp(next,.54)+Vector3.UP*.105
		var shade := color if i%2==0 else Color("#eacfae")
		st.set_color(shade)
		for point in [crown,back,front,back,edge,next,back,next,front]:
			st.add_vertex(point)
		st.set_color(shade.darkened(.19))
		var skirt := edge-Vector3.UP*.177
		var skirt_end := next-Vector3.UP*.177
		var hem := (skirt+skirt_end)*.5+Vector3.UP*.062
		for point in [edge,next,hem,edge,hem,skirt,next,skirt_end,hem]:
			st.add_vertex(point)
	st.generate_normals()
	var fabric := StandardMaterial3D.new()
	fabric.vertex_color_use_as_albedo = true
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric.roughness = .86
	surface(st.commit(),fabric)
	column(p+Vector3.UP*2.115,.103,.057,.091,METAL,8)
	for side in [-.67,.67]:
		box(p+Vector3(side,.15,.78),Vector3(.61,.20,1.18),WOOD)
		beam(p+Vector3(side,.27,.39),p+Vector3(side,.65,-.04),.12,WOOD,.62)

func lighthouse(p: Vector3) -> void:
	for offset in [Vector3(-4,-2,0),Vector3(3,-2,3),Vector3(1,-2,-3),Vector3(5,-3,-5)]:
		blob(p+offset,Vector3(11,7,10),ROCK,offset.x)
	column(p-Vector3.UP*.35,2.45,2.30,.70,IVORY)
	for i in 4:
		column(p+Vector3.UP*(.80+i*1.65),1.85-i*.13,1.72-i*.13,1.65,IVORY if i%2==0 else RED)
	column(p+Vector3.UP*6.69,1.72,1.75,.37,METAL)
	column(p+Vector3.UP*7.51,1.12,1.12,1.26,GLASS)
	column(p+Vector3.UP*8.48,1.42,.16,.89,RED)
	column(p+Vector3.UP*8.99,.12,.08,.23,YELLOW)
	for i in 10:
		var angle := TAU*i/10.
		var direction := Vector3(cos(angle),0,sin(angle))
		beam(p+direction*1.67+Vector3.UP*6.81,p+direction*1.67+Vector3.UP*7.42,.055,METAL)

func forest() -> void:
	water(Rect2(82,-33,41,44),POND_HEIGHT,Color("#24adb8"),Color("#176ba0"),.8,.28)
	var walking_path := smooth_route([Vector2(45,28),Vector2(63,15),Vector2(73,10),Vector2(79,6),Vector2(82,2),Vector2(85,1)],false)
	ribbon(walking_path,3.5,.044,Color("#c7a077"))
	var trail := smooth_route([Vector2(119,1),Vector2(126,0),Vector2(130,-7),Vector2(132,-25),Vector2(135,-37),Vector2(138,-49),
		Vector2(134,-63),Vector2(127,-72),Vector2(115,-78),Vector2(104,-74),Vector2(106,-62),Vector2(115,-60)],false)
	ribbon(trail,3.3,.044,Color("#c7a077"))
	bridge()
	var fall := Vector3(110,0,-28)
	for i in 12:
		var x := 83.0+i*3.67
		var z := -28.0+cos(i*.49)*4.0
		var h := 10.1+sin(i*.64)*2.4
		crag(Vector3(x,2.75,z),Vector3(6.6,h,8.8),ROCK.lightened(.026*(i%4)),i*.52)
		var ledge := Vector3(x,3.6+h*.48,z-2.6)
		crag(ledge,Vector3(7.7,2.8,9.1),Color("#7f9d4c"),i*.65)
		pine(ledge+Vector3.UP*1.25,1.05+i%3*.16,i%4*.2)
		pine(ledge+Vector3(-2.2,1.0,-5.2),.84+i%4*.12,i%3*.2)
	cascade(fall)
	forest_marker(Vector3(79.65,.03,4.0))
	for p in [Vector2(76.4,6.6),Vector2(77.9,-1.7),Vector2(80,-8),Vector2(80,-15),Vector2(81,11),
		Vector2(116,7.7),Vector2(122,7),Vector2(126,-9),Vector2(125,-18),Vector2(121,-22),Vector2(90,14),Vector2(95,14),
		Vector2(122,11),Vector2(119,11),Vector2(124,4.4)]:
		pine(Vector3(p.x,ground(p),p.y),rng.randf_range(1.22,1.82),rng.randf(),true)
	if detailed:
		for i in 26:
			var theta := TAU*i/26.
			var p := POOL_CENTER+Vector2(cos(theta),sin(theta))*POOL_RADII*1.08
			if absf(p.y-1)<3.15:
				continue
			var rock := Vector3(p.x,ground(p)+.1,p.y)
			crag(rock,Vector3(rng.randf_range(1.45,3.2),rng.randf_range(.85,1.85),2.1),ROCK,theta)
			shrub(rock+Vector3(cos(theta)*2.1,.22,sin(theta)*2.1),.85)
		for p in [Vector2(79,6),Vector2(82.6,6),Vector2(88,5.2),Vector2(83,-1.9),Vector2(92,6),Vector2(118,5),Vector2(115,-2)]:
			var point := Vector3(p.x,ground(p),p.y)
			for i in 8:
				var spread := Vector3(cos(i*2.4),0,sin(i*2.4))*(.2+i*.04)
				var blade := point+spread
				beam(blade,blade+spread*.55+Vector3.UP*(.20+i%4*.073),.04,Color("#869d36"),.13)
		crag(Vector3(81.2,.25,9.5),Vector3(2.6,2.0,3.0),ROCK,.6)
		crag(Vector3(77.5,.12,3.7),Vector3(1.6,1.1,1.5),ROCK,2.0)
		bench(Vector3(115,ground(Vector2(115,-60)),-60),PI)
		box_collision(Vector3(104,2.2,-29.2),Vector3(26.0,7.0,5.0))

func forest_marker(p: Vector3) -> void:
	var face := Transform3D(Basis(Vector3.UP,-.65),p)
	box(p+Vector3.UP*.86,Vector3(.13,1.72,.13),WOOD)
	for height in [1.32,.81]:
		box(face*Vector3(0,height,0),Vector3(.59,.36,.12),Color("#8b634b"),false,-.65)
	lettering("▲",face*Vector3(0,1.32,.07),.26,WHITE,-.65)
	lettering("→",face*Vector3(0,.81,.07),.25,WHITE,-.65)

func crag(p: Vector3, dimensions: Vector3, color: Color, yaw: float) -> void:
	var rotation := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,sin(yaw*2.0)*.20)*Basis(Vector3.BACK,cos(yaw*2.4)*.17)
	piece(cliff_mesh,p,dimensions,color,rotation)

func shrub(p: Vector3, factor: float) -> void:
	var heading := fposmod(p.x*.392+p.z*.283,TAU)
	var tone := Color("#6c9b3b").lerp(Color("#8da94b"),.5+.5*cos(p.x*.454-p.z*.128))
	piece(ExteriorKit.mesh_for(&"garden_shrub"),p,Vector3.ONE*factor,tone,Basis(Vector3.UP,heading))

func cascade(p: Vector3) -> void:
	var lip := Vector3(0,7.29,1.27)
	var crest := Vector3(0,5.7,2.17)
	var chute := Vector3(0,.03,4.1)
	var base := Vector3(0,-1.17,5.05)
	var strips: Array[Vector3] = [lip,crest,chute,base]
	var width: Array[float] = [5.7,6.0,6.27,6.73]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(1,strips.size()):
		var a := p+strips[row-1]-Vector3.RIGHT*width[row-1]*.5
		var b := p+strips[row-1]+Vector3.RIGHT*width[row-1]*.5
		var c := p+strips[row]+Vector3.RIGHT*width[row]*.5
		var d := p+strips[row]-Vector3.RIGHT*width[row]*.5
		for vertex in [a,b,c,a,c,d]:
			st.add_vertex(vertex)
	st.generate_normals()
	var foam := ShaderMaterial.new()
	foam.shader = preload("res://assets/island_cascade.gdshader")
	surface(st.commit(),foam)
	for i in 9:
		var x := (i-4.0)*.71
		blob(p+Vector3(x,-1.06,5+cos(i*6.0)*.55),Vector3(1.32,.82,1.42),Color("#c8eef0"),i)

func bridge() -> void:
	var center := Vector3(102,.08,1)
	box_collision(center-Vector3.UP*.17,Vector3(35.0,.24,4.18))
	for i in 51:
		box(center+Vector3((i-25)*.69,-.066,0),Vector3(.666,.14,4.35),WOOD.lightened(.018*(i%5)))
	for side in [-1,1]:
		var edge := center+Vector3(0,0,side*2.13)
		box_collision(edge+Vector3.UP*.48,Vector3(34.85,.98,.18))
		for y in [.49,.93]:
			box(edge+Vector3.UP*y,Vector3(34.85,.16,.15),WOOD)
		for i in 11:
			var x := -17.35+i*3.47
			box(edge+Vector3(x,.51,0),Vector3(.28,1.2,.27),WOOD.darkened(.13))
			if i%2==0:
				box(edge+Vector3(x,-.75,0),Vector3(.4,1.5,.4),WOOD.darkened(.27))

func airfield() -> void:
	slab(Vector3(59,0,-69),41,45,ASPHALT)
	hangar(Vector3(48,.08,-75),13,15,"H-02")
	hangar(Vector3(66,.08,-75),17,20,"H-01")
	var tower_point := Vector3(49.8,2.4,-87.5)
	box(tower_point-Vector3.UP*1.2,Vector3(4.0,2.4,4.0),IVORY,true)
	box(tower_point+Vector3.UP*4.8,Vector3(3.7,9.6,3.7),IVORY,true)
	box(tower_point+Vector3.UP*9.5,Vector3(6,2.6,5.8),METAL)
	box(tower_point+Vector3(0,9.84,2.96),Vector3(5.44,1.46,.11),GLASS)
	box(tower_point+Vector3.UP*10.99,Vector3(6.32,.48,6.1),IVORY)
	beam(tower_point+Vector3.UP*11.1,tower_point+Vector3.UP*14.1,.09,METAL)
	if not has_meta(&"dedicated_radome"):
		var radar := Vector3(65.0,11.3,-94.5)
		for side in [-1,1]:
			for z in [-1,1]:
				beam(radar+Vector3(side*2.7,0,z*2.7),radar+Vector3(side*1.8,7.3,z*1.8),.19,METAL)
				beam(radar+Vector3(side*2.7,0,z*2.7),radar+Vector3(-side*1.8,7.3,z*1.8),.13,METAL)
		box(radar+Vector3.UP*7.15,Vector3(5,.35,5),METAL)
		for side in [-1,1]:
			beam(radar+Vector3(-2.44,7.63,2.44*side),radar+Vector3(2.44,7.63,2.44*side),.085,YELLOW)
			beam(radar+Vector3(side*2.44,7.63,-2.44),radar+Vector3(side*2.44,7.63,2.44),.085,YELLOW)
		radar_dome(radar+Vector3.UP*9.73)
	signboard(Vector3(39,.1,-49),"AERODROMO  /  ACCESSO",0.0)
	if detailed:
		fence(Vector3(42,0,-47),Vector3(47,0,-47))
		fence(Vector3(66,0,-47),Vector3(79,0,-47))
		fence(Vector3(79,0,-47),Vector3(79,0,-86))
		lamp(Vector3(72,.08,-54),PI)
		pallet(Vector3(42,.11,-64))
		pallet(Vector3(71,.11,-65))
		cargo_plane(Vector3(66,.08,-73.8))
		airfield_forecourt()

		column(Vector3(74,.105,-56.5),3.8,3.8,.023,YELLOW,24)
		column(Vector3(74,.12,-56.5),3.56,3.56,.022,ASPHALT,24)
		for side in [-1,1]:
			box(Vector3(74+side*.54,.144,-56.5),Vector3(.20,.015,2.0),WHITE)
		box(Vector3(74,.144,-56.5),Vector3(1.16,.015,.21),WHITE)

func radar_dome(base: Vector3) -> void:
	blob(base,Vector3(6.6,5.5,6.6),WHITE)

func airfield_forecourt() -> void:
	var p := Vector3(44.9,.10,-46.6)
	var base := Color("#6d7780")
	box(p+Vector3.UP*1.35,Vector3(5.3,2.70,4.05),base,true)
	box(p+Vector3.UP*2.78,Vector3(5.75,.34,4.51),IVORY)
	box(p+Vector3(2.69,1.52,0),Vector3(.12,1.26,3.54),Color("#235473"))
	box(p+Vector3(0,1.52,2.08),Vector3(4.68,1.26,.14),Color("#235473"))
	for a in [-1,0,1]:
		box(p+Vector3(2.77,1.52,1.25*a),Vector3(.09,1.28,.074),IVORY)
		box(p+Vector3(1.46*a,1.52,2.17),Vector3(.076,1.28,.08),IVORY)
	box(p+Vector3(2.78,2.44,1.05),Vector3(.27,.20,.64),METAL)
	luminous_box(p+Vector3(2.88,2.34,1.05),Vector3(.24,.041,.53),0.0)
	bollard(p+Vector3(3.12,0,2.14))
	bollard(p+Vector3(3.22,0,-1.95))
	for i in 11:
		var x := 49.0+i*.96
		var z := -48.6-sin(i/9.0)*2.65
		box(Vector3(x,.106,z),Vector3(.37,.017,1.31),YELLOW,false,-.52)
	for i in 12:
		var x := 51.5+i*2.25
		var z := -56.0+cos(i*.18)*3.45
		var next := Vector3(x+2.25,.102,-56.0+cos((i+1)*.18)*3.45)
		beam(Vector3(x,.102,z),next,.035,YELLOW,.13)
		if i%3==0:
			column(Vector3(x,.202,z),.20,.12,.19,ORANGE,10)
	for i in 10:
		var x := 48.5+i*5.0
		var z := -94.5-sin(i*.61)*1.7
		var y := 2.45+cos(i*.69)*1.7
		crag(Vector3(x,y,z),Vector3(8.4,10.4,8.2),ROCK,i*.74)
		crag(Vector3(x,y+5.1,z-1.6),Vector3(9.2,2.8,8.7),Color("#819e4e"),i*.38)
		for shift in [-2.1,1.8]:
			pine(Vector3(x+shift,y+6.05,z+sin(shift)*2.5),.75+i%3*.15,i%4*.19)
	for spot in [Vector3(49,.08,-62),Vector3(77,.08,-52)]:
		beam(spot,spot+Vector3.UP*4.6,.105,METAL)
		for x in [-.32,.32]:
			box(spot+Vector3(x,4.48,0),Vector3(.48,.35,.23),METAL)
			luminous_box(spot+Vector3(x,4.48,.13),Vector3(.40,.27,.055),0.0)

func cargo_plane(p: Vector3) -> void:
	var olive := Color("#82906c")
	blob(p+Vector3.UP*1.50,Vector3(2.05,2.2,10.8),olive)
	blob(p+Vector3(0,1.87,3.60),Vector3(1.56,1.16,2.56),olive.lightened(.12))
	box(p+Vector3(0,2.08,4.43),Vector3(1.24,.46,.17),GLASS.darkened(.44))
	box(p+Vector3(0,2.08,.14),Vector3(13.0,.29,2.45),olive)
	box(p+Vector3(0,2.06,-4.12),Vector3(4.65,.16,1.42),olive)
	beam(p+Vector3(0,1.87,-4.11),p+Vector3(0,4.0,-4.72),.21,olive,1.50)
	for side in [-1,1]:
		var nacelle := p+Vector3(side*2.65,1.90,1.10)
		blob(nacelle,Vector3(.9,.89,2.74),olive.darkened(.17))
		for angle in [0.0,PI*.5]:
			piece(cube,nacelle+Vector3.BACK*1.39,Vector3(.14,1.53,.10),METAL,Basis(Vector3.BACK,angle+PI*.22))
		box(p+Vector3(side*.74,.43,.93),Vector3(.42,.70,.70),METAL)

func hangar(p: Vector3, width: float, length: float, title: String) -> void:
	var step := PI/12.
	var spring := 3.40
	var side_wall := Color("#a9a8a8")
	for side in [-1,1]:
		box(p+Vector3(side*width*.5,spring*.5,0),Vector3(.26,spring,length),side_wall,true)
		if detailed:
			box(p+Vector3(side*(width*.5+.12),.44,0),Vector3(.17,.86,length),side_wall.darkened(.18))
			for rib in range(-3,4):
				box(p+Vector3(side*(width*.5+.18),spring*.55,length*rib/7.8),Vector3(.18,spring*.98,.136),IVORY)
	box(p+Vector3(0,spring*.5,-length*.5),Vector3(width,spring,.36),side_wall,true)
	for i in 12:
		var a := PI-step*i
		var b := a-step
		var pa := p+Vector3(cos(a)*width*.5,spring+sin(a)*width*.28,0)
		var pb := p+Vector3(cos(b)*width*.5,spring+sin(b)*width*.28,0)
		beam(pa,pb,.26,side_wall.lightened(.022*(i%2)),length)
		for side in [-1,1]:
			beam(pa+Vector3.BACK*length*.5*side,pb+Vector3.BACK*length*.5*side,.36,IVORY,.45)
		if detailed:
			for z in [-.28,0.0,.28]:
				beam(pa+Vector3.BACK*length*z,pb+Vector3.BACK*length*z,.30,side_wall.darkened(.08),.09)
	var front := length*.5
	box(p+Vector3(0,spring+.26,front),Vector3(width-.64,.72,.44),METAL)
	lettering(title,p+Vector3(0,spring+.25,front+.23),.67)
	if detailed:
		for i in 12:
			var x := (i-5.5)*width*.068
			var arc := spring+sqrt(1.0-pow(2.0*x/width,2.0))*width*.28
			var rise := maxf(.21,arc-(spring+.56))
			box(p+Vector3(x,spring+.56+rise*.5,front-.04),Vector3(width*.070,rise,.24),side_wall.darkened(.09+i%2*.04))
		box(p+Vector3(0,spring+1.01,front+.108),Vector3(width*.53,.71,.12),Color("#3c5870"))
		for i in range(-4,5):
			box(p+Vector3(i*width*.053,spring+1.01,front+.18),Vector3(.074,.74,.065),IVORY)
		for x in [-width*.39,width*.39]:
			luminous_box(p+Vector3(x,spring+.48,front+.26),Vector3(.42,.17,.073),0.0)
		for side in [-1,1]:
			box(p+Vector3(side*(width*.5-.53),1.0,length*.5+.10),Vector3(.40,2.0,.18),YELLOW)
			for i in 4:
				box(p+Vector3(side*(width*.5-.53),.31+i*.46,length*.5+.21),Vector3(.42,.18,.06),METAL)
		var back_height := spring+width*.21
		box(p+Vector3(0,back_height*.5,-front+.08),Vector3(width*.86,back_height,.32),Color("#49535a"))
		for side in [-1,1]:
			box(p+Vector3(side*width*.43,1.58,-.32),Vector3(.32,3.2,length*.88),Color("#526069"))
		for z in [-.30,-.04,.24,.42]:
			luminous_box(p+Vector3(0,spring+.49,length*z),Vector3(3.6,.12,.22),0.0)
		var storage := p+Vector3(width*.32,.09,-length*.03)
		for y in [1.01,2.14]:
			box(storage+Vector3.UP*y,Vector3(1.59,.13,2.6),Color("#bf8a44"))
		for z in [-1.12,1.12]:
			box(storage+Vector3(0,1.25,z),Vector3(1.55,2.5,.102),METAL)
		for z in [-.75,.65]:
			box(storage+Vector3(0,.61,z),Vector3(1.28,.93,.91),Color("#ab9268"))

func fence(a: Vector3, b: Vector3) -> void:
	var heading := a.direction_to(b)
	var yaw := atan2(-heading.z,heading.x)
	var count := maxi(1,ceili(a.distance_to(b)/2.9))
	for i in count+1:
		var p := a.lerp(b,float(i)/count)
		box(p+Vector3.UP*1.07,Vector3(.13,2.14,.13),METAL,false,yaw)
		if i<count:
			var q := a.lerp(b,float(i+1)/count)
			for direction in [-1,1]:
				for slat in 6:
					var f := float(slat)/6
					var start := p.lerp(q,f)
					var end := p.lerp(q,minf(1.0,f+.66))
					beam(start+Vector3.UP*(1.9 if direction<0 else .30),end+Vector3.UP*(.30 if direction<0 else 1.9),.022,METAL)
	for height in [.27,2.0]:
		beam(a+Vector3.UP*height,b+Vector3.UP*height,.07,METAL)
	box_collision((a+b)*.5+Vector3.UP,Vector3(a.distance_to(b),2.0,.10),Basis(Vector3.UP,yaw))

func southern_yard() -> void:
	slab(Vector3(-15,0,49),44,34,ASPHALT)
	dock_warehouse(Vector3(-23,.08,41),21,13,Color("#656465"),"DEP. 12",0.0)
	dock_warehouse(Vector3(-1,.08,52),12,16,Color("#787874"),"RICOVERO",PI)
	container(Vector3(-27,.08,60),Color("#896247"),PI*.5)
	container(Vector3(-25,2.66,60),DOCK_BLUE,PI*.5,false)
	signboard(Vector3(3,.1,65),"DEPOSITO SUD",0.0)
	if detailed:
		fence(Vector3(-31,0,66),Vector3(-10,0,66))
		fence(Vector3(2,0,66),Vector3(6,0,66))
		mural(Vector3(-23,2.8,47.78),"SALE",.75,Color("#e57698"))
		pallet(Vector3(-27,.1,50))

func small_town() -> void:
	for entry in [[83,82,10,9,4.1],[95,81,8,7,3.4],[107,84,11,8,3.6],[82,103,10,9,3.6],[97,106,11,10,4.3],[113,115,8,8,3.5],[55,97,9,7,3.7],[52,109,8,8,4.0]]:
		house(Vector3(entry[0],0,entry[1]),entry[2],entry[3],entry[4],[Color("#ca8a5e"),Color("#e5ba79"),Color("#c8755f")][entry[0]%3],0.0 if entry[1]<98 else PI)
	var church := Vector3(112,0,65)
	house(church,8.0,12.0,5.4,IVORY,0.0)
	box(church+Vector3(0,4.3,3.1),Vector3(3.7,8.6,3.35),IVORY,true)
	column(church+Vector3(0,10.05,3.1),2.45,.0,3.15,METAL,4,Basis(Vector3.UP,PI*.25))
	box(church+Vector3(0,7.4,4.81),Vector3(.87,1.7,.09),GLASS)
	beam(church+Vector3(0,11.5,3.1),church+Vector3(0,13.3,3.1),.12,METAL)
	beam(church+Vector3(-.5,12.79,3.1),church+Vector3(.5,12.79,3.1),.12,METAL)
	slab(Vector3(83,0,116),19,11,IVORY)
	box(Vector3(83,3.05,116),Vector3(13.5,.38,6.2),RED)
	for x in [-4.7,4.7]:
		box(Vector3(83+x,1.49,116),Vector3(.20,2.99,.23),IVORY,true)
		box(Vector3(83+x,.58,116.8),Vector3(.67,1.1,.46),TEAL,true)
	lettering("BENZINA",Vector3(83,3.09,119.15),.37)
	signboard(Vector3(73,.1,107),"PICCOLA CITTÀ",PI*.5)
	if detailed:
		for p in [Vector3(92,0,88),Vector3(89,0,111),Vector3(108,0,74),Vector3(102,0,122)]:
			broadleaf(p,1.16)
		sidewalk(Vector3(94,0,92.9),1.6,19.5)
		for z in [87,101,120]:
			lamp(Vector3(74.8,0,z))
		for i in 7:
			box(Vector3(45+i*1.32,.074,117),Vector3(.72,.15,9.1),Color("#ad8050").lightened(.021*(i%4)))

func house(p: Vector3, w: float, d: float, h: float, color: Color, yaw: float) -> void:
	var tr := Transform3D(Basis(Vector3.UP,yaw),p)
	box(p+Vector3.UP*h*.5,Vector3(w,h,d),color,true,yaw)
	box(p+Vector3.UP*.13,Vector3(w+.20,.27,d+.21),IVORY,false,yaw)
	var rise := 1.9
	var angle := atan2(rise,w*.5)
	for side in [-1,1]:
		var slope := tr.basis*Basis(Vector3.BACK,-side*angle)
		piece(cube,tr*Vector3(side*w*.25,h+rise*.5,0),Vector3(Vector2(w*.5,rise).length()+.45,.24,d+.65),METAL,slope)
	for end in [-1,1]:
		for row in 5:
			var scale_value := 1.0-row/5.0
			box(tr*Vector3(0,h+rise*(row+.4)/5.0,end*d*.5),Vector3(w*scale_value,rise/5.0,.16),color,false,yaw)
	var front := d*.5+.052
	box(tr*Vector3(0,1.05,front),Vector3(.99,2.10,.15),WOOD,false,yaw)
	for side in [-1,1]:
		for y in [1.32,h-.92]:
			box(tr*Vector3(side*w*.29,y,front),Vector3(1.48,1.16,.15),IVORY,false,yaw)
			box(tr*Vector3(side*w*.29,y,front+.10),Vector3(1.26,.94,.13),GLASS.darkened(.19),false,yaw)
			if detailed:
				box(tr*Vector3(side*w*.29,y,front+.18),Vector3(.08,.99,.05),IVORY,false,yaw)
	if detailed:
		box(tr*Vector3(0,2.27,front+.33),Vector3(1.8,.17,.81),RED,false,yaw)
		box(tr*Vector3(0,.055,front+.46),Vector3(1.65,.11,1.01),IVORY,false,yaw)

func countryside() -> void:
	for i in 2260:
		var p := Vector2(rng.randf_range(-175,179),rng.randf_range(-163,150))
		var forest_zone := p.x>76 and p.y<68 or p.y< -130 and absf(p.x)>49
		var back_country := p.x> -22 and p.y> -106 and p.y<14
		var verge := p.y>108 or p.x< -163 or p.y>49 and p.x> -58 and p.x<52
		if not (forest_zone or back_country or verge):
			continue
		if Rect2(31,-101,52,67).has_point(p) or Rect2(33,62,104,75).has_point(p):
			continue
		if p.x< -150 and p.y< -63 or p.distance_to(POOL_CENTER)<35.0:
			continue
		if coastal_distance(p)<12.0 or not away_from_road(p,8.7) or not keep_countryside(p):
			continue
		var size_value := rng.randf_range(.74,1.43)
		pine(Vector3(p.x,ground(p),p.y),size_value,rng.randf())
		if i%4==0:
			blob(Vector3(p.x+1,ground(p)+.38,p.y),Vector3(2.6,1.5,1.9),ROCK,i)
	for index in range(0,outline.size()-1,3):
		var p := outline[index]
		if absf(p.x+16)<60 and p.y< -130 or p.x< -171 and p.y< -64:
			continue
		var inner := p.move_toward(Vector2.ZERO,3.3)
		var height := rng.randf_range(2.5,5.4)
		blob(Vector3(inner.x,-1.21,inner.y),Vector3(height*1.6,height,height*1.36),ROCK.lightened(.04*(index%4)),index)
	for hill in HILLS:
		for i in 34:
			var angle := rng.randf_range(0,TAU)
			var radius := rng.randf_range(.10,.82)
			var p: Vector2 = hill[0]+Vector2(cos(angle),sin(angle))*hill[1]*radius
			if coastal_distance(p)<7.0 or not away_from_road(p,7.8) or not keep_countryside(p):
				continue
			var h := ground(p)
			if i%6==0:
				blob(Vector3(p.x,h+.10,p.y),Vector3(5.7,3.4,4.6),ROCK,angle)
			pine(Vector3(p.x,h,p.y),rng.randf_range(.72,1.35),rng.randf())
	rail_reserve()
	wayfinding()
	signboard(Vector3(44,.1,128),"MOTEL  /  AREA RISERVATA")
	signboard(Vector3(-42,.1,102),"RACCORDO FERROVIARIO",PI)

func keep_countryside(_p: Vector2) -> bool:
	return true

func quarter_edges() -> void:
	# Leave the marked motel and rail lots open. Extend existing frontages elsewhere.
	for entry in [[-139,-36,10,9,7],[-137,-17,9,11,8],[-142,4,12,8,7],
		[-89,7,10,10,9],[-75,6,9,11,7],[-58,6,10,12,10],[-45,3,10,9,7],
		[-139,88,10,7,6],[-132,96,7,8,5],[-117,115,8,9,7],[-97,118,7,9,5],[-90,113,8,8,5],
		[90,65,8,8,4],[101,67,7,8,5],[114,94,8,8,5],[98,118,7,7,4],[86,128,8,7,4]]:
		var choice: Color = [Color("#c58360"),Color("#c5a176"),Color("#a87d73"),Color("#8d9d9b")][(absi(entry[0])+entry[1])%4]
		var point := Vector3(entry[0],0,entry[1])
		house(point,entry[2],entry[3],entry[4],choice,0.0 if entry[1]>40 else PI*.5)
		for side in [-1,1]:
			var p := point+Vector3((entry[2]*.5+.54)*side,.0,-3.9)
			shrub(p,1.1)

func blimp(p: Vector3) -> void:
	blob(p,Vector3(14.5,4.4,4.4),Color("#e4e6d9"))
	box(p+Vector3(1.3,-1.96,0),Vector3(3.9,.75,1.46),RED)
	box(p+Vector3(-6.3,1.1,0),Vector3(3.1,1.75,.17),RED)
	box(p+Vector3(-6.7,0,0),Vector3(2.6,.18,4.0),RED)
	lettering("UNHINGED",p+Vector3(0,.29,2.22),.57,DOCK_BLUE)

func wayfinding() -> void:
	for entry in [[-110,12,"↑  CENTRO",0.0],[-91,34,"↑  OFFICINE",PI],[-145,-62,"↑  PORTO",0.0],
		[25,-31,"↑  AERODROMO",0.0],[48,33,"←  FORESTA",PI],[59,82,"↑  PICCOLA CITTÀ",PI],
		[-26,83,"↑  DEPOSITO SUD",0.0],[-42,-115,"←  LIDO",0.0]]:
		signboard(Vector3(entry[0],.02,entry[1]),entry[2],entry[3])

func rail_reserve() -> void:
	# Two short sections reserve the alignment. The central crossing remains flush.
	for x in [-30,-11]:
		for z in [109.3,110.7]:
			box(Vector3(x,.047,z),Vector3(13.2,.09,.08),METAL)
		for i in 19:
			box(Vector3(x-6.3+i*.7,.033,110),Vector3(.19,.07,2.15),WOOD)
