extends Node3D
## A visual consumer of the civilian clock in free roam. No changes to the prologue.

const LanternSpill := preload("res://scripts/graphics/lantern_spill.gd")
const PANORAMA := preload("res://assets/environment/day_night/panorama_blend.gdshader")
const PHOTOS: Array[Texture2D] = [
	preload("res://assets/environment/day_night/dawn.jpg"),
	preload("res://assets/environment/day_night/day.jpg"),
	preload("res://assets/environment/day_night/dusk.jpg"),
	preload("res://assets/environment/day_night/night.jpg"),
]
const PAINTED_SKIES: Array[Texture2D] = [
	preload("res://assets/environment/art_sky/dawn-cumulus58.jpg"),
	preload("res://assets/environment/art_sky/day-cumulus58.jpg"),
	preload("res://assets/environment/art_sky/dusk-cumulus58.jpg"),
	preload("res://assets/environment/art_sky/night-cumulus58.jpg"),
]
const STORM_PANORAMA := preload("res://assets/environment/art_sky/storm-cumulus58.jpg")
const SKY_KEY_VECTOR := &"foundry_airlight_key"
const SKY_KEY_COLOR := &"foundry_airlight_color"
const DAWN := 0
const DAY := 1
const DUSK := 2
const NIGHT := 3
const BASE_HOUR := 8.5
const HOUR_SECONDS := 45.0
const LIGHT_RADIUS := 26.0
const PHOTO_YAW := [57.0,155.0,253.0,296.0]
const AMBIENT_COLORS := [Color("#e5c4c6"),Color("#cae2fa"),Color("#ccacd4"),Color("#929fe5")]
const AMBIENT_RATIO := [.78,1.02,.68,.60]
const FOG_DAY := [Color("#a99ec3"),Color("#7faac7"),Color("#a57aa9"),Color("#51477d")]
const KEY_COLOR := [Color("#ffd19a"),Color("#fff0cf"),Color("#ffb28e"),Color("#b2b5ed")]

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
var spill_map: ImageTexture
var painted_island := false
var sun_default := .62
var ambient_default := .42
var fill_default := .14
var fill_tint := Color.WHITE
var fog_default := .001
var shadows_default := true
var last_photo_from := -1
var last_photo_to := -1
var last_blend := -1.0
var light_pool: Array[OmniLight3D] = []
var chosen: Array[Vector3] = []
var civic_sources:=PackedVector3Array()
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
	civic_sources=source.get_meta("civic_practical_lights89",PackedVector3Array())
	painted_island = terrain.has_meta(&"unified_outskirts")
	if painted_island:
		spill_map = LanternSpill.build(terrain)
		RenderingServer.global_shader_parameter_set(&"foundry_lantern_spill",spill_map)
		RenderingServer.global_shader_parameter_set(&"foundry_lantern_map_enabled",1.0)
	focus = hero
	key = sun
	crowd = residents
	mobile = low
	sun_default = sun.light_energy
	ambient_default = environment.ambient_light_energy
	shadows_default = sun.shadow_enabled
	fog_default = environment.fog_density
	fill_default = fill.light_energy if is_instance_valid(fill) else 0.0
	fill_tint = fill.light_color if is_instance_valid(fill) else Color.WHITE
	look.shader = PANORAMA
	look.set_shader_parameter(&"painted_island",painted_island)
	look.set_shader_parameter(&"storm_panorama",STORM_PANORAMA)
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
		lamp.omni_range = 11.6
		lamp.omni_attenuation = 1.44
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

## The same sun still lights the whole island. A broad region changes the
## color of bounced light gradually, so crossing a street cannot flip the sky.
func island_bounce(p:Vector2,n:float) -> Color:
	var warm_valley:=1.0-smoothstep(.34,1.12,((p-Vector2(-94,664))/Vector2(792,438)).length())
	var coast:=maxf(1.0-smoothstep(.28,1.18,((p-Vector2(1210,999))/Vector2(654,511)).length()),
		1.0-smoothstep(.20,1.15,((p-Vector2(-124,-900))/Vector2(465,350)).length()))
	var trees:=1.0-smoothstep(.20,1.10,((p-Vector2(1190,-621))/Vector2(532,486)).length())
	var tint:=Color("#ede3d2").lerp(Color("#b3c9f3"),n)
	tint=tint.lerp(Color("#ddcea7").lerp(Color("#afbedc"),n),warm_valley)
	tint=tint.lerp(Color("#c6e5e0").lerp(Color("#94b9d8"),n),coast)
	return tint.lerp(Color("#b7cbb0").lerp(Color("#9bb3d5"),n),trees)

func lamp_tint(point:Vector3) -> Color:
	var p:=Vector2(point.x,point.z)
	var workshops:=1.0-smoothstep(.40,1.12,((p-Vector2(-493,580))/Vector2(315,250)).length())
	var shows:=1.0-smoothstep(.38,1.12,((p-Vector2(203,685))/Vector2(291,215)).length())
	var shore:=1.0-smoothstep(.37,1.13,((p-Vector2(1300,1064))/Vector2(397,288)).length())
	return Color("#ffcd96").lerp(Color("#ffb76f"),maxf(workshops*.90,shows*.68)).lerp(Color("#ffe0b0"),shore*.71)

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
		look.set_shader_parameter(&"sky_from",PAINTED_SKIES[a] if painted_island else PHOTOS[a])
		look.set_shader_parameter(&"sky_to",PAINTED_SKIES[b] if painted_island else PHOTOS[b])
		look.set_shader_parameter(&"yaw_u",Vector2(.023,.023) if painted_island else
			Vector2(.60-.5-float(PHOTO_YAW[a])/360.0,.60-.5-float(PHOTO_YAW[b])/360.0))
		last_blend = -1.0
	if not is_equal_approx(last_blend,fade):
		look.set_shader_parameter(&"blend_value",fade)
		last_blend = fade
	var n := night_at(visual_hour)
	var near_midnight := minf(visual_hour,24.0-visual_hour)
	var sleeping := 1.0-smoothstep(3.1,5.1,near_midnight)
	RenderingServer.global_shader_parameter_set(&"foundry_architecture_night",Vector2(n,sleeping))
	var ray := lights_at(visual_hour)
	key.global_basis = Basis.looking_at(-ray,Vector3.UP)
	# Suppress the key mid-transition to avoid casting broad fast shadows as its
	# orientation gives way to moonlight. Ambient fill keeps controls readable.
	var daylight_appearance := .48 + .52 * smoothstep(.10,.52,ray.y)
	key.light_color = KEY_COLOR[a].lerp(KEY_COLOR[b],fade)
	key.light_energy = sun_default * daylight_appearance * (1.0-smoothstep(.12,.75,n)) + .091*smoothstep(.66,1.0,n)
	var p:=Vector2.ZERO
	if is_instance_valid(focus):
		p=Vector2(focus.global_position.x,focus.global_position.z)
	if painted_island:
		key.light_energy*=1.08
	var bounce:=island_bounce(p,n)
	var present_coast:=1.0-smoothstep(.22,1.03,((p-Vector2(1461,1118))/Vector2(435,380)).length())
	var lido_bounce:=1.0-smoothstep(.27,1.07,((p-Vector2(-133,-922))/Vector2(480,328)).length())
	present_coast=maxf(present_coast,lido_bounce*.93)
	if painted_island:
		var golden:=smoothstep(16.68,18.75,visual_hour)*(1.-smoothstep(18.86,20.18,visual_hour))
		key.light_color=key.light_color.lerp(Color("#ffbe87"),lido_bounce*golden*.53)
		bounce=bounce.lerp(Color("#edd3b3").lerp(Color("#9fb5e5"),n),lido_bounce*(.16+.19*golden))
	look.set_shader_parameter(&"coastal_palette",present_coast if painted_island else 0.0)
	look.set_shader_parameter(&"art_horizon",bounce)
	look.set_shader_parameter(&"art_blue",n)
	look.set_shader_parameter(&"art_solar",ray)
	key.shadow_enabled = shadows_default and n<.70
	environment.ambient_light_color = AMBIENT_COLORS[a].lerp(AMBIENT_COLORS[b],fade).lerp(bounce,.27+.16*n)
	environment.ambient_light_energy = ambient_default*(lerpf(AMBIENT_RATIO[a],AMBIENT_RATIO[b],fade)+.055+.135*n)
	environment.fog_light_color = FOG_DAY[a].lerp(FOG_DAY[b],fade).lerp(Color("#b8cbdc").lerp(Color("#7c6596"),n),present_coast*.20 if painted_island else 0.)
	environment.fog_density = fog_default*lerpf(1.0,1.16,n)
	if painted_island:
		# Cool fill leaves purple shadows between separate amber pools.
		var violet := Color("#a7a5e8").lerp(Color("#7798d2"),sleeping*.59)
		environment.ambient_light_color = environment.ambient_light_color.lerp(violet,n*.49)
		environment.ambient_light_energy *= lerpf(.94,1.30+.31*present_coast,n)
		# Keep violet distance atmosphere without burying the coast detail.
		environment.fog_density *= 1.0-present_coast*n*.29
		# A coastal sunset should separate the gold-facing plaster from the
		# cooler shaded streets and keep the skyline's silhouette readable.
		# Weather is applied afterward so rain, mist and fronts can override it.
		var marina:=1.-smoothstep(.28,1.12,((p-Vector2(1447,1092))/Vector2(548,426)).length())
		var coastal_gold:=smoothstep(16.12,18.6,visual_hour)*(1.-smoothstep(19.15,20.05,visual_hour))
		key.light_color=key.light_color.lerp(Color("#ffd09d"),marina*coastal_gold*.43)
		environment.ambient_light_color=environment.ambient_light_color.lerp(
			Color("#c2d7ee").lerp(Color("#b1a2e8"),n),marina*(.18+.16*n))
		environment.ambient_light_energy*=1.0+marina*lerpf(.035,.075,n)
		environment.fog_light_color=environment.fog_light_color.lerp(
			Color("#9bbfdf").lerp(Color("#746497"),n),marina*.19)
		environment.fog_density*=1.0-marina*(.23+.14*coastal_gold)
	if is_instance_valid(fill):
		fill.light_energy = fill_default*lerpf(1.0,.53,n)
		fill.light_color = fill_tint.lerp(bounce,.19+.22*n)
	if is_instance_valid(weather):
		weather.apply_lighting(environment,key,fill,look,ray)
	var key_tone:=key.light_color
	RenderingServer.global_shader_parameter_set(SKY_KEY_VECTOR,Vector4(ray.x,ray.y,ray.z,key.light_energy))
	RenderingServer.global_shader_parameter_set(SKY_KEY_COLOR,Vector4(key_tone.r,key_tone.g,key_tone.b,n))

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
			var civic:=false
			for p:Vector3 in civic_sources:
				if source.to_global(p).distance_squared_to(chosen[i])<.16:
					civic=true
					break
			lamp.light_color=Color("#ffd197") if civic else lamp_tint(chosen[i])
			lamp.omni_range=13.0 if civic else 11.6
			lamp.omni_attenuation=1.36 if civic else 1.44
			lamp.light_energy=level*(2.15 if civic else 1.52)

func _exit_tree() -> void:
	if painted_island:
		RenderingServer.global_shader_parameter_set(&"foundry_lantern_map_enabled",0.0)
	if installed:
		RenderingServer.global_shader_parameter_set(&"foundry_architecture_night",Vector2.ZERO)
		RenderingServer.global_shader_parameter_set(SKY_KEY_VECTOR,Vector4(0.2,0.8,0.2,0.0))
