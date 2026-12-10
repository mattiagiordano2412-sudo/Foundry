extends SceneTree

const Scene := preload("res://lab/hood.tscn")
const Hud := preload("res://lab/hood_hud.gd")
const Set := preload("res://lab/hood_set.gd")
var failures := 0
var world: Node3D
var progress_tick := 0


func _initialize() -> void:
	run.call_deferred()


func expect(condition: bool, subject: String) -> void:
	print(("PASS " if condition else "FAIL ") + subject)
	failures += int(not condition)


func frames(count: int) -> void:
	for i in count:
		await physics_frame
		progress_tick += 1


func touch(point: Vector2, id: int, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = point
	event.pressed = pressed
	root.push_input(event,true)


func tap(action: StringName) -> void:
	touch(Hud.SPOTS[action],1,true)
	await frames(2)
	touch(Hud.SPOTS[action],1,false)
	await frames(2)


func walk(point: Vector2, settle := true, limit := 480) -> bool:
	touch(Hud.JOY,0,true)
	var reached := false
	for i in limit:
		await frames(1)
		var offset := point - Vector2(world.actor.position.x,world.actor.position.z)
		if offset.length() <= .15:
			reached = true
			break
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = Hud.JOY + offset.normalized()*43
		root.push_input(drag,true)
	touch(Hud.JOY,0,false)
	if settle:
		await frames(8)
	if not reached:
		print("Route stalled at ", world.actor.position, " going toward ", point)
	return reached


func way(points: Array[Vector2]) -> bool:
	for point in points:
		if not await walk(point):
			return false
	return true


func captions() -> void:
	for i in 2:
		for tick in 240:
			await frames(1)
			if world.ui.can_continue:
				break
		await frames(15)
		await tap(&"use")
	await frames(10)


func open_scene() -> void:
	world = Scene.instantiate()
	root.add_child(world)
	current_scene = world
	await frames(15)


func start_job() -> void:
	expect(world.job.phase() == "available" and world.ui.dialogue.is_empty(),"Arrival leaves the player free to move")
	var reached := await walk(Vector2(.90,5.2))
	expect(reached and world.ui.prompt.begins_with("Parla"),"Touch movement reaches the persistent workshop contact")
	await frames(25)
	expect(world.job.phase() == "available","Proximity alone does not accept the job")
	await tap(&"use")
	expect(world.job.phase() == "outbound" and world.ui.dialogue.size()==2,"Explicit touch accepts and displays the opening dialogue")
	await tap(&"use")
	expect(world.line_id == 0,"Early taps preserve the minimum reading time")
	await captions()


func climb() -> bool:
	return await way([Vector2(-2.87,-7.42),Vector2(-2.87,-15.0)])


func roof_route() -> bool:
	var start := progress_tick
	var climbed := await climb()
	expect(climbed and world.actor.position.y > 2.45,"Exterior steps are walkable with the joystick")
	if not climbed:
		return false
	await walk(Vector2(-2.32,-15.0))
	touch(Hud.SPOTS[&"jump"],1,true)
	var crossed := await walk(Vector2(.90,-15.0))
	touch(Hud.SPOTS[&"jump"],1,false)
	await frames(45)
	expect(crossed and world.actor.position.y > 2.60,"Manual jump crosses the roof gap")
	if not crossed:
		return false
	await walk(Vector2(.95,-15.64))
	await tap(&"hit")
	expect(not world.job.state().roof,"Fists leave the roof latch closed")
	await tap(&"claws")
	await tap(&"hit")
	expect(world.job.state().roof and not world.district.latch.visible,"Extended claws hit and clear the physical roof latch")
	if not world.job.state().roof:
		return false
	var reached := await way([Vector2(.96,-18.95),Vector2(2.44,-20.47)])
	expect(reached and world.actor.position.y < .10,"The player drops from the roof and reaches the bag on foot")
	print("ROOF_TICKS ",progress_tick-start)
	return reached


func side_route() -> bool:
	var start := progress_tick
	var reached := await way([Vector2(8.15,-7.42),Vector2(8.15,-22.10)])
	expect(reached and world.ui.prompt.begins_with("Apri"),"The alley reaches a forgiving side interaction")
	if not reached:
		return false
	await tap(&"use")
	expect(world.job.state().side and world.district.gate.collision_layer == 0,"Side interaction opens the physical gate")
	reached = await way([Vector2(5.88,-22.1),Vector2(4.50,-20.05),Vector2(2.44,-20.15)])
	expect(reached and world.actor.position.y < .10,"The ground route reaches the same bag")
	print("SIDE_TICKS ",progress_tick-start)
	return reached


func return_to_base() -> void:
	await tap(&"use")
	expect(world.job.phase() == "returning" and not world.district.bag.visible,"The bag is collected once and the objective points back to Duke")
	if world.job.phase() != "returning":
		return
	var before: Dictionary = world.job.state()
	await tap(&"use")
	expect(world.job.state() == before,"A second touch at the pickup cannot duplicate the bag")
	var route := await way([Vector2(5.75,-22.1),Vector2(8.15,-22.1),Vector2(8.15,-7.42),
		Vector2(.37,-7.42),Vector2(.37,4.90)])
	expect(route and world.ui.prompt.begins_with("Consegna"),"The player returns to Duke through the street")
	if route:
		await tap(&"use")
		expect(world.job.phase() == "complete" and world.ui.dialogue[0] == "Duke","Delivery closes the job and begins Duke’s two lines")
		if world.job.phase() == "complete":
			await captions()
			expect(world.ui.dialogue.is_empty() and not world.ui.target.is_finite(),"The MaxiCorp clue ends the scene without a new marker")
			await frames(70)


func run() -> void:
	var args := OS.get_cmdline_user_args()
	await open_scene()
	if "--done-check" in args:
		expect(world.job.phase() == "complete" and not world.district.bag.visible and
			world.ui.dialogue.is_empty() and not world.ui.target.is_finite(),
			"Closed mission remains closed after another process restart")
		finish()
		return
	if "--resume" in args:
		expect(world.job.phase() == "outbound" and world.job.state().checkpoint == "workshop" and
			world.actor.position.distance_to(Set.FRONT) < .22 and world.ui.dialogue.is_empty(),
			"A new process restores the street checkpoint, objective and free movement")
		expect(world.district.find_children("WorkshopContact","Node3D",false,false).size() == 1 and
			world.district.find_children("BaseLookout","Node3D",false,false).size() == 1,"Reload restores each character once")
		await way([Vector2(.35,-7.42)])
	else:
		await start_job()
		if "--save" in args:
			var front := await way([Vector2(.35,4.65),Vector2(.35,-10.9),Vector2(2.05,-11.22)])
			expect(front and world.job.state().checkpoint == "workshop","Visiting the locked shutter saves a durable checkpoint")
			finish()
			return
		await way([Vector2(.35,4.65),Vector2(.35,-7.42)])
	if "--miss" in args:
		var climbed := await climb()
		touch(Hud.SPOTS[&"jump"],1,true)
		var attempted := await walk(Vector2(-4.84,-15.0))
		touch(Hud.SPOTS[&"jump"],1,false)
		await frames(55)
		expect(climbed and attempted and world.actor.position.y < .11 and world.job.phase() == "outbound","A missed jump leaves a recoverable fall with the job active")
		var back := await way([Vector2(-4.84,-7.42),Vector2(.35,-7.42)])
		expect(back,"Player backtracks from the failed jump without teleporting")
	if "--side" in args or "--miss" in args:
		if await side_route():
			await return_to_base()
	else:
		await tap(&"focus")
		expect(world.ui.guidance, "Focus briefly marks the exterior stairs near the obstacle")
		if await roof_route():
			expect(not world.ui.guidance, "Focus guidance fades before collection")
			await return_to_base()
	finish()


func finish() -> void:
	world.queue_free()
	await process_frame
	print("Duke playthrough failures: ", failures)
	quit(1 if failures else 0)
