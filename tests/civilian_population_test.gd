extends "res://tests/unhinged_region_test.gd"

const Catalog := preload("res://scripts/civilians/catalog.gd")
const Population := preload("res://scripts/civilians/population.gd")
const HoodRoute := preload("res://tests/hood_route_test.gd")
const Pedestrian := preload("res://scripts/civilians/pedestrian.gd")

var checked_routes := 0
var peak := 0
var met := {}
var events: Array = []
var prior_location := {}
var max_instant_step := 0.0
var town_walk := 0.0
var drive_metres := 0.0
var route_telemetry := true

func run() -> void:
	var shapes := {}
	var names := {}
	var habits := 0
	for i in Catalog.ZONES.size():
		for person in Catalog.people_at(i):
			var signature := "%s/%s/%s/%s/%s/%s/%s" % [person.frame,person.height,person.face,person.hair,person.wardrobe,person.cut,person.prop]
			shapes[signature] = true
			names[person.name] = true
			habits += int(not person.habit.is_empty())
	var population_size := Catalog.ZONES.size()*Catalog.PEOPLE_PER_ZONE
	expect(shapes.size()==population_size and names.size()==population_size and habits==population_size,
		"all catalog names, habits and geometry combinations are distinct where expected")
	physics_frame.connect(telemetry)

	await open_map("res://scenes/island/unhinged.tscn")
	await audit_routes()
	var population: Population = scene.civilians
	expect(not population.active.is_empty() and not scene.admin,"civilians appear in normal Metropoli play")
	var road: PackedVector2Array = scene.island.road_segments[1]
	var a := find_route_index(road,Vector2(-1290,-477))
	var b := find_route_index(road,Vector2(-1390,-20))
	var section := road.slice(a,b+1)
	var car: SandboxVehicle = scene.fleet.cars[0]
	expect(await drive_section(car,section,11.3),"continuous Metropoli drive past western neighborhoods")
	for i in range(1,section.size()):
		drive_metres += section[i-1].distance_to(section[i])

	section.reverse()
	expect(await drive_section(car,section,11.3),"return drive from the other end of the western route")
	drive_metres *= 2.0

	await open_map("res://scenes/island/unhinged_compact.tscn")
	await audit_routes()
	expect(not scene.civilians.active.is_empty(),"compact island has its own live residents")

	await open_map("res://scenes/hood/pine_creek_hood.tscn")
	await audit_routes()
	scene.hero.reset_at(scene.home)
	var route := HoodRoute.LINK.duplicate()
	route.append(Vector2(-61.2,-70.0))
	route.append(Vector2(-71.1,-67.4))
	route.append(Vector2(-71.1,-64.07))
	route.append(Vector2(-74.0,-59.0))
	expect(await walk_with(route),"continuous walk from Pine Creek to the Hood court")
	route.reverse()
	route.append(Vector2(scene.home.x,scene.home.z))
	expect(await walk_with(route),"return through Hood and Pine Creek")
	route_telemetry = false
	await reactions()

	expect(checked_routes==population_size,"all zones validate every assigned journey")
	expect(peak<=scene.civilians.maximum,"active population stayed inside the preset budget")
	expect(max_instant_step<.30,"no large horizontal jumps between physics samples")
	print("CIVILIAN_METRICS routes=%d encountered=%d peak=%d walk_m=%.1f drive_m=%.1f max_step_m=%.3f" %
		[checked_routes,met.size(),peak,town_walk,drive_metres,max_instant_step])
	unload_current_scene()
	await frames(6)
	quit(1 if failures else 0)

func open_map(path: String) -> void:
	events.clear()
	prior_location.clear()
	change_scene_to_file(path)
	await scene_changed
	scene = current_scene
	scene.settings.sound = false
	scene.control.desktop = false
	scene.hud.desktop = false
	scene.hud.layout()
	scene.civilians.observed.connect(func(id,kind,response,direct): events.append([id,kind,response,direct]))
	await frames(32)

func audit_routes() -> void:
	var pop: Population = scene.civilians
	for zone: Dictionary in pop.wards:
		var plans := pop.routes.build(zone)
		checked_routes += plans.size()
		expect(plans.size()==Catalog.PEOPLE_PER_ZONE,"%d verified routes at %s" % [plans.size(),zone.name])

func walk_with(route: Array) -> bool:
	for target: Vector2 in route:
		var reached := false
		for tick in 1680:
			var here := Vector2(scene.hero.position.x,scene.hero.position.z)
			var remaining := target-here
			if remaining.length()<.39:
				reached = true
				break
			var local := Vector3(remaining.x,0,remaining.y).rotated(Vector3.UP,-scene.camera.yaw)
			scene.control.stick = -Vector2(local.x,local.z).normalized()*minf(1.0,remaining.length()+.46)
			await physics_frame
			town_walk += Vector2(scene.hero.position.x,scene.hero.position.z).distance_to(here)
			if scene.hero.position.y<-.35:
				break
		if not reached:
			print("Walk stopped near ",scene.hero.position," en route to ",target)
			scene.control.stick = Vector2.ZERO
			return false
	scene.control.stick = Vector2.ZERO
	return true

func telemetry() -> void:
	if not route_telemetry or not is_instance_valid(scene) or not is_instance_valid(scene.civilians):
		return
	var current := {}
	var pop: Population = scene.civilians
	peak = maxi(peak,pop.active.size())
	for id in pop.active.keys():
		var person: Pedestrian = pop.active[id]
		var point := person.global_position
		if person.global_position.distance_to(scene.hero.global_position)<29.0:
			met[id] = true
		if prior_location.has(id):
			max_instant_step = maxf(max_instant_step,Pedestrian.flat(point-prior_location[id]).length())
		current[id] = point
	prior_location = current

func reactions() -> void:
	var pop: Population = scene.civilians
	var car: SandboxVehicle = scene.fleet.cars[0]
	var point := Vector3(12.2,.045,-14.5)
	var team: Array = Catalog.people_at(19)
	var crowd: Array[Pedestrian] = []
	# Staged only for repeatable reaction tests in the same playable forecourt.
	pop.scan_time = 40.0
	for old: Pedestrian in pop.active.values():
		old.queue_free()
	pop.active.clear()
	prior_location.clear()
	for i in 3:
		var person := Pedestrian.new()
		var base := point+Vector3(i*1.1,0,0)
		var walk_segment := PackedVector3Array([base,base+Vector3(0,0,3.8),base+Vector3(0,0,6.0)])
		person.setup(team[[0,1,3][i]],walk_segment,{"wait":35.0,"position":base})
		person.reacted.connect(func(id,kind,answer,direct): events.append([id,kind,answer,direct]))
		pop.add_child(person)
		pop.active[person.identity.id] = person
		crowd.append(person)
	await frames(12)
	var witness := crowd[0]
	events.clear()
	scene.hero.reset_at(witness.global_position+Vector3(-2.90,.03,-.20))
	await approach(witness.global_position+Vector3(-2.9,0,2.1),80)
	expect(not events.any(func(e): return e[0]==witness.identity.id),"normal parallel walk does not trigger a stare")

	events.clear()
	scene.hero.reset_at(witness.global_position+Vector3(-.57,.025,0))
	await approach(witness.global_position,35)
	expect(events.any(func(e): return e[1]==&"bump"),"the original movement input triggers a bump reaction")
	scene.control.stick = Vector2.ZERO
	await frames(230)
	expect(witness.reaction==&"","civilian returns to the previous routine")

	var barriers := StaticBody3D.new()
	barriers.collision_layer = 1
	var panel := BoxShape3D.new()
	panel.size = Vector3(2.6,2.4,.28)
	var wall := CollisionShape3D.new()
	wall.shape = panel
	barriers.add_child(wall)
	var hidden := crowd[2]
	barriers.position = hidden.global_position+Vector3(.32,1.18,1.45)
	pop.add_child(barriers)
	car.park_at(point+Vector3(0,.14,5.9),PI)
	scene.fleet.enter(car)
	await frames(10)
	events.clear()
	var horn := InputEventScreenTouch.new()
	horn.index = 4
	horn.position = scene.hud.buttons[&"horn"][0]
	horn.pressed = true
	root.push_input(horn,true)
	await frames(2)
	horn.pressed = false
	root.push_input(horn,true)
	await frames(80)
	expect(events.any(func(e): return e[1]==&"horn" and e[3]),"the touch horn triggers a visual reaction")
	expect(events.any(func(e): return e[0]==hidden.identity.id and e[1]==&"horn" and e[2]==&"listen" and not e[3]),
		"the wall blocks identification and leaves an audible-only reaction")
	expect(events.any(func(e): return e[1]==&"horn" and e[2]==&"listen") and events.any(func(e): return e[1]==&"horn" and e[2]!=&"listen"),
		"the horn reaches several civilians with individual delays")
	await frames(270)
	var crash_target := StaticBody3D.new()
	var crash_box := CollisionShape3D.new()
	var crash_shape := BoxShape3D.new()
	crash_shape.size = Vector3(2.4,1.3,.45)
	crash_box.shape = crash_shape
	crash_target.position = point+Vector3(0,.65,-2.5)
	crash_target.add_child(crash_box)
	pop.add_child(crash_target)
	events.clear()
	scene.control.stick = Vector2(0,-1)
	await frames(184)
	scene.control.stick = Vector2.ZERO
	expect(events.any(func(e): return e[1]==&"crash"),"physical collision causes a crash reaction")
	scene.fleet.leave_to(scene.home)
	for person in crowd:
		pop.active.erase(person.identity.id)
		person.queue_free()

func approach(goal: Vector3, ticks: int) -> void:
	for i in ticks:
		var offset: Vector3 = goal-scene.hero.global_position
		var local := offset.rotated(Vector3.UP,-scene.camera.yaw)
		scene.control.stick = -Vector2(local.x,local.z).normalized()
		await physics_frame
	scene.control.stick = Vector2.ZERO
