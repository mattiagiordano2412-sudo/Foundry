extends Node3D
## A visual consumer of the civilian clock in free roam. No changes to the prologue.

const PANORAMA := preload("res://assets/environment/day_night/panorama_blend.gdshader")
const PHOTOS: Array[Texture2D] = [
	preload("res://assets/environment/day_night/dawn.jpg"),
	preload("res://assets/environment/day_night/day.jpg"),
	preload("res://assets/environment/day_night/dusk.jpg"),
	preload("res://assets/environment/day_night/night.jpg"),
]
const DAWN := 0
const DAY := 1
const DUSK := 2
const NIGHT := 3
const BASE_HOUR := 8.5
const HOUR_SECONDS := 45.0
const LIGHT_RADIUS := 26.0
const PHOTO_YAW := [57.0,155.0,253.0,296.0]
const AMBIENT_COLORS := [Color("#d3bacc"),Color("#dceafa"),Color("#cba0a9"),Color("#8baddb")]
const AMBIENT_RATIO := [.72,1.0,.62,.55]
const FOG_DAY := [Color("#b09cae"),Color("#a6bdcc"),Color("#a37a81"),Color("#233859")]
const KEY_COLOR := [Color("#ffc796"),Color("#fff4d9"),Color("#ffb27b"),Color("#9ebdeb")]

static var shared_hour := BASE_HOUR

var weather: Node
var look := ShaderMaterial.new()
var environment: Environment
var key: DirectionalLight3D
var fill: DirectionalLight3D
var crowd: Node
var focus: Node3D
var source: Node3D
var mobile := false
var visual_hour := BASE_HOUR
var hour_without_crowd := BASE_HOUR
var dawn_to_night := Vector3.ZERO
var installed := false
var sun_default := .62
var ambient_default := .42
var fill_default := .14
var fog_default := .001
var shadows_default := true
var last_photo_from := -1
var last_photo_to := -1
var last_blend := -1.0
var light_pool: Array[OmniLight3D] = []
var chosen: Array[Vector3] = []
var countdown := 0.0
var light_countdown := 0.0

func install(terrain: Node3D, sun: DirectionalLight3D, hero: Node3D, residents: Node, low: bool) -> void:
	name = "DayNight"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var world: WorldEnvironment
	for sibling in sun.get_parent().get_children():
		if sibling is WorldEnvironment:
			world = sibling
		elif sibling is DirectionalLight3D and sibling!=sun:
			fill = sibling
	if not world or not world.environment:
		push_warning("Missing free-roam WorldEnvironment for the day/night renderer")
		set_process(false)
		return
	environment = world.environment.duplicate()
	world.environment = environment
	source = terrain
	focus = hero
	key = sun
	crowd = residents
	mobile = low
	sun_default = sun.light_energy
	ambient_default = environment.ambient_light_energy
	shadows_default = sun.shadow_enabled
	fog_default = environment.fog_density
	fill_default = fill.light_energy if is_instance_valid(fill) else 0.0
	look.shader = PANORAMA
	var panorama := Sky.new()
	panorama.radiance_size = Sky.RADIANCE_SIZE_32 if low else Sky.RADIANCE_SIZE_64
	panorama.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	panorama.sky_material = look
	environment.background_mode = Environment.BG_SKY
	environment.sky = panorama
	environment.fog_sky_affect = minf(environment.fog_sky_affect,.21)
	for i in (4 if low else 7):
		var lamp := OmniLight3D.new()
		lamp.name = "NightPool_%d" % i
		lamp.light_color = Color("#ffc685")
		lamp.omni_range = 9.0
		lamp.omni_attenuation = 1.3
		lamp.shadow_enabled = false
		lamp.hide()
		add_child(lamp)
		light_pool.append(lamp)
	installed = true
	set_hour(shared_hour)

func set_hour(value: float) -> void:
	var local_hour := fposmod(value,24.0)
	if is_instance_valid(crowd):
		crowd.set_local_hour(local_hour)
	hour_without_crowd = local_hour
	refresh_light(local_hour)
	select_lamp_positions()
	update_lamp_strength()

func _process(delta: float) -> void:
	if not installed:
		return
	var current := hour_without_crowd
	if is_instance_valid(crowd):
		current = float(crowd.hour)
	else:
		hour_without_crowd = fposmod(hour_without_crowd+delta/HOUR_SECONDS,24.0)
		current = hour_without_crowd
	shared_hour = current
	countdown -= delta
	if countdown>0:
		return
	countdown = .13
	refresh_light(current)
	light_countdown -= .13
	if light_countdown<=0:
		light_countdown = .52
		select_lamp_positions()
	update_lamp_strength()

static func sky_at(value: float) -> Vector3:
	var h := fposmod(value,24.0)
	if h<4.65 or h>=21.8:
		return Vector3(NIGHT,NIGHT,0)
	if h<6.12:
		return Vector3(NIGHT,DAWN,smoothstep(4.65,6.12,h))
	if h<6.62:
		return Vector3(DAWN,DAWN,0)
	if h<9.3:
		return Vector3(DAWN,DAY,smoothstep(6.62,9.3,h))
	if h<16.35:
		return Vector3(DAY,DAY,0)
	if h<19.1:
		return Vector3(DAY,DUSK,smoothstep(16.35,19.1,h))
	if h<19.42:
		return Vector3(DUSK,DUSK,0)
	return Vector3(DUSK,NIGHT,smoothstep(19.42,21.8,h))

static func night_at(value: float) -> float:
	var h := fposmod(value,24.0)
	return 1.0-smoothstep(4.95,6.74,h) if h<12 else smoothstep(18.18,20.53,h)

static func direction(altitude: float, azimuth: float) -> Vector3:
	var tilt := deg_to_rad(altitude)
	var turn := deg_to_rad(azimuth)
	return Vector3(sin(turn)*cos(tilt),sin(tilt),-cos(turn)*cos(tilt))

static func lights_at(value: float) -> Vector3:
	var h := fposmod(value,24.0)
	var night := night_at(h)
	var daylight := clampf((h-6.1)/(19.4-6.1),0.0,1.0)
	var height := 1.8+58.0*sin(PI*daylight)
	var azimuth := lerpf(PHOTO_YAW[DAWN],PHOTO_YAW[DUSK],daylight)
	var sun_ray := direction(height,azimuth)
	var moon_ray := direction(14,PHOTO_YAW[NIGHT])
	return sun_ray.slerp(moon_ray,smoothstep(.35,.91,night)).normalized()

func refresh_light(value: float) -> void:
	visual_hour = fposmod(value,24.0)
	shared_hour = visual_hour
	dawn_to_night = sky_at(visual_hour)
	var a := int(dawn_to_night.x)
	var b := int(dawn_to_night.y)
	var fade := dawn_to_night.z
	if a!=last_photo_from or b!=last_photo_to:
		last_photo_from = a
		last_photo_to = b
		look.set_shader_parameter(&"sky_from",PHOTOS[a])
		look.set_shader_parameter(&"sky_to",PHOTOS[b])
		look.set_shader_parameter(&"yaw_u",Vector2(.60-.5-float(PHOTO_YAW[a])/360.0,.60-.5-float(PHOTO_YAW[b])/360.0))
		last_blend = -1.0
	if not is_equal_approx(last_blend,fade):
		look.set_shader_parameter(&"blend_value",fade)
		last_blend = fade
	var n := night_at(visual_hour)
	var ray := lights_at(visual_hour)
	key.global_basis = Basis.looking_at(-ray,Vector3.UP)
	# Suppress the key mid-transition to avoid casting broad fast shadows as its
	# orientation gives way to moonlight. Ambient fill keeps controls readable.
	var daylight_appearance := .48 + .52 * smoothstep(.10,.52,ray.y)
	key.light_color = KEY_COLOR[a].lerp(KEY_COLOR[b],fade)
	key.light_energy = sun_default * daylight_appearance * (1.0-smoothstep(.12,.75,n)) + .075*smoothstep(.66,1.0,n)
	key.shadow_enabled = shadows_default and n<.70
	environment.ambient_light_color = AMBIENT_COLORS[a].lerp(AMBIENT_COLORS[b],fade)
	environment.ambient_light_energy = ambient_default*lerpf(AMBIENT_RATIO[a],AMBIENT_RATIO[b],fade)
	environment.fog_light_color = FOG_DAY[a].lerp(FOG_DAY[b],fade)
	environment.fog_density = fog_default*lerpf(1.0,1.16,n)
	if is_instance_valid(fill):
		fill.light_energy = fill_default*lerpf(1.0,.40,n)
	if is_instance_valid(weather):
		weather.apply_lighting(environment,key,fill,look,ray)

func select_lamp_positions() -> void:
	chosen.clear()
	if night_at(visual_hour)<.04 or not is_instance_valid(focus) or not is_instance_valid(source):
		return
	var posts: PackedVector3Array = source.day_night_lamp_points
	var samples: Array[Vector4] = []
	var origin := focus.global_position
	for point in posts:
		var p := source.to_global(point)
		var d := p.distance_squared_to(origin)
		if d<LIGHT_RADIUS*LIGHT_RADIUS:
			samples.append(Vector4(p.x,p.y,p.z,d))
	samples.sort_custom(func(a: Vector4,b: Vector4) -> bool: return a.w < b.w)
	for i in mini(light_pool.size(),samples.size()):
		var point := samples[i]
		chosen.append(Vector3(point.x,point.y,point.z))

func update_lamp_strength() -> void:
	var level := night_at(visual_hour)
	for i in light_pool.size():
		var lamp := light_pool[i]
		lamp.visible = level>.035 and i<chosen.size()
		if lamp.visible:
			lamp.global_position = chosen[i]
			lamp.light_energy = level*.91
