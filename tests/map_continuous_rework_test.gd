extends SceneTree
# One starting point per itinerary, no teleports between numbered
# waypoints. The touch stick and hero use their regular gameplay code.
var world: Node
var failures := 0
var metres := 0.0
func _initialize() -> void:
	run.call_deferred()

func wait_frames(n: int) -> void:
	for i in n:
		await physics_frame

func path(label_name: String, points: PackedVector2Array) -> void:
	var start_metres := metres
	for p in points:
		var start := Vector2(world.hero.global_position.x,world.hero.global_position.z)
		var arrived := false
		for i in maxi(370,ceili(start.distance_to(p)*60.0/1.53)+125):
			var here := Vector2(world.hero.global_position.x,world.hero.global_position.z)
			var remaining := p-here
			if remaining.length()<.49:
				arrived=true
				break
			var it := Vector3(remaining.x,0,remaining.y).rotated(Vector3.UP,-float(world.camera.yaw))
			world.control.stick = -Vector2(it.x,it.z).normalized()*minf(1.0,remaining.length()+.46)
			await physics_frame
			var now := Vector2(world.hero.global_position.x,world.hero.global_position.z)
			metres += now.distance_to(here)
			if world.hero.global_position.y<-.31:
				break
		if not arrived:
			world.control.stick=Vector2.ZERO
			failures += 1
			print("FAIL ",label_name," reach=",p," actual=",world.hero.global_position)
			for k in world.hero.get_slide_collision_count():
				var hit = world.hero.get_slide_collision(k)
				print("  collision ",hit.get_collider().name," point=",hit.get_position())
			return
	world.control.stick=Vector2.ZERO
	print("PASS ",label_name," steps=",points.size()," metres=",snappedf(metres-start_metres,.01))

func run() -> void:
	change_scene_to_file("res://scenes/hood/pine_creek_hood.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.control.desktop=false
	world.day_night.set_hour(10)
	world.hero.reset_at(Vector3(50.04,.21,21.32))
	await wait_frames(14)
	var lake := PackedVector2Array([Vector2(50.04,21.32),Vector2(55.1,20.96),Vector2(60.2,20.22),
		Vector2(65.0,20.39),Vector2(70.01,18.83)])
	await path("Pine Creek: east bank path in daylight",lake)
	world.day_night.set_hour(22)
	lake.reverse()
	await path("Pine Creek: return in the dark",lake)
	world.day_night.set_hour(17.0)
	var district: Node3D = world.town_map.district
	var hood_local := PackedVector2Array([Vector2(-19.1,35.0),Vector2(-19.1,65.0),Vector2(-19.1,71.0),
		Vector2(-19.1,80.3),Vector2(-19.1,91.2),Vector2(-19.1,99.28),Vector2(-23.3,99.28)])
	var hood := PackedVector2Array()
	for site in hood_local:
		var pos := district.to_global(Vector3(site.x,.22,-site.y))
		hood.append(Vector2(pos.x,pos.z))
	world.hero.reset_at(Vector3(hood[0].x,.35,hood[0].y))
	await wait_frames(15)
	await path("Hood: court path to garden and Piazza 17 without a reset",hood)
	hood.reverse()
	await path("Hood: Piazza 17 to court entrance",hood)
	unload_current_scene()
	await wait_frames(5)
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.control.desktop=false
	world.day_night.set_hour(10)
	await wait_frames(23)
	var district_layer: Node = world.island.get_node("Metropoli_District_Atelier")
	var garden: PackedVector2Array = district_layer.get_meta("tide_garden_link")
	var terrace: PackedVector2Array = district_layer.get_meta("marina_links")[1]
	world.hero.reset_at(Vector3(garden[0].x,world.island.ground(garden[0])+.19,garden[0].y))
	await wait_frames(12)
	var blended := PackedVector2Array([garden[0],garden[8],garden[18],garden[garden.size()-1],terrace[9],terrace[4],terrace[0]])
	await path("Marina: tide garden to Marina Club without a reset",blended)
	blended.reverse()
	world.day_night.set_hour(22)
	await path("Marina: return along the lit route",blended)
	var names: Array[String] = []
	for entry: Dictionary in world.minimap.local_venues:
		names.append(entry.label)
	var font := ThemeDB.fallback_font
	var widths_fit := true
	for label_name in names:
		widths_fit = widths_fit and font.get_string_size(label_name,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x+10<=116.0
	var labels_ok := names.has("GIARDINI MAREA") and names.has("CANAL UNION") and widths_fit
	failures += int(not labels_ok)
	print("MINIMAP contextual_names=",names," mobile_width_fit=",labels_ok)
	print("CONTINUOUS_REWORK metres=",snappedf(metres,.1)," failures=",failures)
	unload_current_scene()
	await wait_frames(5)
	quit(failures)
