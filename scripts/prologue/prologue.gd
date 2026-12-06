extends "res://scripts/island/island.gd"

signal prologue_completed

enum Phase { WAKE, RISE, LOOK, PHOTO, MEMORY, LISTEN, FLYBY, EVADE, FIGHT, GET_CAR, CHASE, STATION, PLATFORM, BOARDING, TRAIN, COMPLETE }
enum Checkpoint { NONE, AMBUSH, ESCAPE }

const CEMENTO := preload("res://scripts/ui/cemento_theme.gd")
const Progress := preload("res://scripts/story/prologue_progress.gd")
const CinematicLight := preload("res://scripts/prologue/cinematic_light.gd")
const RoadGradePose := preload("res://scripts/prologue/road_grade_pose.gd")
const Sentry := preload("res://scripts/prologue/escape_sentry.gd")
const EscapeRoute := preload("res://scripts/prologue/freight_escape_route.gd")
const FreightSet := preload("res://scripts/prologue/freight_set.gd")
const BOARD_SECONDS := 1.64
# Coordinates in the station's frame, not world axes.
const SERVICE_APPROACH := [Vector2(-10.2,-22.7),Vector2(-6.25,-13.8),Vector2(-4.05,-6.8)]
const DEPARTURE_SECONDS := 7.8
const WAKE_POINT := Vector2(1002,-329)
const PHOTO_POINT := Vector2(1002,-334)
const AMBUSH_POINT := Vector2(1000,-336)
const ESCAPE_RESUME := Vector2(1002,-370)
const NAVIGATION_WINDOW := Rect2(964,-410,94,172)
const Wardrobe := preload("res://scripts/graphics/production_finish.gd")
const TARGETS := [
	[Vector2(998,-341),Vector2(1005,-344)],
	[Vector2(996,-347),Vector2(1007,-348)],
	[Vector2(1003,-344)]
]
const WAVE_GOALS := [3,4,5]
const WAKE_DURATION := 3.35
const MEMORY_DURATION := 4.65
const LISTEN_DURATION := 1.65
const FLYBY_DURATION := 2.45
const EVADE_DURATION := 2.15
const PHOTO: Texture2D = preload("res://assets/prologue/joanne_memory.jpg")
const SIREN: AudioStreamWAV = preload("res://assets/prologue/task_force_siren.wav")
const REPORT: AudioStreamWAV = preload("res://assets/audio/pulse.wav")
const NEAR_MISS: AudioStreamWAV = preload("res://assets/audio/swing_fist.wav")

var phase := Phase.WAKE
var phase_time := 0.0
var checkpoint := Checkpoint.NONE
var display: PrologueHUD
var cine := Camera3D.new()
var held_photo: Node3D
var photo_on_ground: Node3D
var flyby: MeshInstance3D
var car_marker: Label3D
var ambience := AudioStreamPlayer.new()
var breath := AudioStreamPlayer.new()
var reinforcement_call := AudioStreamPlayer.new()
var chase_music := AudioStreamPlayer.new()
var look_origin := Vector2.ZERO
var rise_started := false
var memory_yaw := PI
var memory_pitch := -.20
var beat_origin := Vector3.ZERO
var ambush_spawn: Vector3
var near_miss_played := false
var fight_wave: TaskForceEncounter
var wave_index := 0
var wave_delay := 0.0
var lesson := 0
var demonstrated_rage := false
var demonstrated_focus := false
var swings := Vector2i.ZERO
var observed_swings := Vector2i.ZERO
var announced := 0.0
var patrols: Array[PrologueCar] = []
var pursuit := TaskForcePursuit.new()
var getaway: SandboxVehicle
var checkpoint_grade := RoadGradePose.new()
var checkpoint_grade_fitted := false
var escape_road := PackedVector2Array()
var start_car_index := 0
var car_spawn: Vector4
var escape_way := EscapeRoute.new()
var freight: Node3D
var lighting: CinematicLight
var board_start := Vector3.ZERO
var board_view := Vector3.ZERO
var board_inward := Vector3.FORWARD
var board_yaw := 0.0
var board_feet:=PackedVector3Array()
var road_pin:=Node3D.new()
var road_pin_refresh:=0.0
var yard_waypoints:Array[Node3D]=[]
var yard_waypoint := 0
var yard_distance := 0.0
var yard_last := Vector3.ZERO
var board_camera_look := Vector3.ZERO
var rail_climb_count := 0
var escape_foot_squad: Array[SandboxDummy]=[]
var train_squad: Array[SandboxDummy]=[]
var road_watch_posts: Array=[]
var visible_sentries: Dictionary={}
var road_watch_root: Node3D
var watch_timer := .0
var watch_encounters := 0
var visited_posts: Dictionary = {}
var chase_contact := 0
var chase_crossing := 0
var station_alarm := false
var train_look_amount := 0.0

func _ready() -> void:
	settings = settings.duplicate()
	settings.enable_admin = false
	hud.free()
	display = PrologueHUD.new()
	display.offer_prologue = false
	hud = display
	await super._ready()
	display.subheading.text = "Prologo in pausa"
	if OS.is_debug_build() or OS.has_feature("editor"):
		display.add_market_shortcut(true)
	display.set_mode(PrologueHUD.Mode.OPENING)
	minimap.enabled = false
	fleet.set_physics_process(false)
	getaway = fleet.cars[0]
	intelligence.enabled = false
	intelligence.physical_task_force_shots = true
	hero.combat.swing.connect(note_swing)
	hero.set_physics_process(false)
	hero.set_camera_visibility(false)
	camera.set_physics_process(false)
	stage.add_child(cine)
	lighting = CinematicLight.new()
	lighting.install(stage,main_light,island,mobile_profile)
	lighting.bind_memory_camera(cine)
	lighting.set_phase(&"wake")
	cine.near = .035
	cine.far = camera.camera.far
	cine.cull_mask = camera.camera.cull_mask
	cine.fov = 58.0
	cine.make_current()
	control.stick = Vector2.ZERO
	display.set_lids(0.0,2.8)
	build_photo_scene()
	dawn_set.set_light_strength(1.17)
	make_soundscape()
	tick_wake()
	ambush_spawn = island.at(AMBUSH_POINT)+Vector3.UP*.04
	install_car_marker()
	freight=FreightSet.new()
	stage.add_child(freight)
	freight.setup(float(island.ground(EscapeRoute.STATION)),settings.sound)
	freight.dress_rail_verge(island,mobile_profile)
	build_yard_escape()
	freight.set_distance(0.)
	lighting.set_freight_location(freight.global_position)

func wants_legacy_layout() -> bool:
	return false

func prepare_island() -> void:
	home = island.at(WAKE_POINT)+Vector3.UP*.025
	home_yaw = PI
	spawn_limit = NAVIGATION_WINDOW
	alternative_scene = "res://scenes/island/unhinged.tscn"
	stage.set_meta(&"navigation_bake_bounds",NAVIGATION_WINDOW)
	stage.set_meta(&"navigation_ground_source",sample_forest_floor)
	stage.add_child(escape_way)
	road_pin.name="FreightRouteAhead"
	stage.add_child(road_pin)
	escape_road=escape_way.plan(island)
	escape_way.build_guidance()
	start_car_index = nearest_road(Vector2(1009,-390))
	car_spawn = car_placement(start_car_index,2.1)

func sample_forest_floor(bounds: Rect2) -> PackedVector3Array:
	var faces := PackedVector3Array()
	var cell := 2.0
	for z in range(ceili(bounds.size.y/cell)):
		for x in range(ceili(bounds.size.x/cell)):
			var corner := bounds.position+Vector2(x,z)*cell
			var a: Vector3 = island.at(corner)
			var b: Vector3 = island.at(corner+Vector2(cell,0))
			var c: Vector3 = island.at(corner+Vector2(0,cell))
			var d: Vector3 = island.at(corner+Vector2(cell,cell))
			faces.append_array(PackedVector3Array([a,b,d,a,d,c]))
	return faces

func fleet_placements() -> Array[Vector4]:
	return [car_spawn]

func nearest_road(point: Vector2) -> int:
	var best := 0
	var distance := INF
	for i in escape_road.size():
		var error := point.distance_squared_to(escape_road[i])
		if error<distance:
			distance = error
			best = i
	return best

func car_placement(index: int, shoulder: float) -> Vector4:
	var heading := escape_road[maxi(0,index-1)].direction_to(escape_road[mini(index+1,escape_road.size()-1)])
	var point := escape_road[index]+heading.orthogonal()*shoulder
	return Vector4(point.x,island.ground(point)+.14,point.y,atan2(heading.x,heading.y))

func _process(delta: float) -> void:
	if scene_initializing: return
	update_chase_music(delta)
	if control.take(&"pause"):
		commands.append("pause")
	if not paused:
		abilities.update_view(delta)
	display.set_abilities(Vector2(abilities.rage_charge/abilities.rage_capacity,abilities.focus_charge/abilities.focus_capacity),"")
	display.refresh(spawner.enemies.size(),hero.claws.state,false,false,hero.graph.current,0.0,hero.health,hero.quad_active)
	display.wanted = pursuit.level
	display.searching = pursuit.state==TaskForcePursuit.State.SEARCHING
	display.blink = int(phase_time*5.0)%2==0
	display.end_opacity = smoothstep(0.0,1.3,phase_time) if phase==Phase.COMPLETE else 0.0
	if not paused:
		display.letterbox = move_toward(display.letterbox,float(display.cinematic),delta*3.1)
	display.queue_redraw()

func handle(command: String) -> void:
	if command=="main_menu":
		super.handle(command)
		return
	if command=="skip_prologue":
		if paused and get_tree().current_scene==self:
			IslandLoading.open(get_tree(),false,true)
		return
	if command=="practice_market":
		if paused and (OS.is_debug_build() or OS.has_feature("editor")) and get_tree().current_scene==self:
			IslandLoading.open(get_tree(),true)
		return
	if command=="prologue_retry" and checkpoint!=Checkpoint.NONE:
		if paused:
			super.handle("pause")
		restart_after_defeat()
	elif command=="prologue_leave" and phase==Phase.COMPLETE:
		IslandLoading.open(get_tree())
	elif command in ["pause","change_map"]:
		super.handle(command)
		if not paused and (display.cinematic or phase==Phase.COMPLETE):
			control.blocked = true
			control.focus()
		display.update_spotlight()

func _physics_process(delta: float) -> void:
	if scene_initializing: return
	var batch := commands
	commands = []
	for command in batch:
		handle(command)
	if paused:
		return
	phase_time += delta
	if phase in [Phase.LOOK,Phase.PHOTO] and hero.global_position.y<island.SEA_LEVEL-.05:
		recover_opening_exploration()
		return
	if phase in [Phase.FIGHT,Phase.GET_CAR,Phase.PLATFORM]:
		if hero.health<=0.0:
			defeat_time += delta
			if defeat_time>.75:
				restart_after_defeat()
			return
		if hero.global_position.y<island.SEA_LEVEL-.05:
			restart_after_defeat()
			return
	if camera.camera.current:
		hero.camera_yaw = camera.yaw
	match phase:
		Phase.WAKE:
			tick_wake()
			if phase_time>=WAKE_DURATION:
				set_phase(Phase.RISE)
				display.set_mode(PrologueHUD.Mode.EXPLORE)
		Phase.RISE:
			tick_rise(delta)
		Phase.LOOK:
			display.hint("Guardati intorno" if not control.desktop else "Guardati intorno · Mouse","intorno",&"look")
			if Vector2(angle_difference(look_origin.x,camera.yaw),camera.pitch-look_origin.y).length()>.25:
				set_phase(Phase.PHOTO)
		Phase.PHOTO:
			tick_photo()
		Phase.MEMORY:
			tick_memory()
		Phase.LISTEN:
			tick_listen(delta)
		Phase.FLYBY:
			tick_flyby()
		Phase.EVADE:
			tick_evade(delta)
		Phase.FIGHT:
			abilities.tick(delta,control)
			demonstrated_rage = demonstrated_rage or abilities.rage_active
			demonstrated_focus = demonstrated_focus or abilities.focus_active
			tick_fight(delta)
		Phase.GET_CAR:
			tick_get_car(delta)
		Phase.CHASE:
			tick_chase(delta)
		Phase.STATION:
			tick_station(delta)
		Phase.PLATFORM:
			tick_platform(delta)
		Phase.BOARDING:
			tick_train_boarding()
		Phase.TRAIN:
			tick_departure()

func recover_opening_exploration() -> void:
	# Exploring before the first checkpoint should never strand the player
	# below the island. Keep the current lesson and the uncollected photo.
	hero.reset_at(home)
	hero.rotation.y = home_yaw
	use_gameplay_camera(home_yaw,-.24)
	look_origin = Vector2(camera.yaw,camera.pitch)
	release_checkpoint_input()
	display.set_mode(PrologueHUD.Mode.EXPLORE,false)

func set_phase(next: Phase) -> void:
	phase = next
	phase_time = 0.0
	display.cinematic = next in [Phase.MEMORY,Phase.LISTEN,Phase.FLYBY,Phase.EVADE,Phase.BOARDING,Phase.TRAIN]
	if is_instance_valid(lighting):
		lighting.set_phase(StringName(Phase.keys()[int(next)].to_lower()))
	if is_instance_valid(dawn_set):
		dawn_set.set_light_strength(1.17 if next in [Phase.WAKE,Phase.RISE,Phase.LOOK,Phase.PHOTO,Phase.MEMORY] else (.55 if next in [Phase.LISTEN,Phase.FLYBY,Phase.EVADE,Phase.FIGHT] else 0.0))
	display.hint()

func tick_rise(delta: float) -> void:
	if not rise_started:
		place_eyes(.34,PI,-.20)
		display.hint("Alzati" if not control.desktop else "Alzati · W","Alzati",&"stick")
		if control.move_vector().y<-.45:
			rise_started = true
			phase_time = 0.0
			hero.graph.play(&"get_up_front",0.0,.14,false,.76)
			display.hint()
		return
	hero.graph.tick(delta)
	var duration := hero.graph.duration
	var progress := smoothstep(.03,duration,phase_time)
	place_eyes(lerpf(.34,1.59,progress),PI,lerpf(-.27,-.16,progress))
	if phase_time>=duration:
		breath.volume_db = -32.0
		hero.set_physics_process(true)
		use_gameplay_camera(PI,-.24)
		look_origin = Vector2(camera.yaw,camera.pitch)
		set_phase(Phase.LOOK)

func use_gameplay_camera(heading: float, tilt: float) -> void:
	camera.reset_shot(hero.global_position+Vector3.UP*camera.target_height,heading,tilt)
	hero.camera_yaw = heading
	hero.set_camera_visibility(true)
	camera.set_physics_process(true)
	camera.camera.make_current()

func place_eyes(height: float, heading: float, tilt: float) -> void:
	var drift := Vector3(sin(phase_time*1.6)*.018,sin(phase_time*2.4)*.018,0)
	cine.global_position = hero.global_position+Vector3.UP*height+drift
	cine.rotation = Vector3(tilt,heading+PI,0)

func tick_photo() -> void:
	var close := hero.global_position.distance_to(photo_on_ground.global_position)<1.9
	display.set_mode(PrologueHUD.Mode.EXPLORE,close)
	var pickup := control.take(&"vehicle")
	if close:
		display.hint("Raccogli la foto" if not control.desktop else "Raccogli la foto · E","foto",&"vehicle")
		if pickup:
			begin_memory()
	else:
		var region := Rect2()
		if not camera.camera.is_position_behind(photo_on_ground.global_position):
			region = Rect2(camera.camera.unproject_position(photo_on_ground.global_position)-Vector2.ONE*22,Vector2.ONE*44)
		display.hint("Raccogli la foto","foto",&"subject",region)

func build_photo_scene() -> void:
	photo_on_ground = make_print()
	photo_on_ground.name = "Foto a terra"
	photo_on_ground.rotation = Vector3(-PI*.5,0,.25)
	stage.add_child(photo_on_ground)
	photo_on_ground.global_position = island.at(PHOTO_POINT)+Vector3.UP*.075
	var marker := Label3D.new()
	marker.text = "◇"
	marker.font_size = 30
	marker.pixel_size = .008
	marker.modulate = Color("#ffdc99")
	marker.outline_size = 10
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	photo_on_ground.add_child(marker)
	marker.set_as_top_level(true)
	marker.global_position = photo_on_ground.global_position+Vector3.UP*.47
	held_photo = make_print()
	cine.add_child(held_photo)
	held_photo.position = Vector3(0,-.36,-.58)
	var porcelain := Color("#d9dce1")
	for side in [-1,1]:
		var hand := SphereMesh.new()
		hand.radius = .049
		hand.height = .122
		var grip := prop(hand,porcelain)
		grip.position = Vector3(side*.222,-.100,.018)
		grip.rotation.z = side*-.44
		held_photo.add_child(grip)
		var thumb_mesh := SphereMesh.new()
		thumb_mesh.radius = .021
		thumb_mesh.height = .059
		var thumb := prop(thumb_mesh,porcelain)
		thumb.position = Vector3(side*.198,-.097,.041)
		thumb.rotation.z = side*.58
		held_photo.add_child(thumb)
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = .048
		arm_mesh.height = .33
		var forearm := prop(arm_mesh,Wardrobe.HERO_JACKET)
		forearm.position = Vector3(side*.261,-.232,.105)
		forearm.rotation = Vector3(-.57,0,-side*.26)
		held_photo.add_child(forearm)
	held_photo.hide()

func make_print() -> Node3D:
	var print_frame := Node3D.new()
	var print_mesh := QuadMesh.new()
	print_mesh.size = Vector2(.418,.418*float(PHOTO.get_height())/PHOTO.get_width())
	var border := BoxMesh.new()
	border.size = Vector3(print_mesh.size.x+.028,print_mesh.size.y+.049,.004)
	print_frame.add_child(prop(border,Color("#e9dfc9")))
	var paper := StandardMaterial3D.new()
	paper.albedo_texture = PHOTO
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var print_copy := MeshInstance3D.new()
	print_copy.mesh = print_mesh
	print_copy.material_override = paper
	print_copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print_copy.position = Vector3(0,.009,.0025)
	print_frame.add_child(print_copy)
	return print_frame

func prop(mesh: Mesh,color: Color) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .52
	visual.mesh = mesh
	visual.material_override = material
	return visual

func tick_wake() -> void:
	# Ground-level establishing slider, masked cut to first person on a blink.
	# Hold the end orientation so the handoff to the movement lesson is exact.
	var root: Vector3 = island.at(WAKE_POINT)
	display.cinematic = true
	if phase_time<1.38:
		var reveal := smoothstep(.0,1.30,phase_time)
		camera_train(root+Vector3(lerpf(-3.55,-2.36,reveal),lerpf(.72,1.04,reveal),lerpf(3.90,3.35,reveal)),
			root+Vector3(lerpf(1.42,.84,reveal),1.21,-7.2),lerpf(55.,51.,reveal))
		var iris := smoothstep(.06,.68,phase_time)*(1.-smoothstep(1.22,1.38,phase_time))
		display.set_lids(iris,0.0)
	else:
		var t := phase_time-1.38
		var settle := smoothstep(.20,1.69,t)
		var blink := .35*exp(-pow((t-.85)*9.1,2.0))
		display.set_lids(smoothstep(.03,.50,t)*(1.0-blink),1.8*(1.-settle))
		place_eyes(lerpf(.41,.34,settle),PI+lerpf(-.27,0.0,settle),lerpf(.05,-.20,settle))
		cine.rotation.z = .13*(1.-settle)
		cine.fov = lerpf(57.,58.,settle)

func begin_memory() -> void:
	beat_origin = hero.global_position
	memory_yaw = camera.yaw
	memory_pitch = clampf(camera.pitch,-.39,-.18)
	photo_on_ground.hide()
	held_photo.show()
	set_phase(Phase.MEMORY)
	display.set_mode(PrologueHUD.Mode.OPENING)
	hero.set_physics_process(false)
	hero.set_camera_visibility(false)
	camera.set_physics_process(false)
	control.blocked = true
	control.pending.clear()
	control.looking = Vector2.ZERO
	cine.fov = 49.0
	tick_memory()
	cine.make_current()

func tick_memory() -> void:
	var lift := smoothstep(.08,.99,phase_time)
	var lower := smoothstep(MEMORY_DURATION-.52,MEMORY_DURATION,phase_time)
	var steady := lift*(1.0-lower)
	var recognition := smoothstep(.79,2.05,phase_time)*(1.0-lower)
	place_eyes(1.59,memory_yaw,lerpf(memory_pitch,-.30,steady))
	cine.fov = lerpf(49.0,43.0,recognition)
	ambience.volume_db = lerpf(-22.0,-29.0,recognition)
	breath.volume_db = lerpf(-32.0,-27.0,recognition)
	held_photo.position = Vector3(sin(phase_time*1.52)*.006,lerpf(-.41,.001,steady),lerpf(-.55,-.49,steady)-.035*recognition)
	held_photo.rotation = Vector3(lerpf(-.28,.035,steady),-.045,.032+sin(phase_time*1.9)*.018)
	if phase_time>=MEMORY_DURATION:
		begin_listen()

func begin_listen() -> void:
	held_photo.hide()
	set_phase(Phase.LISTEN)
	hero.rotation.y = PI+.27
	hero.set_camera_visibility(true)
	hero.graph.fade_action()
	cine.fov = 43.0
	tick_listen(0.0)

func tick_listen(delta: float) -> void:
	var glance := smoothstep(.25,LISTEN_DURATION-.25,phase_time)
	hero.rotation.y = lerpf(PI+.27,PI,glance)
	hero.graph.tick(delta)
	cine.global_position = beat_origin+Vector3(lerpf(-2.28,-1.29,glance),lerpf(1.22,1.38,glance),lerpf(2.46,2.20,glance))
	cine.look_at(beat_origin+Vector3(lerpf(.15,.64,glance),1.45,-2.90))
	cine.fov = lerpf(46.0,41.0,glance)
	ambience.volume_db = lerpf(-22.0,-40.0,glance)
	breath.volume_db = lerpf(-32.0,-22.0,glance)
	if phase_time>=LISTEN_DURATION:
		begin_flyby()

func begin_flyby() -> void:
	set_phase(Phase.FLYBY)
	flyby = make_flyby_round()
	stage.add_child(flyby)
	cine.fov = 31.0
	if settings.sound:
		feedback.play(REPORT,beat_origin+Vector3(0,1.42,-3.6),-10.0)
	tick_flyby()

func tick_flyby() -> void:
	var flight := clampf(phase_time/FLYBY_DURATION,0.0,1.0)
	var position_on_path := lerpf(-4.75,-1.03,flight)
	flyby.global_position = beat_origin+Vector3(.055,1.44,position_on_path)
	flyby.rotation.z = flight*TAU*1.15
	cine.global_position = flyby.global_position+Vector3(lerpf(.72,.59,flight),.10,lerpf(.44,.55,flight))
	cine.look_at(flyby.global_position+Vector3(0,0,.062))
	if phase_time>=FLYBY_DURATION:
		set_phase(Phase.EVADE)
		near_miss_played = false
		flyby.scale = Vector3.ONE*.62
		cine.fov = 47.0
		tick_evade(0.0)

func make_flyby_round() -> MeshInstance3D:
	var contour := [
		Vector2(-.147,.038),Vector2(-.135,.052),Vector2(-.116,.052),
		Vector2(-.111,.047),Vector2(-.089,.052),Vector2(.016,.052),
		Vector2(.065,.039),Vector2(.105,.019),Vector2(.117,.004)
	]
	var tones := [Color("#8d5430"),Color("#e0a84a"),Color("#8e592c"),
		Color("#c39151"),Color("#dca957"),Color("#b8794b"),Color("#ad693f"),Color("#965b3c")]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in contour.size()-1:
		for side in 12:
			for index in [Vector2i(ring,side),Vector2i(ring+1,side),Vector2i(ring,side+1),
					Vector2i(ring,side+1),Vector2i(ring+1,side),Vector2i(ring+1,side+1)]:
				var step: Vector2 = contour[index.x]
				var radius := Vector2.from_angle(index.y*TAU/12)*step.y
				surface.set_color(tones[ring])
				surface.add_vertex(Vector3(radius.x,radius.y,step.x))
	surface.generate_normals()
	var visual := MeshInstance3D.new()
	visual.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.metallic = .23
	material.roughness = .33
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	visual.material_override = material
	return visual

func tick_evade(delta: float) -> void:
	var step := smoothstep(.27,.91,phase_time)
	var lean := smoothstep(.27,.67,phase_time)*(1.0-smoothstep(.88,1.70,phase_time))
	var spot := Vector2(beat_origin.x-step*.83,beat_origin.z+step*.18)
	hero.global_position = island.at(spot)+Vector3.UP*(.04-lean*.105)
	hero.visual.rotation.z = -.30*lean
	if not near_miss_played and phase_time>=.31:
		near_miss_played = true
		hero.graph.play(&"hit_react_right",.13,.37,true,.62)
		if settings.sound:
			feedback.play(NEAR_MISS,beat_origin+Vector3(.20,1.44,.6),-7.5)
	hero.graph.tick(delta)
	var slow_step := clampf(phase_time/.70,0.0,1.0)
	flyby.global_position = beat_origin+Vector3(.055,1.44,lerpf(-1.03,1.05,slow_step)+maxf(0.0,phase_time-.70)*27.0)
	flyby.visible = phase_time<.98
	var arc := smoothstep(0.0,EVADE_DURATION,phase_time)
	cine.global_position = beat_origin+Vector3(lerpf(2.90,2.37,arc),lerpf(1.78,1.70,arc),lerpf(-1.69,-2.14,arc))
	cine.look_at(hero.global_position+Vector3(.10,1.06,0))
	var recoil := exp(-pow((phase_time-.65)*8.8,2.0))
	cine.rotate_object_local(Vector3.BACK,-.045*recoil)
	cine.fov = lerpf(47.0,53.0,arc)+2.0*recoil
	ambience.volume_db = lerpf(-38.0,-22.0,smoothstep(.66,1.74,phase_time))
	breath.volume_db = lerpf(-22.0,-35.0,smoothstep(.66,1.74,phase_time))
	if phase_time>=EVADE_DURATION:
		hero.visual.rotation.z = 0.0
		flyby.queue_free()
		breath.stop()
		ambush_spawn = hero.global_position
		begin_ambush()

func install_car_marker() -> void:
	car_marker = Label3D.new()
	car_marker.text = "AUTO"
	car_marker.font=CEMENTO.DISPLAY
	car_marker.font_size = 42
	car_marker.pixel_size = .008
	car_marker.outline_size = 12
	car_marker.modulate = CEMENTO.INK
	car_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	getaway.add_child(car_marker)
	car_marker.position.y = 2.2
	var car_icon := Sprite3D.new()
	car_icon.texture=preload("res://assets/ui/cemento/icons/car.png")
	car_icon.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	car_icon.pixel_size=.003
	car_icon.position.y=.33
	car_marker.add_child(car_icon)
	car_marker.hide()

func release_checkpoint_input() -> void:
	display.release_all()
	control.pending.clear()
	control.looking = Vector2.ZERO
	control.blocked = false
	control.focus()

func begin_ambush() -> void:
	clear_patrols()
	spawner.clear()
	intelligence.reset_events()
	abilities.reset()
	fleet.set_physics_process(false)
	fleet.leave_to(ambush_spawn)
	hero.reset_at(ambush_spawn)
	hero.rotation.y = PI
	hero.set_physics_process(true)
	use_gameplay_camera(PI,-.23)
	release_checkpoint_input()
	defeat_time = 0.0
	lesson = 0
	demonstrated_rage = false
	demonstrated_focus = false
	swings = Vector2i.ZERO
	observed_swings = Vector2i.ZERO
	wave_index = 0
	wave_delay = .68
	set_phase(Phase.FIGHT)
	checkpoint = Checkpoint.AMBUSH
	display.can_retry = true
	display.objective = "Resisti all’imboscata"
	display.set_mode(PrologueHUD.Mode.COMBAT)
	minimap.enabled = true
	minimap.actor_override = null
	minimap.objective = null
	car_marker.hide()
	intelligence.enabled = true
	spawn_wave()

func note_swing(_sharp: bool,heavy: bool) -> void:
	if phase==Phase.FIGHT:
		if heavy:
			swings.y += 1
		else:
			swings.x += 1

func spawn_wave() -> void:
	var squad: Array[SandboxDummy] = []
	for p: Vector2 in TARGETS[wave_index]:
		var point: Vector3 = island.at(p)+Vector3.UP*.06
		squad.append(spawner.spawn_at(point,EnemyNavigation.planar(point-hero.global_position).normalized(),
			intelligence.profiles[TaskForceEncounter.ROSTER[wave_index]],&"task_force"))
	fight_wave = TaskForceEncounter.new()
	fight_wave.start(squad)

func tick_fight(delta: float) -> void:
	update_lesson()
	if not fight_wave.cleared or lesson<WAVE_GOALS[wave_index]:
		return
	if wave_index==TARGETS.size()-1:
		begin_escape(false)
	else:
		wave_delay -= delta
		if wave_delay<=0.0:
			wave_index += 1
			wave_delay = .68
			spawn_wave()

func update_lesson() -> void:
	if lesson>=WAVE_GOALS[wave_index]:
		display.hint()
		return
	var actions := [&"attack",&"heavy",&"claws",&"rage",&"focus_ability"]
	var words := ["Attacca","Attacco pesante","Artigli","Rage","Focus"]
	var keys := ["Clic sinistro","Clic destro","Q","R","F"]
	var done := false
	match lesson:
		0: done = swings.x>observed_swings.x
		1: done = swings.y>observed_swings.y
		2: done = hero.claws.state==ClawRig.State.EXTENDED
		3: done = demonstrated_rage
		4: done = demonstrated_focus
	if done:
		lesson += 1
		observed_swings = swings
	if lesson>=WAVE_GOALS[wave_index]:
		display.hint()
	else:
		var word: String = words[lesson]
		var tip := word
		if control.desktop:
			tip += " · "+keys[lesson]
		display.hint(tip,word,actions[lesson])

func begin_escape(retry: bool) -> void:
	clear_patrols()
	checkpoint_grade_fitted=false
	station_alarm=false
	watch_encounters=0
	visited_posts.clear()
	train_look_amount=0.0
	yard_waypoint=0
	yard_distance=0.0
	for gate in yard_waypoints: gate.hide()
	chase_contact=0
	chase_crossing=0
	escape_way.set_roadblocks(false)
	freight.set_distance(0.)
	freight.set_approach_offset(0.)
	freight.set_speed(0.)
	display.set_train_interaction(false)
	intelligence.enabled = true
	intelligence.reset_events()
	abilities.reset()
	if retry:
		spawner.clear()
		fleet.leave_to(island.at(ESCAPE_RESUME))
		hero.reset_at(island.at(ESCAPE_RESUME)+Vector3.UP*.045)
		hero.set_physics_process(true)
		hero.set_camera_visibility(true)
		use_gameplay_camera(PI,-.23)
		getaway.stop()
		getaway.park_at(Vector3(car_spawn.x,car_spawn.y,car_spawn.z),car_spawn.w)
	fleet.set_physics_process(true)
	release_checkpoint_input()
	defeat_time = 0.0
	set_phase(Phase.GET_CAR)
	checkpoint = Checkpoint.ESCAPE
	display.can_retry = true
	display.objective = "Raggiungi l’auto"
	display.set_mode(PrologueHUD.Mode.ON_FOOT)
	minimap.actor_override = null
	minimap.enabled = true
	minimap.objective_label = "AUTO"
	minimap.objective = getaway
	car_marker.show()
	announced = 2.2 if not retry else 0.0
	if not retry and settings.sound:
		reinforcement_call.play()
	for i in 2:
		var index := maxi(0,start_car_index-4) if i==0 else mini(start_car_index+38,escape_road.size()-3)
		var spot := car_placement(index,-1.89 if i==0 else 2.92)
		var patrol := PrologueCar.new()
		patrol.name = "TaskForcePatrol"
		patrol.configure(true,control,Vector3(spot.x,spot.y,spot.z),spot.w)
		stage.add_child(patrol,true)
		patrol.alarm(true,float(i)*.12,SIREN if settings.sound else null)
		patrols.append(patrol)

func add_escape_agent(point: Vector2, look: Vector3, profile: StringName) -> SandboxDummy:
	var where: Vector3=island.at(point)+Vector3.UP*.075
	var facing:=EnemyNavigation.planar(look-where).normalized()
	var agent:=spawner.spawn_at(where,-facing,intelligence.profiles[profile],&"task_force")
	agent.can_recover=false
	agent.brain.memory.provoke(hero,intelligence.simulation_time,hero.global_position)
	return agent

func spawn_foot_pressure() -> void:
	var hero_point:=Vector2(hero.global_position.x,hero.global_position.z)
	var from := ESCAPE_RESUME if hero_point.y<ESCAPE_RESUME.y-13.0 else hero_point
	# Both men start visibly behind the player's path and must close on foot.
	var start:=Vector2(clampf(from.x,983.,1017.),clampf(from.y+12.0,-371.0,-320.0))
	escape_foot_squad.append(add_escape_agent(start+Vector2(-3.3,1.3),hero.global_position,&"task_mobile"))
	escape_foot_squad.append(add_escape_agent(start+Vector2(4.0,4.0),hero.global_position,&"task_standard"))
	intelligence.sound(&"alarm",hero.global_position,24.,hero)
	if settings.sound:
		feedback.play(SIREN,island.at(start)+Vector3.UP*1.1,-19.0)

func tick_get_car(_delta: float) -> void:
	if not checkpoint_grade_fitted and fleet.active!=getaway:
		var exclusions: Array[RID]=[hero.get_rid(),getaway.get_rid()]
		for patrol in patrols: exclusions.append(patrol.get_rid())
		checkpoint_grade_fitted=checkpoint_grade.fit(getaway,island,exclusions)
		for patrol in patrols:
			checkpoint_grade_fitted=checkpoint_grade.fit(patrol,island,exclusions) and checkpoint_grade_fitted
	if escape_foot_squad.is_empty() and phase_time>.44 and fleet.active!=getaway:
		spawn_foot_pressure()
	if phase_time>=2.2 and reinforcement_call.playing:
		reinforcement_call.stop()
	if fleet.active==getaway:
		begin_chase()
	elif fleet.transfer:
		display.hint()
	elif fleet.nearest_car()==getaway:
		display.hint("Sali in auto" if not control.desktop else "Sali in auto · E","Sali",&"vehicle")
	elif phase_time<announced:
		display.hint("Arrivano i rinforzi","rinforzi")
	else:
		display.hint()

func begin_chase() -> void:
	reinforcement_call.stop()
	set_phase(Phase.CHASE)
	freight.set_approach_offset(-24.)
	display.set_mode(PrologueHUD.Mode.DRIVING)
	display.objective = "Raggiungi lo scalo merci"
	escape_way.set_roadblocks(true)
	minimap.objective = road_pin
	minimap.objective_label = "SCALO"
	road_pin_refresh=0.
	minimap.actor_override = getaway
	car_marker.hide()
	pursuit.road = escape_road
	pursuit.start(patrols,getaway.global_position,SIREN if settings.sound else null,island)
	road_watch_posts=escape_way.watch_posts()
	road_watch_root=Node3D.new()
	road_watch_root.name="StaffedTaskForcePosts"
	stage.add_child(road_watch_root)
	watch_timer=0.0
	control.pending.erase(&"vehicle")

func tick_chase(delta: float) -> void:
	if getaway.global_position.y<island.SEA_LEVEL+.04 or getaway.global_position.distance_to(Vector3(car_spawn.x,car_spawn.y,car_spawn.z))>1050:
		restart_after_defeat()
		return
	escape_way.tick_lights(phase_time)
	if fleet.transfer:
		return
	if fleet.active!=getaway:
		if hero.health<=0.0 or hero.global_position.y<island.SEA_LEVEL-.05:
			restart_after_defeat()
			return
		display.set_mode(PrologueHUD.Mode.ON_FOOT)
		display.objective="Torna all’auto o raggiungi lo scalo a piedi"
		minimap.actor_override=null
		minimap.objective=getaway
		minimap.objective_label="AUTO"
		update_road_watch(delta,hero.global_position,false)
		var feet:=Vector2(hero.global_position.x,hero.global_position.z)
		if at_freight_pull_in(feet):
			show_station_arrival()
		elif fleet.nearest_car()==getaway:
			display.hint("Sali in auto" if not control.desktop else "Sali in auto · E","Sali",&"vehicle")
		else:
			display.hint()
		return
	display.set_mode(PrologueHUD.Mode.DRIVING)
	display.objective="Raggiungi lo scalo merci"
	minimap.actor_override=getaway
	minimap.objective_label="SCALO"
	update_chase_pressure(delta)
	var car_position:=Vector2(getaway.global_position.x,getaway.global_position.z)
	road_pin_refresh-=delta
	if road_pin_refresh<=0.:
		road_pin_refresh=.22
		var waypoint:=pursuit.sample(pursuit.measure(car_position)+31.)
		road_pin.global_position=island.at(waypoint)
	minimap.objective=road_pin
	if at_freight_pull_in(car_position):
		show_station_arrival()

func at_freight_pull_in(point: Vector2) -> bool:
	return point.distance_to(EscapeRoute.PARKING)<8.7 and nearest_road(point)>=escape_road.size()-6

func show_station_arrival() -> void:
	minimap.objective=escape_way.arrival
	minimap.objective_label="SCENDI"
	set_phase(Phase.STATION)
	if fleet.active==getaway:
		display.set_mode(PrologueHUD.Mode.STATION_DRIVING)
		display.objective="Fermati e scendi dall’auto"

func tick_station(delta: float) -> void:
	escape_way.tick_lights(phase_time)
	if fleet.active==getaway:
		var car_position:=Vector2(getaway.global_position.x,getaway.global_position.z)
		if car_position.distance_to(EscapeRoute.PARKING)>20.0:
			set_phase(Phase.CHASE)
			display.set_mode(PrologueHUD.Mode.DRIVING)
			display.objective="Torna allo scalo merci"
			minimap.objective_label="SCALO"
			return
		update_chase_pressure(delta)
		if not fleet.transfer:
			if absf(getaway.speed)>1.85:
				display.hint("Rallenta per scendere","Frena",&"vehicle_brake")
			else:
				display.hint("Scendi dall’auto" if not control.desktop else "Scendi dall’auto · E","Scendi",&"vehicle")
		return
	if fleet.transfer:
		return
	# The original animation must finish first. Neither time nor losing the
	# pursuit can skip the platform beat.
	fleet.set_physics_process(false)
	getaway.stop()
	for chaser in escape_foot_squad:
		if is_instance_valid(chaser):
			spawner.despawn(chaser)
	escape_foot_squad.clear()
	minimap.actor_override = null
	yard_waypoint=0
	yard_last=hero.global_position
	set_phase(Phase.PLATFORM)
	show_yard_goal()
	display.set_mode(PrologueHUD.Mode.PLATFORM)
	release_checkpoint_input()
	spawn_station_pressure()

func can_grab_train() -> bool:
	if yard_waypoint<yard_waypoints.size() or freight.approach_offset<-.015: return false
	var target: Vector3 = freight.boarding_position()
	var offset := hero.global_position-target
	return Vector2(offset.x,offset.z).length()<=2.28 and absf(offset.y)<1.12 and offset.dot(freight.boarding_direction())<.59

func build_yard_escape() -> void:
	var service_route: Array[Vector2]=[]
	for q in [Vector2(-13.5,-14.5),SERVICE_APPROACH[0],SERVICE_APPROACH[1],Vector2(-6.25,-10.25)]:
		var p:Vector3=freight.to_global(Vector3(q.x,0,q.y))
		service_route.append(Vector2(p.x,p.z))
	island.regional_strip(island.smooth_route(service_route,false),3.12,.025,Color("#84796d"),false)
	for i in SERVICE_APPROACH.size():
		var q:Vector2=SERVICE_APPROACH[i]
		var point:Vector3=freight.to_global(Vector3(q.x,.34 if i==2 else .025,q.y))
		var marker:=Node3D.new()
		marker.name="ServiceCrossing_%d" % i
		stage.add_child(marker)
		marker.global_position=point
		var text:=Label3D.new()
		text.text=["VARCO DI SERVIZIO", "RAMPA", "BANCHINA"][i]
		text.pixel_size=.007
		text.font_size=38
		text.outline_size=7
		text.modulate=Color("#ffdea2")
		text.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		text.position=Vector3.UP*1.14
		marker.add_child(text)
		# A broken painted stripe across the running lane. It cannot block feet.
		for j in 7:
			var paint:=MeshInstance3D.new()
			var strip:=BoxMesh.new()
			strip.size=Vector3(.32,.016,.165)
			var mat:=StandardMaterial3D.new()
			mat.albedo_color=Color("#e9b564")
			mat.emission_enabled=true
			mat.emission=Color("#bc6122")
			mat.emission_energy_multiplier=.18
			strip.material=mat
			paint.mesh=strip
			paint.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			marker.add_child(paint)
			paint.position=freight.global_basis.x*(j-3)*.51
			paint.rotation.y=freight.rotation.y
		marker.hide()
		yard_waypoints.append(marker)

func show_yard_goal() -> void:
	for i in yard_waypoints.size(): yard_waypoints[i].visible=i==yard_waypoint
	if yard_waypoint<yard_waypoints.size():
		minimap.objective=yard_waypoints[yard_waypoint]
		minimap.objective_label=["VARCO","RAMPA","BINARI"][yard_waypoint]
		display.objective=["Aggira il piazzale dal varco di servizio","Corri alla rampa della banchina","Sali sulla banchina"][yard_waypoint]
	else:
		minimap.objective=escape_way.station_pin
		minimap.objective_label="TRENO"
		display.objective="Raggiungi il predellino del vagone"

func spawn_station_pressure() -> void:
	if station_alarm:
		return
	station_alarm=true
	for i in 2:
		var point := EscapeRoute.PARKING+Vector2(-9.0-float(i)*3.40,4.8+float(i)*4.45)
		train_squad.append(add_escape_agent(point,hero.global_position,&"task_mobile" if i==0 else &"task_standard"))
	for car in patrols:
		if is_instance_valid(car):
			car.alarm(true,float(train_squad.size())*.12,SIREN if settings.sound else null)

func update_chase_pressure(delta:float) -> void:
	pursuit.tick(delta,getaway,intelligence)
	if pursuit.crossing_events>chase_crossing:
		chase_crossing=pursuit.crossing_events
		var point:Vector3=patrols[1].global_position
		if settings.sound:
			feedback.play(SIREN,point+Vector3.UP*1.05,-14.5)
	if pursuit.crossing_clock>=0. and pursuit.crossing_clock<2.35:
		display.hint("Ti tagliano la strada!","Evita il furgone")
	else:
		display.hint()
	if pursuit.contact_events>chase_contact:
		chase_contact=pursuit.contact_events
		camera.kick(-getaway.global_basis.x,.054,1.25)
		if settings.sound:
			feedback.play(SandboxVehicle.IMPACT,getaway.global_position+Vector3.UP*.60,-11.0)
	update_road_watch(delta,getaway.global_position,true)

func update_road_watch(delta:float, point:Vector3, driving:bool) -> void:
	if not is_instance_valid(road_watch_root):
		return
	var plane:=Vector2(point.x,point.z)
	watch_timer-=delta
	if watch_timer<=0.0:
		watch_timer=.26
		for i in road_watch_posts.size():
			var post: Array=road_watch_posts[i]
			var p:Vector2=post[0]
			var distance:=plane.distance_squared_to(p)
			if not visible_sentries.has(i) and distance<96.0*96.0:
				var man:=Sentry.new()
				road_watch_root.add_child(man,true)
				man.install(island,p,post[1],post[2],i)
				visible_sentries[i]=man
			elif visible_sentries.has(i) and distance>113.0*113.0:
				visible_sentries[i].queue_free()
				visible_sentries.erase(i)
			if not visited_posts.has(i) and distance<27.0*27.0:
				visited_posts[i]=true
				watch_encounters+=1
	for man in visible_sentries.values():
		man.update_guard(delta,point,driving)

func tick_platform(delta: float) -> void:
	escape_way.tick_lights(phase_time)
	update_road_watch(delta,hero.global_position,false)
	pursuit.tick(delta,getaway,intelligence)
	var arrival:=clampf(phase_time/7.8,0.,1.)
	freight.set_approach_offset(-24.*pow(1.-arrival,2.0))
	freight.set_speed(6.15*(1.-arrival))
	var now:=hero.global_position
	var travelled:=Vector2(now.x-yard_last.x,now.z-yard_last.z).length()
	if travelled<.9: yard_distance+=travelled
	yard_last=now
	if yard_waypoint<yard_waypoints.size():
		var target:=yard_waypoints[yard_waypoint].global_position
		var d:=now-target
		if Vector2(d.x,d.z).length()<2.12 and absf(d.y)<.65:
			yard_waypoint+=1
			show_yard_goal()
			if yard_waypoint==1:
				# A rear unit exits the patrol after the first crossing of the yard.
				var p:Vector3=freight.to_global(Vector3(-12.3,0,-13.5))
				train_squad.append(add_escape_agent(Vector2(p.x,p.z),now,&"task_standard"))
	for car in patrols:
		if is_instance_valid(car):
			car.alarm(true,phase_time,SIREN if settings.sound else null)
	var nearby := can_grab_train()
	display.set_train_interaction(nearby)
	if not nearby:
		display.hint()
		control.take(&"vehicle")
		return
	display.hint("Aggrappati al vagone" if not control.desktop else "Aggrappati al vagone · E","Aggrappati",&"vehicle")
	if control.take(&"vehicle"):
		begin_boarding()

func begin_boarding() -> void:
	if phase != Phase.PLATFORM or not can_grab_train():
		return
	board_start = hero.global_position
	board_yaw = hero.rotation.y
	board_feet.clear()
	var rig:=hero.graph.skeleton
	for joint in [&"Foot_L",&"Foot_R"]:
		var id:=rig.find_bone(joint)
		board_feet.append(rig.to_global(rig.get_bone_global_pose(id).origin))
	board_view = camera.camera.global_position
	board_camera_look = hero.global_position+Vector3.UP*1.38
	var hand: Transform3D = freight.grip_transform()
	var from_platform := hand.origin-Vector3(freight.boarding_position())
	from_platform.y=0.0
	board_inward = from_platform.normalized() if from_platform.length()>.05 else Vector3.FORWARD
	display.set_train_interaction(false)
	minimap.enabled=false
	display.objective=""
	hero.combat.clear_intent()
	hero.set_physics_process(false)
	# Patrols remain in the shot, but the cinematic player is invulnerable.
	intelligence.enabled = false
	intelligence.reset_events()
	for chaser in train_squad:
		if is_instance_valid(chaser):
			chaser.brain.combat.cancel()
	hero.collision_layer = 0
	hero.collision_mask = 0
	hero.set_camera_visibility(true)
	hero.show()
	hero.velocity = Vector3.ZERO
	camera.set_physics_process(false)
	display.release_all()
	control.pending.clear()
	control.blocked = true
	control.focus()
	cine.fov = 52.0
	cine.make_current()
	set_phase(Phase.BOARDING)
	rail_climb_count+=1

func train_pose(attachment: Transform3D, t: float, moving: bool) -> void:
	var direction:Vector3=freight.global_basis.z.normalized()
	var grip:=attachment.origin
	# Anticipate, load the back foot, take the near iron, then swing onto the steps.
	var takeoff:=smoothstep(.15,.55,t)
	var settle:=smoothstep(.52,1.,t)
	var launch:=smoothstep(.08,.30,t)*(1.-smoothstep(.29,.50,t))
	var jolt:=sin(smoothstep(.57,1.,t)*PI)*.065
	var active_sway:=sin(phase_time*3.1)*.025 if moving else .0
	var goal:=grip-board_inward*.44-Vector3.UP*1.20
	if moving:
		hero.global_position=goal+direction*active_sway
	else:
		var landing:=goal-board_inward*(.17*(1.-settle))
		hero.global_position=board_start.lerp(landing,takeoff)+Vector3.UP*(jolt-.085*launch)
	var facing:=atan2(board_inward.x,board_inward.z)
	hero.rotation.y=lerp_angle(board_yaw,facing,smoothstep(.0,.43,t))
	var rig := hero.graph.skeleton
	var pose := hero.graph.pose
	pose.restore_base()
	var axes := rig.global_basis.inverse()*hero.global_basis
	var glance := 0.0
	if moving:
		glance=smoothstep(.16,.88,phase_time)*(1.-smoothstep(2.38,3.22,phase_time))
	train_look_amount=glance
	var rear_yaw:=signf(board_inward.cross(-direction).dot(Vector3.UP))
	pose.add_rotation(&"SpineLower",axes*Vector3(.14+.24*launch,rear_yaw*.18*glance,.04*active_sway))
	pose.add_rotation(&"Chest",axes*Vector3(.22-.22*launch,rear_yaw*.37*glance-.12*(1.-settle),-.08*rear_yaw*glance))
	pose.add_rotation(&"Neck",axes*Vector3(-.09,rear_yaw*.17*glance,0.0))
	pose.add_rotation(&"Head",axes*Vector3(-.15+.18*launch,rear_yaw*.88*glance,.07*rear_yaw*glance))
	for i in 2:
		var side := "L" if i==0 else "R"
		var signed_side:=float(i)*2.-1.
		# Palm positions are on the two practical vertical grab irons.
		var hand:=grip+direction*(signed_side*.305)-Vector3.UP*(.03+.16*float(i))-board_inward*.036
		var wrist := rig.get_bone_global_pose(pose.joints["Hand_"+side]).origin
		var reach:=smoothstep(.18+.21*float(i),.53+.19*float(i),t)
		pose.reach_arm(side,wrist.lerp(rig.to_local(hand),reach),
			rig.global_basis.inverse()*(board_inward*.84+Vector3.UP*.54))
		var foot := rig.get_bone_global_pose(pose.joints["Foot_"+side]).origin
		var on_step:=grip-board_inward*.12+direction*(signed_side*.185)-Vector3.UP*(.79+.27*float(i))
		var pickup:=smoothstep(.25+.16*float(i),.87+.11*float(i),t)
		var arc:=sin(pickup*PI)*(.24 if i==0 else .19)
		var planted:=board_feet[i] if not moving and board_feet.size()==2 else rig.to_global(foot)
		var step_target:=planted.lerp(on_step,pickup)+Vector3.UP*arc
		var target:=rig.to_local(step_target)
		pose.solve_limb(pose.joints["Thigh_"+side],pose.joints["Shin_"+side],pose.joints["Foot_"+side],
			target,rig.global_basis.inverse()*(-board_inward+Vector3.DOWN*.28))

func camera_train(eye: Vector3,focus: Vector3,lens: float) -> void:
	cine.global_position=eye
	cine.look_at(focus)
	cine.fov=lens

func tick_train_boarding() -> void:
	var grip: Transform3D=freight.grip_transform()
	var t:=clampf(phase_time/BOARD_SECONDS,0.,1.)
	train_pose(grip,t,false)
	var direction:Vector3=freight.global_basis.z.normalized()
	var shoulder := grip.origin-board_inward*3.55-direction*3.05+Vector3.UP*.38
	var blend:=smoothstep(0.,.78,t)
	camera_train(board_view.lerp(shoulder,blend),board_camera_look.lerp(grip.origin+direction*.75-Vector3.UP*.35,blend),lerpf(57.,49.,blend))
	if t>=1.:
		freight.play_horn()
		set_phase(Phase.TRAIN)

func tick_departure() -> void:
	var t:=clampf(phase_time,0.0,DEPARTURE_SECONDS)
	update_road_watch(get_physics_process_delta_time(),freight.boarding_position(),false)
	var metres:=.49*t+.83*t*t
	freight.set_distance(metres)
	var grip: Transform3D=freight.grip_transform()
	train_pose(grip,1.0,true)
	freight.set_speed(.49+1.66*t)
	var axis:Vector3=freight.global_basis.z.normalized()
	if t<2.7:
		var slide:=smoothstep(0.,2.7,t)
		var eye:=grip.origin-board_inward*lerpf(3.55,5.25,slide)-axis*lerpf(3.05,2.1,slide)+Vector3.UP*lerpf(.38,.68,slide)
		eye+=board_inward*.53*train_look_amount-axis*.52*train_look_amount
		camera_train(eye,grip.origin+axis*lerpf(.82,.10,train_look_amount)-Vector3.UP*.30,
			lerpf(49.,53.,slide)-train_look_amount*4.5)
	else:
		var origin: Vector3=escape_way.station_pin.global_position
		var panorama:=smoothstep(2.7,DEPARTURE_SECONDS,t)
		var eye:=origin-board_inward*lerpf(14.8,19.5,panorama)+axis*lerpf(6.6,9.0,panorama)+Vector3.UP*lerpf(7.5,10.4,panorama)
		var focus:=grip.origin+axis*lerpf(2.5,8.0,panorama)
		camera_train(eye,focus,lerpf(54.,60.,panorama))
	if t>=DEPARTURE_SECONDS:
		finish_prologue()

func remember_prologue() -> void:
	var result:=Progress.unlock_island()
	if result!=OK:
		push_warning("Impossibile salvare il progresso del prologo: "+error_string(result))

func finish_prologue() -> void:
	if phase==Phase.COMPLETE:
		return
	freight.set_train_visible(false)
	set_phase(Phase.COMPLETE)
	display.set_mode(PrologueHUD.Mode.END)
	display.objective = ""
	control.blocked = true
	control.focus()
	getaway.stop()
	fleet.set_physics_process(false)
	minimap.enabled = false
	remember_prologue()
	prologue_completed.emit()

func clear_patrols() -> void:
	if is_instance_valid(road_watch_root):
		road_watch_root.queue_free()
		road_watch_root=null
	visible_sentries.clear()
	road_watch_posts.clear()
	escape_foot_squad.clear()
	train_squad.clear()
	for patrol in patrols:
		patrol.alarm(false,0.0,null)
		patrol.queue_free()
	patrols.clear()
	pursuit = TaskForcePursuit.new()

func restart_after_defeat() -> void:
	match checkpoint:
		Checkpoint.AMBUSH: begin_ambush()
		Checkpoint.ESCAPE: begin_escape(true)

func make_soundscape() -> void:
	add_child(ambience)
	add_child(breath)
	add_child(reinforcement_call)
	add_child(chase_music)
	reinforcement_call.stream = SIREN
	reinforcement_call.volume_db = -26.0
	if not settings.sound:
		return
	ambience.stream = soundscape(false)
	ambience.volume_db = -22.0
	ambience.play()
	breath.stream = soundscape(true)
	breath.volume_db = -19.0
	breath.play()
	const CHASE_CUE := "res://assets/prologue/chase_tension.ogg"
	if ResourceLoader.exists(CHASE_CUE):
		var cue := ResourceLoader.load(CHASE_CUE).duplicate() as AudioStreamOggVorbis
		if cue:
			cue.loop = true
			chase_music.stream=cue
			chase_music.volume_db=-60.0

func update_chase_music(delta:float) -> void:
	if chase_music.stream==null:
		return
	chase_music.stream_paused=paused
	if paused:
		return
	var bed:float=-62.0
	match phase:
		Phase.GET_CAR:
			bed=-26.0 if phase_time>=.35 else -46.0
		Phase.CHASE:
			bed=-24.0 if pursuit.state==TaskForcePursuit.State.SEARCHING else -18.5
		Phase.STATION,Phase.PLATFORM:
			bed=-16.0
		Phase.BOARDING:
			bed=-24.0
		Phase.TRAIN:
			bed=lerpf(-20.0,-52.0,smoothstep(1.0,6.65,phase_time))
	if bed>-55.0 and not chase_music.playing:
		chase_music.volume_db=-54.0
		chase_music.play()
	chase_music.volume_db=lerpf(chase_music.volume_db,bed,1.0-exp(-2.2*delta))
	if bed<-55.0 and chase_music.volume_db<-56.0:
		chase_music.stop()

func soundscape(is_breath: bool) -> AudioStreamWAV:
	const RATE := 16000
	var seconds := 4 if is_breath else 8
	var samples := PackedByteArray()
	samples.resize(RATE*seconds*2)
	var random := RandomNumberGenerator.new()
	random.seed = 81823 if is_breath else 87251
	var noise := 0.0
	var breeze := 0.0
	for i in RATE*seconds:
		var time := float(i)/RATE
		var white := random.randf_range(-1,1)
		noise = lerpf(noise,white,.20)
		breeze = lerpf(breeze,white,.012)
		var envelope := pow(maxf(0.0,sin(TAU*time/4.0)),.72)
		var bird := exp(-pow((time-2.0)*9.0,2.0))+exp(-pow((time-5.8)*11.0,2.0))
		var wave := noise*envelope*.63+breeze*.19 if is_breath else breeze*.58+noise*.17+bird*sin(TAU*(1850.0*time+20.0*sin(time*4.0)))*.10
		samples.encode_s16(i*2,roundi(clampf(wave,-1.0,1.0)*32760))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = RATE*seconds
	stream.data = samples
	return stream
