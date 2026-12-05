extends "res://tests/civilian_population_test.gd"

const FORECOURT := Vector3(12.2,.045,-14.5)

func run() -> void:
	await open_map("res://scenes/hood/pine_creek_hood.tscn")
	scene.spawner.clear()
	scene.civilians.scan_time = 150.0
	await clear_fixture()
	await claws_and_cover()
	await clear_fixture()
	await follow_on_foot()
	await clear_fixture()
	await missed_swing()
	await clear_fixture()
	await witnessed_defeat()
	await clear_fixture()
	await approaching_car()
	await clear_fixture()
	await traffic_contact()
	unload_current_scene()
	await frames(6)
	quit(1 if failures else 0)

func clear_fixture() -> void:
	for ped: Pedestrian in scene.civilians.active.values():
		ped.queue_free()
	scene.civilians.active.clear()
	scene.hero.reset_at(scene.home)
	scene.control.stick = Vector2.ZERO
	events.clear()
	await frames(5)

func place(index: int, start: Vector3, finish: Vector3, delay := 30.0) -> Pedestrian:
	var person := Pedestrian.new()
	var profile: Dictionary = Catalog.people_at(19)[index]
	var route := PackedVector3Array([start,start.lerp(finish,.52),finish])
	person.setup(profile,route,{"position":start,"wait":delay})
	scene.civilians.add_child(person)
	scene.civilians.active[profile.id] = person
	person.reacted.connect(func(id,kind,response,direct): events.append([id,kind,response,direct]))
	return person

func barrier(center: Vector3, span: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = span
	collider.shape = shape
	wall.add_child(collider)
	wall.position = center
	scene.civilians.add_child(wall)
	return wall

func noticed(person: Pedestrian, kind: StringName, response: StringName, sight: bool) -> bool:
	return events.has([person.identity.id,kind,response,sight])

func move_toward_point(goal: Vector3, strength := 1.0) -> void:
	var local: Vector3 = (goal-scene.hero.global_position).rotated(Vector3.UP,-scene.camera.yaw)
	scene.control.stick = -Vector2(local.x,local.z).normalized()*strength

func claws_and_cover() -> void:
	var exposed := place(1,FORECOURT,FORECOURT+Vector3.BACK*4.0)
	var other := FORECOURT+Vector3(2.4,0,0)
	var hidden := place(3,other,other+Vector3.BACK*4.0)
	var panel := barrier(other+Vector3(.32,1.18,1.45),Vector3(2.45,2.4,.28))
	scene.hero.reset_at(FORECOURT+Vector3(0,.02,3.8))
	await frames(20)
	scene.control.push(&"claws")
	await frames(65)
	expect(noticed(exposed,&"claws",&"flee",true),"visible claws make the civilian flee")
	expect(not events.any(func(e): return e[0]==hidden.identity.id and e[1]==&"claws"),
		"civilian behind a wall cannot see the claws")
	scene.control.push(&"claws")
	await frames(60)
	panel.queue_free()

func follow_on_foot() -> void:
	var start := Vector3(3.1,.044,-17.8)
	var resident := place(2,start,start+Vector3.BACK*25.0,0.0)
	scene.hero.reset_at(start+Vector3.FORWARD*2.9)
	await frames(12)
	for i in 265:
		var goal := resident.global_position+Vector3.FORWARD*2.8
		var distance := Pedestrian.flat(goal-scene.hero.global_position).length()
		if distance>.18:
			move_toward_point(goal,clampf(distance*1.35,.33,1.0))
		else:
			scene.control.stick = Vector2.ZERO
		await physics_frame
		if noticed(resident,&"pursued",&"flee",true):
			break
	scene.control.stick = Vector2.ZERO
	expect(noticed(resident,&"following",&"glance",true),"sustained following first causes a glance")
	expect(noticed(resident,&"pursued",&"flee",true),"continued following makes the civilian try to lose the player")
	scene.hero.reset_at(scene.home)
	await frames(575)
	expect(resident.reaction==&"" and resident.follow_time<.5,"civilian drops the pursuit after getting away")

func missed_swing() -> void:
	var witness := place(1,FORECOURT,FORECOURT+Vector3.BACK*4.0)
	scene.hero.reset_at(FORECOURT+Vector3(0,.024,2.7))
	scene.hero.rotation.y = PI
	await frames(16)
	scene.control.push(&"heavy")
	await frames(82)
	expect(noticed(witness,&"swing",&"flee",true) and witness.health==76.0,
		"a threatening swing is visible even if it misses")

func witnessed_defeat() -> void:
	var victim := place(2,FORECOURT,FORECOURT+Vector3.BACK*4.0)
	var witness_point := FORECOURT+Vector3(-3.4,0,1.0)
	var witness := place(1,witness_point,witness_point+Vector3.BACK*5.0)
	var hesitant_point := FORECOURT+Vector3(-1.6,0,2.8)
	var hesitant := place(0,hesitant_point,hesitant_point+Vector3.BACK*4.4)
	var hidden_point := FORECOURT+Vector3(2.45,0,1.5)
	var hidden := place(3,hidden_point,hidden_point+Vector3.BACK*3.0)
	var panel := barrier(FORECOURT+Vector3(1.45,1.2,.9),Vector3(.22,2.4,2.2))
	scene.hero.reset_at(FORECOURT+Vector3(0,.024,-.88))
	scene.hero.rotation.y = 0.0
	victim.health = 7.0
	await frames(14)
	scene.control.push(&"heavy")
	await frames(92)
	expect(victim.health<=0.0 and victim.fall_time>.1,"normal attack input hits the civilian and triggers a collapse")
	expect(noticed(witness,&"fatal",&"flee",true),"eyewitness flees a fatal hit")
	expect(noticed(hidden,&"fatal",&"listen",false),"occluded civilian hears the event without identifying it")
	expect(victim.remember().defeated and victim.collision_layer==0,"defeated resident is retired from streaming and movement collision")
	await frames(130)
	expect(noticed(hesitant,&"fatal",&"freeze",true) and noticed(hesitant,&"fatal",&"flee",true),
		"a hesitant witness hesitates briefly before escaping")
	panel.queue_free()

func approaching_car() -> void:
	var defender := place(3,FORECOURT,FORECOURT+Vector3.BACK*4.0)
	var car: SandboxVehicle = scene.fleet.cars[0]
	car.park_at(FORECOURT+Vector3(0,.14,9.3),PI)
	scene.fleet.enter(car)
	await frames(18)
	scene.control.stick = Vector2(0,-1)
	await frames(116)
	scene.control.stick = Vector2.ZERO
	expect(noticed(defender,&"incoming_car",&"dive",true),"predicted overlap triggers an immediate lateral dodge")
	expect(absf(defender.global_position.x-FORECOURT.x)>1.05 and defender.health==76.0,
		"the dodge clears the vehicle path without a hit")
	scene.fleet.leave_to(scene.home)

func traffic_contact() -> void:
	var trapped := place(2,FORECOURT,FORECOURT+Vector3.BACK*4.0)
	var left := barrier(FORECOURT+Vector3(-1.32,.75,0),Vector3(.22,1.5,6.0))
	var right := barrier(FORECOURT+Vector3(1.32,.75,0),Vector3(.22,1.5,6.0))
	var car: SandboxVehicle = scene.fleet.cars[0]
	trapped.health = 18.0
	car.park_at(FORECOURT+Vector3(0,.14,8.9),PI)
	scene.fleet.enter(car)
	await frames(18)
	scene.control.stick = Vector2(0,-1)
	await frames(122)
	scene.control.stick = Vector2.ZERO
	expect(trapped.health<=0.0,"actual vehicle contact affects a civilian with no clear escape")
	scene.fleet.leave_to(scene.home)
	left.queue_free()
	right.queue_free()
