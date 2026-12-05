extends Node3D
## Weather is an extra layer of the existing island clock, not a second sky.
const Front := preload("res://scripts/graphics/weather/fronts.gd")
const Precip := preload("res://scripts/graphics/weather/precipitation.gd")
const SURFACE := &"foundry_weather_surface"
const WIND := &"foundry_weather_wind"
const SNOWLINE := &"foundry_weather_snowline"
const SEA := Vector2(1140,1010)
static var persistent_front: RefCounted
static var persistent_water := Vector2.ZERO

var front: Front
var effects: Node3D
var actor: Node3D
var fleet: Node
var hud: Control
var sky: Node3D
var settings: Resource
var clock := 0.
var cloud_scroll := Vector2.ZERO
var weather_wind := Vector2.ZERO
var air := 17.
var air_here := 17.
var snowline := 220.
var water := 0.
var ice := 0.
var local_rain:=0.
var local_snow:=0.
var local_haze:=0.
var cloud:=0.07
var flash:=0.
var thunder_clock:=0.0
var thunder_in:= -1.
var thunder_strikes := 0
var refresh_timer:=0.
var forecast: Dictionary = {}
var night:=0.
var low := false
var visual_mode := -1
var local_hazard := 0.
var rng:=RandomNumberGenerator.new()

func install(day: Node3D, player: Node3D, garage: Node, overlay: Control, profile: Resource, mobile: bool) -> void:
	name="IslandWeather"
	process_mode=Node.PROCESS_MODE_PAUSABLE
	sky=day
	actor=player
	fleet=garage
	hud=overlay
	settings=profile
	low=mobile
	rng.seed=502074
	if not is_instance_valid(persistent_front):
		persistent_front=Front.new()
	front=persistent_front
	water=persistent_water.x
	ice=persistent_water.y
	effects=Precip.new()
	add_child(effects)
	effects.setup(low)
	sky.weather=self
	update_sample(actor.global_position,sky.visual_hour,0.)
	publish()

static func local_conditions(p: Vector3,hour: float,profile: PackedFloat32Array) -> Dictionary:
	var evening:=.5+.5*cos((hour-4.)*TAU/24.)
	var moisture:=clampf(1.-Vector2(p.x,p.z).distance_to(SEA)/460.,0.,1.)
	moisture=maxf(moisture,clampf(1.-Vector2(p.x,p.z).distance_to(Vector2(-1535,-897))/390.,0.,1.))
	moisture=maxf(moisture,(1.-smoothstep(25.,140.,absf(p.x+247.)))*smoothstep(145.,440.,p.z)*.61)
	var forest:=smoothstep(720.,1270.,p.x)*(1.-smoothstep(-120.,350.,p.z))
	var base:=19.-8.*evening-13.2*profile[4]+2.0*moisture
	var air_here:=base-maxf(p.y,0.)*.077-.9*forest
	var snow_fraction:=1.-smoothstep(-.85,1.5,air_here)
	var precipitation:=clampf(profile[1]*(.77+.22*forest+.18*moisture+.24*smoothstep(18.,145.,p.y)),0.,1.)
	var fog:=clampf(profile[2]*(.45+.53*moisture+.32*forest + evening*.15) + rain_fog(precipitation),0.,1.)
	var snowline:=clampf((19.-8.*evening-13.2*profile[4])/.077,-18.,300.)
	return {"rain":precipitation*(1.-snow_fraction),"snow":precipitation*snow_fraction,
		"haze":fog,"temperature":air_here,"base":base,"snowline":snowline}

static func rain_fog(precip: float) -> float:
	return precip*.17

func update_sample(p: Vector3,hour: float,delta: float) -> void:
	var local:=local_conditions(p,hour,front.sample)
	var weight:=1.-exp(-delta*.85) if delta>0. else 1.
	local_rain=lerpf(local_rain,float(local.rain),weight)
	local_snow=lerpf(local_snow,float(local.snow),weight)
	local_haze=lerpf(local_haze,float(local.haze),weight)
	local_hazard=lerpf(local_hazard,clampf((local_rain*.61+local_snow*.27),0.,1.),weight)
	air=lerpf(air,float(local.base),weight)
	air_here=lerpf(air_here,float(local.temperature),weight)
	snowline=lerpf(snowline,float(local.snowline),weight)
	cloud=front.sample[0]
	weather_wind=front.wind_direction()*front.sample[3]
	var raining_globally:=front.sample[1]
	if raining_globally>.11:
		water=move_toward(water,clampf(raining_globally*1.63,.02,1.),delta*(.014+raining_globally*.081))
	else:
		var dryness:=.006+.013*(1.-cloud)+.013*front.sample[3]
		water=move_toward(water,0.,delta*dryness)
	var frozen_highlands:=smoothstep(.41,.89,front.sample[4])*raining_globally
	ice=move_toward(ice,clampf(frozen_highlands*1.5,0.,1.),delta*(.044 if frozen_highlands>.14 else .003))
	if visual_mode<0:
		persistent_water=Vector2(water,ice)

func _physics_process(delta: float) -> void:
	if not is_instance_valid(actor) or not is_instance_valid(sky):
		return
	clock+=delta
	if visual_mode<0:
		front.step(delta)
	var eye := actor.global_position+Vector3.UP*1.55
	var cam:=get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(eye)<256.0:
		eye=eye.lerp(cam.global_position,.55)
	var active: Node = fleet.active if is_instance_valid(fleet) else null
	var climate_origin:=actor.global_position
	if is_instance_valid(active):
		climate_origin=active.global_position
	update_sample(climate_origin,sky.visual_hour,delta)
	var hour: float=sky.visual_hour
	night=1.-smoothstep(4.95,6.74,hour) if hour<12. else smoothstep(18.18,20.53,hour)
	cloud_scroll+=weather_wind*delta*.035
	update_thunder(delta)
	effects.apply(delta,eye,local_rain,local_snow,front.wind_direction(),front.sample[3],night,clock,settings.sound,is_instance_valid(active))
	if is_instance_valid(active):
		active.weather_traction=traction_at(climate_origin.y)
	refresh_timer-=delta
	if refresh_timer<=0.0:
		refresh_timer=.16
		publish()

func traction_at(height: float) -> float:
	var frost:=ice*smoothstep(snowline-8.,snowline+15.,height)
	return clampf(1.-water*.13-frost*.14,.83,1.)

func update_thunder(delta: float) -> void:
	flash=move_toward(flash,0.,delta*1.28)
	if thunder_in>=0.0:
		thunder_in-=delta
		if thunder_in<=0.:
			effects.play_thunder(front.sample[5],settings.sound)
			thunder_in=-1.
	thunder_clock=maxf(0.,thunder_clock-delta)
	if front.sample[5]>.45 and thunder_clock<=0.:
		thunder_clock=rng.randf_range(11.5,23.0)
		# A single soft flash, never a strobe.
		flash=rng.randf_range(.27,.44)
		thunder_in=rng.randf_range(1.0,2.50)
		thunder_strikes+=1

func publish() -> void:
	RenderingServer.global_shader_parameter_set(SURFACE,Vector4(water,ice,local_rain,clock))
	RenderingServer.global_shader_parameter_set(SNOWLINE,snowline)
	RenderingServer.global_shader_parameter_set(WIND,Vector4(weather_wind.x,weather_wind.y,front.sample[3],clock))
	var a:=front.state if visual_mode<0 else visual_mode
	var next:=front.following
	var current:String=Front.NAMES[a]
	if local_snow>.20 and local_snow>local_rain:
		current="Nevicata"
	var wind_name: String=["E","SE","S","SO","O","NO","N","NE"][posmod(roundi(front.wind_direction().angle()/(PI*.25)),8)]
	var current_minutes:=roundi(sky.visual_hour*60.)
	var title:="%s · %02d:%02d · %d °C" % [current,current_minutes/60,current_minutes%60,roundi(air_here)]
	var subtitle:="In arrivo: %s  /  Vento %s" % [Front.NAMES[next],wind_name]
	if visual_mode>=0:
		subtitle="Anteprima meteo  /  Vento %s" % wind_name
	if water>.31 and local_rain<.095:
		subtitle="Fondo ancora bagnato  /  "+subtitle
	if is_instance_valid(hud):
		hud.set_weather_readout(title,subtitle)
	forecast={"condition":current,"target":Front.NAMES[next],"temperature":air_here,"cloud":cloud,
		"rain":local_rain,"snow":local_snow,"haze":local_haze,"wetness":water,"cover":ice,"snowline":snowline,
		"thunder":thunder_strikes,"flash":flash,"wind":weather_wind}
	forecast.merge(effects.diagnostics)

func apply_lighting(environment: Environment,key: DirectionalLight3D, fill: DirectionalLight3D, mat: ShaderMaterial, solar: Vector3) -> void:
	if front==null:
		return
	var opaque:=smoothstep(.15,.98,cloud)
	var haze:=pow(clampf(local_haze,0.,1.),1.24)
	var storm:=front.sample[5]
	key.light_energy*=1.-opaque*.74
	key.light_energy+=flash*.41
	key.light_color=key.light_color.lerp(Color("#bed1dd"),opaque*.53)
	if is_instance_valid(fill):
		fill.light_energy*=1.-opaque*.24
	environment.ambient_light_color=environment.ambient_light_color.lerp(Color("#a2b3c2").lerp(Color("#526987"),night*.55),opaque*.60)
	environment.ambient_light_energy=environment.ambient_light_energy*(1.-opaque*.30)+flash*.14
	environment.fog_enabled=true
	var tint:=Color("#b9c9cb").lerp(Color("#798494"),storm*.51).lerp(Color("#293951"),night*.72)
	environment.fog_light_color=environment.fog_light_color.lerp(tint,haze*.82+opaque*.16)
	environment.fog_density+=haze*.034
	environment.fog_sky_affect=.16+haze*.19
	mat.set_shader_parameter("weather_amount",cloud)
	mat.set_shader_parameter("weather_advection",cloud_scroll)
	mat.set_shader_parameter("weather_flash",flash)
	mat.set_shader_parameter("weather_haze",haze)
	mat.set_shader_parameter("weather_dark",night)
	mat.set_shader_parameter("weather_sun",solar)

func preview(preset: int,instant_ground := false) -> void:
	# Development/demo weather uses isolated state and never overwrites free roam.
	if visual_mode<0:
		front=Front.new()
	visual_mode=preset
	front.preview(preset)
	update_sample(actor.global_position,sky.visual_hour,0.)
	if instant_ground:
		water=clampf(front.sample[1]*1.63,0.,1.)
		ice=front.sample[4]*front.sample[1]
	publish()
	sky.refresh_light(sky.visual_hour)

func automatic() -> void:
	if visual_mode<0:
		return
	visual_mode=-1
	front=persistent_front
	water=persistent_water.x
	ice=persistent_water.y
	flash=0.0
	thunder_in=-1.0
	update_sample(actor.global_position,sky.visual_hour,0.)
	publish()
	sky.refresh_light(sky.visual_hour)

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(SURFACE,Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(SNOWLINE,300.)
	RenderingServer.global_shader_parameter_set(WIND,Vector4.ZERO)
