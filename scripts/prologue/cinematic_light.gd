extends Node3D
## Prologue-only dawn and motivated practicals. Deliberately uses depth fog,
## a procedural sky and shadowless spots, which also work in Compatibility.
## The existing island sun remains the single shadow caster.

const WAKE := Vector2(1002,-329)
const PRINT := Vector2(1002,-334)
const CLEARING := Vector2(1000,-336)
const STATION := Vector2(1042,-260)

# Ambient tint and level, sun tint and level, fog tint and density,
# then the exposure and contrast grades. Keep a safe ambient floor so the
# road, tutorial and faces stay readable on a mobile screen.
const DAILIES := {
	&"dawn": [Color("#8daec6"), .52, Color("#ffbd82"), .95, Color("#859fac"), .0068, 1.015, 1.055],
	&"photo": [Color("#afc3d7"), .56, Color("#ffd199"), .81, Color("#8da6b6"), .0047, 1.03, 1.025],
	&"tension": [Color("#829fbf"), .49, Color("#ffbe91"), .78, Color("#8099ab"), .0051, .99, 1.072],
	&"fight": [Color("#a1b9cc"), .53, Color("#ffd2ab"), .81, Color("#91aab8"), .0036, 1.02, 1.038],
	&"escape": [Color("#acbfd1"), .54, Color("#ffd3ab"), .87, Color("#9badbd"), .0018, 1.025, 1.045],
	&"freight": [Color("#8da8c0"), .49, Color("#ffc18e"), .74, Color("#8499b3"), .0035, 1.012, 1.057],
}

var installed := false
var beat: StringName = &""
var target_profile: Array = DAILIES[&"dawn"]
var target_intensities := PackedFloat32Array([0.0,0.0,0.0,0.0,0.0,0.0])
var environment: Environment
var key: DirectionalLight3D
var practic: Array[SpotLight3D] = []
var print_bounce: OmniLight3D
var freight_origin: Vector3
var mobile := false
var blend_remaining := 0.0

func install(stage_node: Node3D, sun: DirectionalLight3D, terrain: Node3D, low: bool) -> void:
	if installed:
		return
	if get_parent()==null:
		stage_node.add_child(self)
	name = "PrologueCinematicLighting"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mobile = low
	key = sun
	var world: WorldEnvironment
	for sibling in key.get_parent().get_children():
		if sibling is WorldEnvironment:
			world = sibling
			break
	if not world or not world.environment:
		push_warning("Cinematic lighting requires the prologue's existing WorldEnvironment.")
		return
	environment = world.environment.duplicate()
	world.environment = environment
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_sky_contribution = .20
	environment.fog_enabled = true
	environment.fog_sky_affect = .15
	environment.fog_light_energy = .95
	environment.fog_height = float(terrain.at(WAKE).y) + .25
	environment.fog_height_density = .11
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.03
	environment.adjustment_saturation = .93
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_white = 1.18
	var skyline := ProceduralSkyMaterial.new()
	skyline.sky_top_color = Color("#477398")
	skyline.sky_horizon_color = Color("#ecd1b4")
	skyline.sky_curve = .24
	skyline.ground_horizon_color = Color("#b2a7ad")
	skyline.ground_bottom_color = Color("#526687")
	skyline.ground_curve = .16
	skyline.sun_angle_max = 11.0
	skyline.sun_curve = .21
	var dawn_sky := Sky.new()
	dawn_sky.radiance_size = Sky.RADIANCE_SIZE_32
	dawn_sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	dawn_sky.sky_material = skyline
	environment.background_mode = Environment.BG_SKY
	environment.sky = dawn_sky
	# Low early sun gives trees and the carriage a long, coherent shadow.
	key.rotation_degrees = Vector3(-21.0,-54.0,0.0)
	key.directional_shadow_max_distance = 42.0 if mobile else 94.0
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if mobile else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	key.shadow_normal_bias = maxf(.72,key.shadow_normal_bias)
	key.shadow_blur = 1.32

	var wake_floor: Vector3 = terrain.at(WAKE)
	var paper_floor: Vector3 = terrain.at(PRINT)
	var fight_floor: Vector3 = terrain.at(CLEARING)
	freight_origin = terrain.at(STATION)
	practic.append(make_spot("WarmBreakInCanopy",Color("#ffce93"),18.0,36.0))
	aim(practic[0],wake_floor+Vector3(5.2,6.6,3.8),wake_floor+Vector3(.2,.08,-2.0))
	practic.append(make_spot("IndigoClearingRim",Color("#9bc9ef"),19.0,38.0))
	aim(practic[1],fight_floor+Vector3(-4.3,4.2,-4.8),fight_floor+Vector3(.6,.9,.13))
	practic.append(make_spot("PaperDawnBounce",Color("#ffe0ac"),6.0,30.0))
	aim(practic[2],paper_floor+Vector3(1.7,2.4,.7),paper_floor+Vector3(.02,.04,.05))
	practic.append(make_spot("StationSodiumArrival",Color("#ffc276"),22.0,38.0))
	practic.append(make_spot("StationSodiumDeparture",Color("#efa65a"),22.0,37.0))
	practic.append(make_spot("StationCoolRim",Color("#8bc5ef"),20.0,36.0))
	place_station_practicals()
	installed = true
	set_phase(&"wake",true)

func make_spot(label: String, tint: Color, reach: float, cone: float) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.name = label
	light.light_color = tint
	light.light_energy = 0.0
	light.light_specular = .45
	light.shadow_enabled = false
	light.spot_range = reach
	light.spot_angle = cone
	light.spot_attenuation = 1.35
	light.spot_angle_attenuation = 1.15
	light.visible = false
	add_child(light)
	return light

func aim(light: SpotLight3D, from: Vector3, to: Vector3) -> void:
	light.global_position = from
	light.look_at(to,Vector3.UP)

func set_freight_location(world_position: Vector3) -> void:
	freight_origin = world_position
	if practic.size()==6:
		place_station_practicals()

func place_station_practicals() -> void:
	aim(practic[3],freight_origin+Vector3(-5.3,6.7,-5.1),freight_origin+Vector3(-1.0,.62,-1.7))
	aim(practic[4],freight_origin+Vector3(7.5,6.0,2.0),freight_origin+Vector3(3.2,1.3,2.4))
	aim(practic[5],freight_origin+Vector3(4.5,5.1,9.0),freight_origin+Vector3(.6,1.5,2.8))

## Optional tight fill for the existing practical photograph. Attached only
## to the cinematic camera and invisible outside the memory shot.
func bind_memory_camera(view: Camera3D) -> void:
	if is_instance_valid(print_bounce):
		return
	print_bounce = OmniLight3D.new()
	print_bounce.name = "MemoryWarmBounce"
	print_bounce.position = Vector3(-.25,.04,-.32)
	print_bounce.light_color = Color("#ffe4bb")
	print_bounce.light_energy = 0.0
	print_bounce.light_specular = .24
	print_bounce.omni_range = .84
	print_bounce.omni_attenuation = 1.55
	print_bounce.shadow_enabled = false
	print_bounce.hide()
	view.add_child(print_bounce)

func set_phase(phase_name: StringName, instant := false) -> void:
	var id := String(phase_name).to_lower()
	var profile: StringName
	var powers: Array[float]
	match id:
		"wake","rise","look":
			profile = &"dawn"
			powers = [.92,.36,.33,0.0,0.0,0.0]
		"photo","memory":
			profile = &"photo"
			powers = [.58,.25,1.12,0.0,0.0,0.0]
		"listen","flyby","evade":
			profile = &"tension"
			powers = [.38,1.31,.27,0.0,0.0,0.0]
		"fight":
			profile = &"fight"
			powers = [.51,1.08,.14,0.0,0.0,0.0]
		"get_car","chase","escape":
			profile = &"escape"
			powers = [.09,.10,0.0,.94,1.18,.39]
		_:
			if "station" in id or "train" in id or "board" in id or "freight" in id or "rail" in id or "arriv" in id or id in ["complete","on_foot","dismount","grip","hang","depart","exit_car"]:
				profile = &"freight"
				powers = [0.0,0.0,0.0,2.29,1.91,.73]
			else:
				profile = &"fight"
				powers = [.33,.47,.12,0.0,0.0,0.0]
	beat = StringName(id)
	target_profile = DAILIES[profile]
	target_intensities = PackedFloat32Array(powers)
	if not installed:
		return
	if instant:
		grade(1.0)
		blend_remaining = 0.0
		set_process(false)
	else:
		blend_remaining = 1.65
		set_process(true)

func _process(delta: float) -> void:
	blend_remaining -= delta
	if blend_remaining <= 0.0:
		grade(1.0)
		set_process(false) # Stop touching render state in a steady beat.
	else:
		grade(1.0-exp(-2.8*delta))

func grade(weight: float) -> void:
	environment.ambient_light_color = environment.ambient_light_color.lerp(target_profile[0],weight)
	environment.ambient_light_energy = lerpf(environment.ambient_light_energy,float(target_profile[1]),weight)
	key.light_color = key.light_color.lerp(target_profile[2],weight)
	key.light_energy = lerpf(key.light_energy,float(target_profile[3]),weight)
	environment.fog_light_color = environment.fog_light_color.lerp(target_profile[4],weight)
	environment.fog_density = lerpf(environment.fog_density,float(target_profile[5]),weight)
	environment.tonemap_exposure = lerpf(environment.tonemap_exposure,float(target_profile[6]),weight)
	environment.adjustment_contrast = lerpf(environment.adjustment_contrast,float(target_profile[7]),weight)
	for n in practic.size():
		var lamp := practic[n]
		lamp.light_energy = lerpf(lamp.light_energy,target_intensities[n],weight)
		lamp.visible = lamp.light_energy>.022
	if is_instance_valid(print_bounce):
		var wanted := .52 if beat==&"memory" else 0.0
		print_bounce.light_energy = lerpf(print_bounce.light_energy,wanted,weight)
		print_bounce.visible = print_bounce.light_energy>.022
