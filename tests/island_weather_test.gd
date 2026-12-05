extends SceneTree
const Front := preload("res://scripts/graphics/weather/fronts.gd")
const WX := preload("res://scripts/graphics/weather/weather.gd")
const Landmarks := preload("res://scripts/island/outskirts_layout.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool,caption: String) -> void:
	print(("PASS " if value else "FAIL "),caption)
	failures+=int(not value)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	var driver := Front.new(8551)
	var visited: Dictionary={}
	var steepest:=0.0
	for i in 5500:
		var old:=driver.sample.duplicate()
		driver.step(.40)
		visited[driver.state]=true
		for k in old.size():
			steepest=maxf(steepest,absf(driver.sample[k]-old[k]))
	expect(visited.size()==10 and steepest<.061,"10 conditions arise naturally, with continuous fronts instead of jumps")
	var weather_sample:=PackedFloat32Array(Front.PRESETS[Front.State.COLD])
	var lowland:=WX.local_conditions(Vector3(1130,1.8,985),13.1,weather_sample)
	var ridge:=WX.local_conditions(Vector3(940,185,-1062),13.1,weather_sample)
	expect(lowland.rain>.30 and lowland.snow<.03 and ridge.snow>.43 and ridge.rain<.03,
		"the very same front falls as rain at the coast and snow on a cold ridge")
	var mist:=PackedFloat32Array(Front.PRESETS[Front.State.MIST])
	expect(WX.local_conditions(Vector3(1130,1.8,985),6.4,mist).haze>WX.local_conditions(Vector3(-1077,45,-202),6.4,mist).haze+.21,
		"the morning coast gets more haze than inland hills")
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	s.settings.sound=false
	s.hero.set_physics_process(false)
	var weather: WX=s.weather
	s.day_night.set_hour(13.)
	s.hero.global_position=s.island.at(Landmarks.COUNTY_ROAD[3])+Vector3.UP*.13
	await frames(9)
	weather.preview(Front.State.CLEAR,true)
	var sun: float=s.day_night.key.light_energy
	var sky_before: float=s.day_night.look.get_shader_parameter("weather_amount")
	await frames(8)
	expect(weather.effects.rain.multimesh.visible_instance_count==0 and weather.traction_at(2.)>.98,"dry mode has no rain or traction penalty")
	weather.preview(Front.State.RAIN,true)
	await frames(78)
	expect(weather.effects.rain.visible and weather.effects.rain.multimesh.visible_instance_count>170
		and weather.effects.rain.multimesh.instance_count==420,"real rain bank switches on within the mobile cap")
	expect(s.day_night.key.light_energy<sun*.53 and s.day_night.look.get_shader_parameter("weather_amount")>sky_before+.63,
		"rain changes the existing sky and sun, without creating a second world environment")
	expect(weather.water>.76 and weather.traction_at(2.)<.91 and weather.traction_at(2.)>.84,
		"road moisture has a bounded driving effect instead of replacing all vehicle handling")
	var old:=weather.water
	weather.preview(Front.State.CLEARING)
	await frames(150)
	expect(weather.water<old and weather.water>.64 and weather.effects.rain.multimesh.visible_instance_count<85,
		"rain clears before the wet road dries")
	var roof:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(14,.22,14)
	shape.shape=box
	roof.add_child(shape)
	s.stage.add_child(roof)
	roof.position=s.hero.global_position+Vector3.UP*4.2
	weather.preview(Front.State.THUNDER,true)
	await frames(90)
	expect(weather.effects.sheltered and weather.effects.rain.multimesh.visible_instance_count<38,
		"rain is suppressed under an actual roof")
	expect(weather.thunder_strikes==1 and weather.thunder_clock>8.5,
		"thunder flashes are infrequent, never a repeated strobe")
	s.settings.sound=true
	roof.queue_free()
	await frames(120)
	expect(not weather.effects.sheltered and weather.effects.rain_mix.stream!=null and weather.effects.rain_mix.playing,
		"an imported rain loop actually starts outside")
	s.settings.sound=false
	s.hero.global_position=Vector3(940,187,-1062)
	weather.preview(Front.State.COLD,true)
	await frames(165)
	expect(weather.effects.flakes.visible and weather.effects.rain.multimesh.visible_instance_count<30 and weather.ice>.5,
		"highlands have a separate bank of flakes and accumulating white cover")
	expect(not weather.effects.wind_mix.playing and s.hud.weather_readout.text.contains("Nevicata"),
		"mute setting and local condition in the pause menu")
	weather.automatic()
	expect(weather.visual_mode==-1 and weather.front==WX.persistent_front,"automatic weather returns to the real world timeline")
	change_scene_to_file("res://scenes/prologue/prologue.tscn")
	await scene_changed
	await frames(2)
	expect(current_scene.weather==null and current_scene.lighting!=null,"weather never replaces the cinematic prologue light")
	print("WEATHER_TEST modes=",visited.size()," max_step=",steepest," failures=",failures)
	unload_current_scene()
	await frames(4)
	quit(failures)
