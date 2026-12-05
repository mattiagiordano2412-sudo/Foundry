extends SceneTree
const Cycle := preload("res://scripts/graphics/day_night.gd")
const Places := preload("res://scripts/civilians/neighborhoods.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func frames(amount: int) -> void:
	for i in amount:
		await physics_frame

func weights(hour: float) -> Vector4:
	var stage := Cycle.sky_at(hour)
	var data := Vector4.ZERO
	data[int(stage.x)] += 1.0-stage.z
	data[int(stage.y)] += stage.z
	return data

func check_continuity() -> void:
	for i in 2400:
		var h := float(i)*.01
		var previous := weights(h-.01)
		var present := weights(h)
		expect(is_equal_approx(present.dot(Vector4.ONE),1.0),"invalid sky mix")
		expect(present.distance_to(previous)<.017,"discontinuous sky blend at %.3f" % h)
		expect(Cycle.lights_at(h).dot(Cycle.lights_at(h-.01))>.998,"discontinuous key-light direction")
	expect(weights(6.25).x>.99 and weights(12.0).y>.99 and weights(19.25).z>.99 and weights(1.0).w>.99,"four distinct panorama peaks")

func visible_lamps(sky: Cycle) -> int:
	var result := 0
	for lamp in sky.light_pool:
		if lamp.visible:
			result += 1
	return result

func visit(path: String) -> Node:
	change_scene_to_file(path)
	await scene_changed
	var scene := current_scene
	scene.settings.sound = false
	await frames(9)
	return scene

func run() -> void:
	check_continuity()
	var scene := await visit("res://scenes/hood/pine_creek_hood.tscn")
	var sky: Cycle = scene.day_night
	expect(sky.installed and sky.light_pool.size()==4,"free-roam mobile day/night installed")
	expect(sky.environment.sky.sky_material==sky.look,"native sky uses panorama material")
	scene.hero.reset_at(Vector3(10,.12,-18.7))
	await frames(5)
	sky.set_hour(12)
	var day_energy := sky.key.light_energy
	expect(day_energy>.45 and sky.key.shadow_enabled and visible_lamps(sky)==0,"sun, day shadows and lights off")
	sky.set_hour(23.95)
	expect(scene.civilians.window==Places.period(23.95) and scene.civilians.window==2,"sky uses same night clock as civilians")
	expect(day_energy>sky.key.light_energy*4 and not sky.key.shadow_enabled,"night light is dimmer and mobile shadows are off")
	var lit := visible_lamps(sky)
	expect(lit>=2 and lit<=4,"real fuel forecourt lights, mobile budget")
	expect(is_equal_approx(float(sky.look.get_shader_parameter("blend_value")),0.0),"solid night texture at midnight")
	await frames(23)
	expect(scene.civilians.hour>23.95 and absf(sky.visual_hour-scene.civilians.hour)<.01,"natural clock drives visual update")
	var next_hour := sky.shared_hour
	scene = await visit("res://scenes/island/unhinged.tscn")
	sky = scene.day_night
	expect(sky.installed and sky.mobile and sky.source.day_night_lamp_points.size()>20,"Metropolis road fixtures registered")
	expect(absf(sky.visual_hour-next_hour)<.02,"time carried across free-roam maps")
	scene.civilians.set_local_hour(.997)
	await frames(20)
	expect(absf(sky.visual_hour-1.0)<.02,"civilian time changes feed the sky in the other direction")
	scene = await visit("res://scenes/island/unhinged_compact.tscn")
	expect(scene.day_night.installed,"compact map uses the same visual clock")
	scene = await visit("res://scenes/prologue/prologue.tscn")
	expect(scene.day_night==null,"prologue preserves its authored environment")
	print("DAY_NIGHT_TEST frames=2400 night_lamps=",lit," failures=",failures)
	unload_current_scene()
	await frames(5)
	quit(0 if failures==0 else 1)
