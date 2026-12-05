extends SceneTree
const Population := preload("res://scripts/civilians/population.gd")

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func visit(path: String) -> Node:
	change_scene_to_file(path)
	await scene_changed
	var x := current_scene
	x.settings.sound = false
	x.civilians.clock_rate = 0.0
	await frames(5)
	return x

func venue(scene: Node,key: int,hour: float) -> void:
	var pop: Population = scene.civilians
	expect(pop.activity_sites.has(key),"missing authored alternate route: "+str(key))
	if not pop.activity_sites.has(key):
		return
	var activity: Dictionary = pop.activity_sites[key]
	var line: PackedVector2Array = activity.route
	var axis := line[0].direction_to(line[1])
	var ideal := line[0]-axis*3.1+axis.orthogonal()*1.41
	var ground := 0.0
	if pop.terrain.has_method("ground"):
		ground = float(pop.terrain.ground(ideal))
	for item: Node in pop.active.values():
		item.queue_free()
	pop.active.clear()
	Population.memory.clear()
	scene.hero.reset_at(Vector3(ideal.x,ground+.12,ideal.y))
	pop.warm = true
	pop.set_local_hour(hour)
	# Exercise the real two-stage streaming budget. A fixed camera aimed away
	# from the entrance makes legitimate hidden spawns consistently observable.
	var eye := Camera3D.new()
	scene.stage.add_child(eye)
	eye.global_position = Vector3(ideal.x,ground+2.3,ideal.y)
	eye.look_at(eye.global_position-Vector3(axis.x,0,axis.y))
	eye.make_current()
	await frames(120)
	var guests := 0
	var ids := {}
	var first: Node3D
	for ped: Node in pop.active.values():
		expect(not ids.has(ped.identity.id),"duplicate active ID at venue")
		ids[ped.identity.id] = true
		if ped.identity.get("visit_site","")==activity.name:
			guests += 1
			first = ped
			expect(ped.identity.activity==activity.name and int(ped.identity.id)<400,"visiting identity was replaced")
	expect(guests>=2,"fewer than two real visitors at "+String(activity.name))
	expect(pop.active.size()<=16,"mobile visitor budget exceeded")
	var prepared: Dictionary = pop.baked_sites.get(key,{})
	print("VENUE ",activity.name," scheduled=",guests," validated_paths=",prepared.size()," active=",pop.active.size())
	if is_instance_valid(first):
		# Changing period shouldn't teleport the already visible guest.
		var old := first.global_position
		var id: int = first.identity.id
		pop.set_local_hour(6.76 if hour>10 else 23.50)
		await frames(4)
		expect(is_instance_valid(first) and pop.active.get(id)==first,"visitor vanished at a clock boundary")
		if is_instance_valid(first):
			expect(old.distance_to(first.global_position)<.38,"visitor jumped at a clock boundary")
	eye.queue_free()
	await frames(5)

func run() -> void:
	var scene := await visit("res://scenes/hood/pine_creek_hood.tscn")
	await venue(scene,21,17.0)
	await venue(scene,24,17.0)
	scene = await visit("res://scenes/island/unhinged.tscn")
	await venue(scene,2,17.0)
	await venue(scene,7,9.0)
	scene = await visit("res://scenes/island/unhinged_compact.tscn")
	expect(scene.island.get_node("Metropoli_District_Atelier").get_meta("atelier_landmarks").has("Compact plaza edge"),"compact map keeps its local scenery")
	print("VENUES_TEST failures=",failures)
	unload_current_scene()
	await frames(4)
	quit(0 if failures==0 else 1)
