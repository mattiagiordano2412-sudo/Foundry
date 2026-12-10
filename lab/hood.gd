extends Node3D

const HoodSet := preload("res://lab/hood_set.gd")
const Overlay := preload("res://lab/hood_hud.gd")
const SAVE := "user://duke_workshop.json"
const TALK_RADIUS := 2.45
const SPEED := 4.0

var job := DukeMission.new()
var district := HoodSet.new()
var ui := Overlay.new()
var actor := CharacterBody3D.new()
var avatar: Node3D
var camera := Camera3D.new()
var blades: Array[Node3D] = []
var guide: Array[Node3D] = []
var facing := Vector3.FORWARD
var elapsed := 0.0
var blade_swing := 0.0
var focus_time := 0.0
var notice_time := 0.0
var shutter_opening := .52
var dialogue: Array = []
var line_id := 0
var line_time := 0.0


func _ready() -> void:
	add_child(district)
	district.assemble()
	add_child(ui)
	ui.setup()
	add_child(actor)
	actor.name = "Protagonist"
	actor.collision_layer = 2
	actor.collision_mask = 1
	actor.floor_snap_length = .30
	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = 1.68
	shape.radius = .29
	capsule.shape = shape
	capsule.position.y = .84
	actor.add_child(capsule)
	avatar = district.figure(Vector3.ZERO,Color("#b7c8bd"),Color("#e2e0d1"))
	avatar.reparent(actor,false)
	for side in [-1,1]:
		var arm := avatar.get_node("ArmL" if side < 0 else "ArmR")
		for i in 2:
			var blade := district.box(Vector3((i-.5)*.49,-1.23,.57),Vector3(.17,.95,.18),Color("#cad8dc"),false,arm)
			blade.hide()
			blades.append(blade)
	add_child(camera)
	camera.fov = 58
	camera.current = true
	job.bind(read_save(),write_save)
	job.changed.connect(sync_state)
	job.save_failed.connect(failed_save)
	# The lab represents a profile immediately after Duke's welcome.
	job.handoff(&"duke",true,true,true,true)
	var places := {"base": HoodSet.BASE_SPAWN,"workshop": HoodSet.FRONT,
		"roof": HoodSet.ROOF,"yard": HoodSet.YARD,"side": HoodSet.SIDE}
	actor.position = places.get(job.state().checkpoint,HoodSet.BASE_SPAWN)
	avatar.rotation.y = PI
	for point in [Vector3(-2.87,.04,-7.2),Vector3(-2.87,.065,-7.75),Vector3(-2.87,.095,-8.25)]:
		var bead := district.box(point,Vector3(.11,.035,.28),Color("#98dac4"),false)
		bead.hide()
		guide.append(bead)
	sync_state()
	update_camera(1.0)


func _physics_process(delta: float) -> void:
	elapsed += delta
	blade_swing = maxf(0,blade_swing-delta)
	focus_time = maxf(0,focus_time-delta)
	notice_time = maxf(0,notice_time-delta)
	var movement := ui.move()
	var heading := Vector3(movement.x,0,movement.y)
	actor.velocity.x = heading.x * SPEED
	actor.velocity.z = heading.z * SPEED
	actor.velocity.y -= 16.0 * delta
	if ui.take(&"jump") and actor.is_on_floor():
		actor.velocity.y = 5.65
	actor.move_and_slide()
	if heading.length_squared() > .025:
		facing = heading.normalized()
		avatar.rotation.y = lerp_angle(avatar.rotation.y,atan2(facing.x,facing.z),minf(delta*19.,1.0))
	animate(heading.length())
	if ui.take(&"claws"):
		ui.claws = not ui.claws
		for blade in blades:
			blade.visible = ui.claws
	if ui.take(&"hit"):
		blade_swing = .26
		if ui.claws and can_cut():
			job.cut_roof_latch(true)
	if ui.take(&"focus"):
		focus_time = 3.2 if job.phase() == "outbound" and near(HoodSet.FRONT,10.0) and not job.state().roof else 0.0
	ui.guidance = focus_time > 0.0 and job.phase() == "outbound" and not job.state().roof and not job.state().side
	for bead in guide:
		bead.visible = ui.guidance
	if job.phase() == "outbound" and near(HoodSet.FRONT,3.8):
		job.reach_workshop()
	shutter_opening = move_toward(shutter_opening,0.0 if job.state().checkpoint != "base" or job.phase() == "complete" else .52,delta*.59)
	district.shutter.position.y = shutter_opening
	update_interaction(delta)
	update_camera(delta)
	ui.position_hint = actor.position
	if notice_time <= 0.0:
		ui.notice = ""
	ui.refresh()


func animate(speed: float) -> void:
	var stride := sin(elapsed*13.0) * minf(speed,.82)
	avatar.get_node("LegL").rotation.x = stride*.47
	avatar.get_node("LegR").rotation.x = -stride*.47
	avatar.get_node("ArmL").rotation.x = -stride*.43
	avatar.get_node("ArmR").rotation.x = stride*.43 - sin(PI*blade_swing/.26)*1.5
	district.fitter.get_node("ArmR").rotation.x = -.72+sin(elapsed*6.2)*.24
	district.fitter.get_node("ArmL").rotation.x = -.29


func update_interaction(delta: float) -> void:
	var pressed := ui.take(&"use")
	if not dialogue.is_empty():
		line_time += delta
		ui.can_continue = line_time >= maxf(1.65,String(dialogue[line_id][1]).length()/32.0)
		if pressed and ui.can_continue:
			line_id += 1
			line_time = 0.0
			if line_id >= dialogue.size():
				dialogue = []
				ui.dialogue = []
			else:
				ui.dialogue = dialogue[line_id]
		ui.prompt = ""
		return
	ui.can_continue = false
	ui.prompt = ""
	var at_base := near(HoodSet.CONTACT,TALK_RADIUS)
	match job.phase():
		"available":
			if at_base:
				ui.prompt = "Parla al banco da lavoro"
				if pressed and job.accept(true):
					speak(DukeDialogue.BRIEF)
		"outbound":
			var data := job.state()
			if (data.roof or data.side) and near(HoodSet.BAG,2.1) and actor.position.y < .8:
				ui.prompt = "Prendi la borsa"
				if pressed:
					job.recover_bag(true)
			elif not data.side and near(HoodSet.SIDE,1.75) and actor.position.y < .8:
				ui.prompt = "Apri l’ingresso di servizio"
				if pressed:
					job.open_side_gate(true)
			elif not data.roof and near(HoodSet.LATCH,2.5):
				ui.notice = "Taglia il fermo con gli artigli"
				notice_time = .30
			elif near(HoodSet.FRONT,2.5):
				ui.notice = "Serranda chiusa. Cerca la scala o gira sul retro."
				notice_time = .27
		"returning":
			if at_base:
				ui.prompt = "Consegna la borsa"
				if pressed and job.deliver(true):
					speak(DukeDialogue.RETURN)


func speak(lines: Array) -> void:
	dialogue = lines
	line_id = 0
	line_time = 0.0
	ui.can_continue = false
	ui.dialogue = lines[0]


func can_cut() -> bool:
	var reach := HoodSet.LATCH - actor.position
	var flat := Vector3(reach.x,0,reach.z)
	if not near(HoodSet.LATCH,1.9) or actor.position.y < 2.50 or facing.dot(flat.normalized()) < .25:
		return false
	var ray := PhysicsRayQueryParameters3D.create(actor.position+Vector3.UP*.43,
		HoodSet.LATCH+Vector3(0,.27,-.28),1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.get("collider") == district.latch


func near(point: Vector3, distance: float) -> bool:
	return actor.position.distance_squared_to(point) <= distance*distance


func sync_state() -> void:
	var data := job.state()
	district.latch.visible = not data.roof
	district.latch.collision_layer = 0 if data.roof else 1
	district.gate.visible = not data.side
	district.gate.collision_layer = 0 if data.side else 1
	district.bag.visible = data.phase in ["available","outbound"]
	district.bag_label.visible = data.phase == "outbound" and (data.roof or data.side)
	match job.phase():
		"available":
			ui.title = "Base di Duke"
			ui.objective = "Parla al banco quando sei pronto"
			ui.target = Vector3.INF
		"outbound":
			ui.title = "La borsa dell’officina"
			ui.objective = "Recupera la borsa nel cortile"
			ui.target = HoodSet.BAG if data.roof or data.side else HoodSet.FRONT
		"returning":
			ui.title = "La borsa dell’officina"
			ui.objective = "Riporta la borsa alla base di Duke"
			ui.target = HoodSet.CONTACT
		"complete":
			ui.title = "Incarico concluso"
			ui.objective = "Duke esamina la ricevuta MaxiCorp"
			ui.target = Vector3.INF


func update_camera(delta: float) -> void:
	var subject := actor.position+Vector3.UP*1.05
	var ideal := subject+Vector3(4.35,5.92,7.7)
	var query := PhysicsRayQueryParameters3D.create(subject,ideal,1)
	var obstruction := get_world_3d().direct_space_state.intersect_ray(query)
	if not obstruction.is_empty():
		ideal = Vector3(obstruction.position).move_toward(subject,.22)
	if delta >= 1.0 or not obstruction.is_empty():
		camera.position = ideal
	else:
		camera.position = camera.position.lerp(ideal,minf(delta*11.,1.0))
	camera.look_at(subject + Vector3(0,-.22,-.44))


func read_save() -> Variant:
	if not FileAccess.file_exists(SAVE):
		return null
	var file := FileAccess.open(SAVE,FileAccess.READ)
	if file == null:
		return {}
	var decoded: Variant = JSON.parse_string(file.get_as_text())
	return decoded if decoded is Dictionary else {}


func write_save(data: Dictionary) -> bool:
	var temp := SAVE + ".tmp"
	var stream := FileAccess.open(temp, FileAccess.WRITE)
	if stream == null:
		return false
	stream.store_string(JSON.stringify(data))
	stream.flush()
	var error := stream.get_error()
	stream.close()
	return error == OK and DirAccess.rename_absolute(temp,SAVE) == OK


func failed_save() -> void:
	ui.notice = "Salvataggio non riuscito. Riprova."
	notice_time = 4.0
