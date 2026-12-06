extends Node3D
## Freight consist, boarding platform and a fixed rail corridor for the prologue.
## Local +Z points down the outbound track; local -X is the platform side.
const STATION_CENTER := Vector2(1042.0,-260.0)
const TRAIN_DIRECTION := Vector2(0.913,0.407)
const RAIL := preload("res://assets/environment/prologue_freight/railroad-straight.glb")
const DIESEL := preload("res://assets/environment/prologue_freight/train-diesel-box-a.glb")
const BOX_CAR := preload("res://assets/environment/prologue_freight/train-carriage-box.glb")
const CONTAINER := preload("res://assets/environment/prologue_freight/train-carriage-container-red.glb")
const TANKER := preload("res://assets/environment/prologue_freight/train-carriage-tank.glb")
const LUMBER := preload("res://assets/environment/prologue_freight/train-carriage-lumber.glb")
const ENGINE_AUDIO := preload("res://assets/environment/prologue_freight/freight_idle.ogg")
const HORN_AUDIO := preload("res://assets/environment/prologue_freight/freight_horn.ogg")
const PLATFORM_TOP := .29
const PLATFORM_OFFSET := -3.32
const RAIL_CAR_BASE := .24
const FREIGHT_SCALE := Vector3(2.42,2.29,3.8)
const RAIL_ORIGIN := -38.0
const RAIL_COUNT := 18

var consist: Node3D
var locomotive: Node3D
var grip: Marker3D
var boarding: Marker3D
var engine_audio: AudioStreamPlayer3D
var horn_audio: AudioStreamPlayer3D
var distance := 0.0
var approach_offset := 0.0
var train_speed := 0.0
var sound_enabled := true
var cars: Array[Node3D] = []
var stopped_colliders: Array[StaticBody3D] = []
var _colliders_live := true
var station_fill: OmniLight3D
var headlamp: SpotLight3D
var built := false
var _materials: Dictionary = {}
var _mesh_box := BoxMesh.new()

func setup(ground_y: float, play_sound := true) -> void:
	if built:
		return
	built = true
	sound_enabled = play_sound
	global_position = Vector3(STATION_CENTER.x,ground_y,STATION_CENTER.y)
	rotation.y = atan2(TRAIN_DIRECTION.x,TRAIN_DIRECTION.y)
	_build_rails()
	_build_platform()
	_dress_ballast()
	_build_train()
	set_distance(0.0)

func boarding_position() -> Vector3:
	return boarding.global_position

func boarding_direction() -> Vector3:
	return global_basis.x.normalized()

func grip_transform() -> Transform3D:
	return grip.global_transform

func set_distance(metres: float) -> void:
	distance = maxf(metres,0.0)
	if is_instance_valid(consist):
		consist.position.z = distance+approach_offset
		_update_train_colliders()

func set_approach_offset(metres:float) -> void:
	approach_offset=minf(0.,metres)
	if is_instance_valid(consist):
		consist.position.z=distance+approach_offset
		_update_train_colliders()

func set_speed(metres_per_second: float) -> void:
	train_speed = maxf(metres_per_second,0.0)
	if is_instance_valid(engine_audio):
		engine_audio.pitch_scale = lerpf(.76,1.52,smoothstep(0.0,12.0,train_speed))
		engine_audio.volume_db = lerpf(-23.0,-13.5,smoothstep(0.0,10.0,train_speed))

func play_horn() -> void:
	if sound_enabled and is_instance_valid(horn_audio):
		horn_audio.play()

func set_train_visible(value: bool) -> void:
	if not is_instance_valid(consist):
		return
	consist.visible = value
	_update_train_colliders()
	if is_instance_valid(engine_audio):
		if value and not engine_audio.playing:
			engine_audio.play()
		elif not value:
			engine_audio.stop()
	if not value and is_instance_valid(horn_audio):
		horn_audio.stop()

func _update_train_colliders() -> void:
	# Block accidental clipping while the wagon is waiting. The boarding
	# cutscene works off the visual grip anchor, not moving rigid geometry.
	var live := consist.visible and distance<=.0001 and absf(approach_offset)<.001
	if _colliders_live==live:
		return
	_colliders_live = live
	for body in stopped_colliders:
		body.set_deferred("collision_layer",1 if live else 0)

func _build_rails() -> void:
	var model := RAIL.instantiate()
	var art := model.find_children("*","MeshInstance3D",true,false)
	if not art.is_empty():
		var rail_mesh: Mesh = (art[0] as MeshInstance3D).mesh
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.mesh = rail_mesh
		m.instance_count = RAIL_COUNT
		for i in RAIL_COUNT:
			var z := RAIL_ORIGIN+8.0*float(i)
			var pose := Transform3D(Basis.from_scale(Vector3(2.42,2.1,2.0)),Vector3(0,.028,z))
			m.set_instance_transform(i,pose)
		var rails := MultiMeshInstance3D.new()
		rails.name = "KenneyRailsAndSleepers"
		rails.multimesh = m
		rails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rails)
	model.free()
	# Gravel bed follows the same authored rail, not an unrelated spline.
	var span := 8.0*float(RAIL_COUNT)
	_box(self,Vector3(0,-.015,RAIL_ORIGIN+span*.5),Vector3(2.71,.075,span),
		Color("#5c5650"),false,"Ballast")
	for e in [-1,1]:
		_box(self,Vector3(float(e)*1.44,.006,RAIL_ORIGIN+span*.5),Vector3(.32,.048,span),
			Color("#665e54"),false,"Gravel shoulder")

func _dress_ballast() -> void:
	# Two static gravel shoulders and sparse leaf piles on the outside of the
	# apron. One visual surface, no stone collision or per-object updates.
	var dice := RandomNumberGenerator.new()
	dice.seed = 1313484
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 1060:
		var side := -1. if i%2==0 else 1.
		var z := dice.randf_range(-32.0,39.0)
		var platform_litter := i>=820
		var point := Vector3(side*dice.randf_range(.79,1.58),.041,z)
		var hue := Color("#6a5d53").lerp(Color("#918475"),dice.randf())
		if platform_litter:
			point = Vector3(dice.randf_range(-4.96,-4.52),PLATFORM_TOP+.009,dice.randf_range(-11.48,11.50))
			hue = Color("#985f33").lerp(Color("#6e5f3c"),dice.randf())
		var scale_value := dice.randf_range(.019,.087)
		var bearing := dice.randf_range(0,TAU)
		var peak := point+Vector3.UP*scale_value*(.14 if platform_litter else .49)
		for j in 4:
			var a := Vector2.from_angle(bearing+j*PI*.5)*scale_value
			var b := Vector2.from_angle(bearing+(j+1)*PI*.5)*scale_value*.84
			st.set_color(hue.darkened(.19+j*.065))
			st.add_vertex(point+Vector3(a.x,0,a.y))
			st.set_color(hue)
			st.add_vertex(peak)
			st.set_color(hue.darkened(.19))
			st.add_vertex(point+Vector3(b.x,0,b.y))
	st.generate_normals()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness=1.
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	var accents := MeshInstance3D.new()
	accents.name="BallastChipsAndApronLeaves"
	accents.mesh=st.commit()
	accents.material_override=finish
	accents.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(accents)

func dress_rail_verge(terrain: Node3D, low: bool) -> void:
	var r := RandomNumberGenerator.new()
	r.seed=1144168
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in (780 if low else 1240):
		var band := 1.0 if i%2==0 else -1.0
		var z := r.randf_range(-32.0,66.0)
		var offset := r.randf_range(1.65,11.50) if band>0.0 else r.randf_range(5.35,12.0)
		var world := to_global(Vector3(offset*band,0,z))
		var map_point := Vector2(world.x,world.z)
		if band<0 and z>-19.0 and z<12.0:
			continue # Keep the drive-in and the boarding approach clear.
		if not terrain.away_from_road(map_point,6.0):
			continue
		var loc := to_local(terrain.at(map_point))
		var height := r.randf_range(.09,.32)
		var wheat := Color("#4c5730").lerp(Color("#9b8950"),r.randf())
		for j in 3:
			var dir := r.randf_range(0,TAU)
			var spread := Vector3(cos(dir),0,sin(dir))*height*.17
			var tip := loc+Vector3.UP*height+Vector3(-spread.z,0,spread.x)*1.69
			for k in 3:
				st.set_color(wheat.lightened(.14) if k==2 else wheat.darkened(.22))
				st.add_vertex([loc-spread,loc+spread,tip][k])
	st.generate_normals()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo=true
	finish.vertex_color_is_srgb=true
	finish.roughness=1.
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	var accents := MeshInstance3D.new()
	accents.name="WildGrassAlongFreightVerge"
	accents.mesh=st.commit()
	accents.material_override=finish
	accents.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(accents)

func _build_platform() -> void:
	var platform := StaticBody3D.new()
	platform.name = "RaduraFreightPlatform"
	add_child(platform)
	var size := Vector3(3.55,.29,24.0)
	var pos := Vector3(PLATFORM_OFFSET,PLATFORM_TOP-size.y*.5,.15)
	_box(platform,pos,size,Color("#8c8580"),true,"Concrete apron")
	var floor_shape := BoxShape3D.new()
	floor_shape.size = size
	var collider := CollisionShape3D.new()
	collider.position = pos
	collider.shape = floor_shape
	platform.add_child(collider)
	# A flush ramp, rather than stair risers, lets the normal capsule reach
	# boarding height on the direct approach without auto-jump assistance.
	var ramp := Node3D.new()
	ramp.name = "ApronRampArt"
	ramp.position = Vector3(-5.94,.085,-7.3)
	ramp.rotation.z = .177
	platform.add_child(ramp)
	var ramp_size := Vector3(1.82,.117,19.8)
	_box(ramp,Vector3.ZERO,ramp_size,Color("#91847b"),true,"Sloping apron")
	var ramp_floor := CollisionShape3D.new()
	var ramp_shape := BoxShape3D.new()
	ramp_shape.size = ramp_size
	ramp_floor.shape = ramp_shape
	ramp_floor.position = ramp.position
	ramp_floor.rotation.z = ramp.rotation.z
	platform.add_child(ramp_floor)
	_box(platform,Vector3(-1.68,PLATFORM_TOP+.009,.15),Vector3(.14,.016,23.74),
		Color("#d19541"),false,"Yellow edge")
	_box(platform,Vector3(-3.55,PLATFORM_TOP+.014,-.31),Vector3(1.47,.018,2.9),
		Color("#82736a"),false,"Boarding stripe")
	for i in 12:
		var z := -10.8+2.0*float(i)
		_box(platform,Vector3(-3.3,PLATFORM_TOP+.003,z),Vector3(3.28,.008,.025),
			Color("#5e514d"),false,"Paving joint")
	for z in [-9.1,7.9]:
		_box(platform,Vector3(-4.64,1.42,z),Vector3(.14,2.81,.15),
			Color("#515553"),true,"Shelter post")
		_box(platform,Vector3(-2.87,1.42,z),Vector3(.14,2.81,.15),
			Color("#515553"),true,"Shelter post")
	_box(platform,Vector3(-3.74,2.92,-.6),Vector3(2.61,.14,18.05),
		Color("#3b514e"),true,"Freight shelter")
	_box(platform,Vector3(-2.48,2.86,-.6),Vector3(.13,.25,18.25),
		Color("#736858"),true,"Shelter edge")
	for z in [-6.0,5.55]:
		_box(platform,Vector3(-4.71,.69,z),Vector3(.32,.66,1.62),
			Color("#615851"),true,"Crate")
		_box(platform,Vector3(-4.71,1.03,z),Vector3(.36,.055,1.67),
			Color("#9d825f"),false,"Crate lid")
	_box(platform,Vector3(-4.81,1.91,-8.25),Vector3(.1,.77,2.8),Color("#283b40"),true,"Station sign")
	var sign_text := Label3D.new()
	sign_text.text = "RADURA
SCALO MERCI"
	sign_text.position = Vector3(-4.88,1.92,-8.25)
	sign_text.rotation.y = -PI*.5
	sign_text.font_size = 63
	sign_text.pixel_size = .006
	sign_text.modulate = Color("#eed3a5")
	sign_text.outline_size = 0
	platform.add_child(sign_text)
	var lantern := _box(platform,Vector3(-3.13,2.81,-.2),Vector3(.31,.09,1.7),
		Color("#ffcf85"),false,"Platform lantern")
	lantern.material_override = _glow(Color("#ffbe6e"),.8)
	station_fill = OmniLight3D.new()
	station_fill.name = "AmberPlatformLight"
	station_fill.position = Vector3(-3.13,2.7,-.2)
	station_fill.light_color = Color("#ffb76a")
	station_fill.light_energy = 1.1
	station_fill.omni_range = 9.0
	station_fill.shadow_enabled = false
	platform.add_child(station_fill)
	boarding = Marker3D.new()
	boarding.name = "BoardingApproach"
	boarding.position = Vector3(-3.1,PLATFORM_TOP+.03,0.0)
	add_child(boarding)

func _build_train() -> void:
	consist = Node3D.new()
	consist.name = "RaduraFreightConsist"
	consist.position.y = RAIL_CAR_BASE
	add_child(consist)
	locomotive = _car(DIESEL,10.9,"PacificFreightDiesel")
	_stop_collision(locomotive,.76,1.31,9.96,2.77)
	var box_car := _car(BOX_CAR,0.0,"BoardableBoxcar")
	_stop_collision(box_car,0.0,1.18,10.08,2.77)
	_stop_collision(_car(CONTAINER,-10.65,"ContainerFlat"),0.0,1.13,10.04,2.31)
	_stop_collision(_car(TANKER,-21.3,"Tanker"),0.0,1.24,10.02,2.87)
	_stop_collision(_car(LUMBER,-31.97,"LumberWagon"),0.0,1.05,10.05,2.54)
	for z in [-26.63,-15.99,-5.34,5.52]:
		var connector := _box(consist,Vector3(0,.55,z),Vector3(.35,.25,.82),
			Color("#3e3a39"),true,"Drawgear")
		connector.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Add a readable practical side ladder. No trigger exists on other cars.
	for z in [-.32,.32]:
		_box(box_car,Vector3(-1.47,.97,z),Vector3(.10,1.50,.095),
			Color("#d8a85d"),true,"Grab iron")
	for i in 5:
		_box(box_car,Vector3(-1.51,.39+float(i)*.27,0.0),Vector3(.095,.071,.73),
			Color("#e3b46d"),false,"Ladder rung")
	grip = Marker3D.new()
	grip.name = "ActorHandsAnchor"
	grip.position = Vector3(-1.53,1.52,0.0)
	# SandboxHero forward +Z faces the ladder, local +X of the train.
	grip.rotation.y = PI*.5
	box_car.add_child(grip)
	for side in [-1,1]:
		var place := Vector3(float(side)*1.641,1.42,.82)
		_box(locomotive,place,Vector3(.045,.30,2.1),Color("#434645"),false,"Pacific freight livery")
		var logo := Label3D.new()
		logo.text = "PACIFIC 407"
		logo.position = place+Vector3(float(side)*.028,.002,0)
		logo.rotation.y = float(side)*PI*.5
		logo.font_size = 57
		logo.pixel_size = .0047
		logo.outline_size = 0
		logo.modulate = Color("#eed9ac")
		locomotive.add_child(logo)
	var lens := _box(locomotive,Vector3(0,2.39,5.67),Vector3(.53,.31,.16),
		Color("#ffdf9a"),false,"Diesel headlamp")
	lens.material_override = _glow(Color("#ffdfa1"),1.7)
	headlamp = SpotLight3D.new()
	headlamp.name = "RailHeadlamp"
	headlamp.position = Vector3(0,2.42,5.79)
	headlamp.rotation.y = PI
	headlamp.light_color = Color("#ffe4a8")
	headlamp.light_energy = 2.6
	headlamp.spot_range = 29.0
	headlamp.spot_angle = 33.0
	headlamp.shadow_enabled = false
	locomotive.add_child(headlamp)
	if sound_enabled:
		engine_audio = AudioStreamPlayer3D.new()
		engine_audio.name = "FreightDieselLoop"
		var loop := ENGINE_AUDIO.duplicate() as AudioStreamOggVorbis
		loop.loop = true
		engine_audio.stream = loop
		engine_audio.unit_size = 11.0
		engine_audio.max_distance = 66.0
		locomotive.add_child(engine_audio)
		set_speed(0.0)
		engine_audio.play()
		horn_audio = AudioStreamPlayer3D.new()
		horn_audio.name = "FreightHorn"
		horn_audio.stream = HORN_AUDIO
		horn_audio.unit_size = 22.0
		horn_audio.max_distance = 125.0
		horn_audio.volume_db = -9.0
		locomotive.add_child(horn_audio)

func _car(model: PackedScene, offset: float, car_name: String) -> Node3D:
	var car := Node3D.new()
	car.name = car_name
	car.position.z = offset
	consist.add_child(car)
	var visuals := model.instantiate() as Node3D
	visuals.scale = FREIGHT_SCALE
	car.add_child(visuals)
	cars.append(car)
	return car

func _stop_collision(car: Node3D,z: float,height: float,length: float,width: float) -> void:
	var body := StaticBody3D.new()
	body.name = "IdleWagonCollision"
	var shape := BoxShape3D.new()
	shape.size = Vector3(width,height*2.,length)
	var box := CollisionShape3D.new()
	box.position = Vector3(0,height+.06,z)
	box.shape = shape
	car.add_child(body)
	body.add_child(box)
	stopped_colliders.append(body)

func _material(color: Color) -> StandardMaterial3D:
	if _materials.has(color):
		return _materials[color]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = .89
	_materials[color] = mat
	return mat

func _glow(color: Color, amount: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = amount
	return mat

func _box(parent: Node3D,pos: Vector3,size: Vector3,color: Color,shadow: bool,part: String) -> MeshInstance3D:
	var block := MeshInstance3D.new()
	block.name = part
	block.mesh = _mesh_box
	block.position = pos
	block.scale = size
	block.material_override = _material(color)
	if not shadow:
		block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(block)
	return block

