extends SceneTree
const Cycle:=preload("res://scripts/graphics/day_night.gd")
var failures:=0
func _initialize() -> void: run.call_deferred()
func expect(ok:bool,copy:String) -> void:
	print(("PASS " if ok else "FAIL "),copy)
	failures+=int(not ok)

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	var sky:Cycle=s.day_night
	s.settings.sound=false
	s.civilians.clock_rate=0.0
	var close_color:=0.0
	for i in 200:
		var p:=Vector2(-690+i*7,690)
		close_color=maxf(close_color,Vector3(sky.island_bounce(p,1).r,sky.island_bounce(p,1).g,sky.island_bounce(p,1).b).distance_to(
			Vector3(sky.island_bounce(p+Vector2(7,0),1).r,sky.island_bounce(p+Vector2(7,0),1).g,sky.island_bounce(p+Vector2(7,0),1).b)))
	expect(close_color<.025 and sky.island_bounce(Vector2(-493,580),0).r>sky.island_bounce(Vector2(1290,1080),0).r,
		"coast and valley differ but a walking camera has no lighting seam")
	var daylight:=0.0
	var fixtures:Dictionary={}
	for i in 2:
		var hour:=14.2 if i==0 else 21.1
		sky.set_hour(hour)
		s.weather.preview(0,true)
		if i==0:daylight=sky.key.light_energy
		expect(float(sky.look.get_shader_parameter("art_blue"))<.01 if i==0 else float(sky.look.get_shader_parameter("art_blue"))>.91,
			"free-roam sky reaches the right noon and evening palette")
	for q:Vector2 in [Vector2(-486,535),Vector2(-382,651),Vector2(-220,694),Vector2(-11,700),Vector2(76,712)]:
		s.hero.global_position=s.island.at(q)
		sky.set_hour(21.1)
		var count:=0
		for lamp:OmniLight3D in sky.light_pool:
			if lamp.visible:
				count+=1
				fixtures[Vector2(lamp.global_position.x,lamp.global_position.z).snapped(Vector2.ONE)]=true
		expect(count<=4,"walking courtyards use the existing light budget")
	expect(fixtures.size()>=4 and sky.lamp_tint(Vector3(-493,2,580)).b<sky.lamp_tint(Vector3(1300,2,1064)).b,
		"several distinct courtyards have working fixtures and functional color")
	s.weather.preview(6,true)
	expect(sky.key.light_energy<daylight and sky.light_pool.size()==4,
		"rain and time still control lighting without extra mobile lights")
	print("ATMOSPHERE_RESULT sites=",fixtures.size()," failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
