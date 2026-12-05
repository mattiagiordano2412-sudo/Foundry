extends "res://tests/civilian_defense_test.gd"

const Motion := preload("res://scripts/civilians/reaction_motion.gd")
const Finish := preload("res://scripts/graphics/production_finish.gd")

func run() -> void:
	await open_map("res://scenes/hood/pine_creek_hood.tscn")
	scene.spawner.clear()
	scene.civilians.scan_time = 150.0
	await clear_fixture()
	await rage_variants()
	await clear_fixture()
	await hard_landing()
	await clear_fixture()
	await sprint_nearby()
	await clear_fixture()
	await greet()
	await clear_fixture()
	await strike_wall()
	verify_counter_clips()
	unload_current_scene()
	await frames(6)
	quit(1 if failures else 0)

func rage_variants() -> void:
	var first := resident(1,OPEN_SPOT)
	var second := resident(2,OPEN_SPOT+Vector3(1.6,0,-.8))
	var third := resident(6,OPEN_SPOT+Vector3(-1.8,0,.4))
	var quiet := resident(0,OPEN_SPOT+Vector3(2.4,0,1.4))
	var panel := barrier(OPEN_SPOT+Vector3(1.95,1.2,1.55),Vector3(.32,2.4,2.0))
	scene.hero.reset_at(OPEN_SPOT+Vector3(0,.035,3.8))
	await frames(21)
	scene.control.push(&"rage")
	await frames(67)
	var variants := {}
	for person: Pedestrian in [first,second,third]:
		if noticed(person,&"rage",&"flee",true):
			variants[person.reaction_motion] = true
		var material := person.appearance.body.get_surface_override_material(0) as ShaderMaterial
		expect(material.get_shader_parameter("skin")==Finish.PORCELAIN,"civilian uses the protagonist's porcelain material tone")
	expect(variants.size()==3,"three visible civilians run from the same Rage cue in different poses")
	expect(not events.any(func(e): return e[0]==quiet.identity.id and e[1]==&"rage"),"Rage is not seen from behind cover")
	scene.abilities.reset()
	panel.queue_free()

func hard_landing() -> void:
	var pedestrian := resident(0,OPEN_SPOT)
	scene.hero.reset_at(OPEN_SPOT+Vector3(0,4.0,2.3))
	await frames(127)
	expect(noticed(pedestrian,&"hard_landing",&"duck",true),"a real hard landing makes a nearby pedestrian duck")

func sprint_nearby() -> void:
	var point := Vector3(3.1,.044,-16.0)
	var pedestrian := resident(3,point)
	scene.hero.reset_at(point+Vector3.FORWARD*9.5)
	await frames(16)
	scene.control.touch_running = true
	for i in 124:
		move_toward_point(point)
		await physics_frame
		if events.any(func(e): return e[0]==pedestrian.identity.id and e[1]==&"rush"):
			break
	scene.control.touch_running = false
	scene.control.stick = Vector2.ZERO
	expect(noticed(pedestrian,&"rush",&"yield",true),"sprint toward a civilian produces an evasive step")

func greet() -> void:
	var pedestrian := resident(1,OPEN_SPOT)
	scene.hero.reset_at(OPEN_SPOT+Vector3(0,.035,2.4))
	scene.hero.rotation.y = PI
	await frames(125)
	expect(noticed(pedestrian,&"friendly",&"greet",true),"a relaxed civilian can greet a stationary player")

func strike_wall() -> void:
	var pedestrian := resident(1,OPEN_SPOT+Vector3(-2.0,0,.10))
	var panel := barrier(OPEN_SPOT+Vector3(0,.85,.58),Vector3(1.7,2.4,.15))
	scene.hero.reset_at(OPEN_SPOT+Vector3(0,.035,0))
	await frames(19)
	scene.control.push(&"attack")
	await frames(78)
	expect(noticed(pedestrian,&"prop_impact",&"cover_ears",true),"a real blow against a surface produces a noise reaction")
	panel.queue_free()

func verify_counter_clips() -> void:
	var pedestrian := resident(3,OPEN_SPOT)
	var choices := {}
	for turn in 3:
		pedestrian.counter.start(pedestrian.appearance.skeleton,turn)
		choices[pedestrian.counter.clip] = pedestrian.counter.hand
		pedestrian.counter.cancel()
	expect(choices.size()==3 and choices.values().min()!=choices.values().max(),"counterattacks choose three authored clips with both hands")
