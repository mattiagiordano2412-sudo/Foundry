extends "res://tests/civilian_threats_test.gd"

const OPEN_SPOT := Vector3(13.55,.045,-13.35)

func run() -> void:
	await open_map("res://scenes/hood/pine_creek_hood.tscn")
	scene.spawner.clear()
	scene.civilians.scan_time = 150.0
	await clear_fixture()
	await counter_in_play()
	await clear_fixture()
	await warning_and_escalation()
	await clear_fixture()
	await call_for_help()
	await clear_fixture()
	await stop_at_cover()
	await clear_fixture()
	await threatened_defender_retreats()
	unload_current_scene()
	await frames(6)
	quit(1 if failures else 0)

func resident(index: int, spot: Vector3) -> Pedestrian:
	var person := place(index,spot,spot+Vector3.BACK*4.0)
	person.world = scene.intelligence
	return person

func punch_at(person: Pedestrian, action := &"attack") -> void:
	scene.hero.reset_at(person.global_position+Vector3(0,.026,-.79))
	scene.hero.rotation.y = 0.0
	await frames(13)
	scene.control.push(action)
	await frames(38)

func counter_in_play() -> void:
	var defender := resident(3,OPEN_SPOT)
	await frames(12)
	await punch_at(defender)
	expect(defender.health<76.0 and noticed(defender,&"struck",&"confront",true),
		"a direct strike provokes a bold resident into self-defense")
	await frames(90)
	expect(noticed(defender,&"struck",&"counter",true),"defender makes a visible counterattack")
	expect(scene.hero.health<100.0,"the counterattack makes physical contact and damages the hero")

func warning_and_escalation() -> void:
	var wary := resident(4,OPEN_SPOT)
	await frames(12)
	await punch_at(wary)
	expect(noticed(wary,&"warn",&"warn",true) and wary.counter_attempts==0,"a measured resident starts with a warning")
	await punch_at(wary)
	expect(noticed(wary,&"struck",&"confront",true),"a second blow can turn a warning into self-defense")

func call_for_help() -> void:
	var caller := resident(1,OPEN_SPOT)
	var listener := resident(4,OPEN_SPOT+Vector3(-6.3,0,.2))
	var panel := barrier(OPEN_SPOT+Vector3(-3.1,1.15,0),Vector3(.28,2.3,2.2))
	await frames(12)
	await punch_at(caller)
	await frames(70)
	expect(noticed(caller,&"struck",&"call_help",true),"a frightened resident calls for help")
	expect(events.any(func(e): return e[0]==listener.identity.id and e[1]==&"alarm"),
		"the call alerts a nearby resident without making that resident hostile")
	expect(not events.any(func(e): return e[0]==listener.identity.id and e[2] in [&"confront",&"counter"]),
		"a bystander never attacks because of the call alone")
	panel.queue_free()

func stop_at_cover() -> void:
	var defender := resident(3,OPEN_SPOT)
	await frames(12)
	await punch_at(defender)
	var panel := barrier(OPEN_SPOT+Vector3(0,1.1,-.72),Vector3(3.2,2.2,.22))
	scene.hero.reset_at(OPEN_SPOT+Vector3(0,.024,-2.64))
	await frames(152)
	expect(scene.hero.health==100.0,"the counterattack never connects behind cover")
	expect(defender.reaction!=&"confront" and not defender.counter.active(),"the defender gives up after losing sight")
	panel.queue_free()

func threatened_defender_retreats() -> void:
	var defender := resident(3,OPEN_SPOT)
	await frames(12)
	await punch_at(defender)
	scene.control.push(&"claws")
	await frames(135)
	expect(noticed(defender,&"retreat",&"flee",true) and not defender.counter.active(),
		"an armed opponent makes the defender give ground")
