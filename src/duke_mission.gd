extends Node3D

# Keep the released save values for the first four stages.
enum Step { OFFER, WORKSHOP, RETURN, COMPLETE, JAMMED, OPEN, COVER, TRUST, RESEARCH, REPORT }

const Progress = preload("res://scripts/story/prologue_progress.gd")
const SAVE_PATH := "user://duke_first_job.cfg"
const WORKSHOP_CENTER := Vector3(38.91, 4.601, 118.7)
const BAG_POSITION := Vector3(35.0, 1.426, 113.0)
const SOUTH_FOOT := Vector3(32, 1.60, 135)
const SOUTH_ROOF := Vector3(32, 7.94, 123.0)
const NORTH_ROOF := Vector3(32, 7.79, 116.3)
const NORTH_FOOT := Vector3(32, 1.43, 107.4)
const TITLE := "I nomi del quartiere"
const RELEASE_POSITION := Vector3(32.4, 1.426, 111.3)
const COVER_POSITION := Vector3(33.05, 3.184, 169.55)
const LOCKER_POSITION := Vector3(34.15, 3.184, 168.65)
const WORKSHOP_SAFE := Vector3(34.0, 1.395, 111.7)
const ELI_INSIDE := Vector3(34.86, 3.184, 170.8)
const ELI_DOOR := Vector3(34.05, 3.184, 172.0)
const DUKE_ACTOR_ID := 14301
const DUKE_ACTOR_POSITION := Vector3(31.92, 3.184, 171.15)
const DUKE_ACTOR_COAT := Color8(101, 67, 52)
const DUKE_ACTOR_HAIR := 9

var world: Node3D
var chapter: Node3D
var workshop: MeshInstance3D
var step := Step.OFFER
var active := false
var bag: Node3D
var shown_action := ""
var brief := PackedStringArray()
var dialogue: Array[String] = []
var dialogue_wait := 0.0
var checkpoint := Vector3.INF
var checkpoint_yaw := INF
var mission_pin: Node3D
var fallback_pin: Node3D
var fallback_label := ""
var goal_label := ""
var eli: Node3D
var shutter: Node3D
var release_handle: Node3D
var locker: Node3D
var shutter_noise: AudioStreamPlayer3D
var scene_camera: Camera3D
var previous_camera: Camera3D
var owns_controls := false
var caption_started := false
var delayed_objective := false
var checkpoint_before_scene := -1
var shutter_collision: CollisionShape3D
var scene_name: StringName
var scene_age := 0.0
var jeep: Node3D
var officer: Node3D
var patrol_clock := -1.0
const JEEP_START := Vector3(22.5, 2.4, 179.1)
const JEEP_STOP := Vector3(31.3, 2.4, 179.1)
const JEEP_EXIT := Vector3(47.0, 1.4, 179.1)
const OFFICER_START := Vector3(31.25, 2.48, 177.95)
const OFFICER_STOP := Vector3(32.4, 2.68, 175.5)
const DUKE_THRESHOLD := Vector3(32.72, 3.08, 173.62)

func install(island: Node3D) -> void:
	world = island
	chapter = world.chapter
	process_physics_priority = world.process_physics_priority - 1
	process_priority = world.process_priority + 10
	var presentation := LatePresentation.new()
	presentation.driver = self
	presentation.process_physics_priority = world.process_physics_priority + 1
	add_child(presentation)

func _physics_process(delta: float) -> void:
	if not active:
		if not can_start():
			return
		workshop = world.stage.find_child("07_workshop_block", true, false)
		if not is_instance_valid(workshop) or workshop.global_position.distance_to(WORKSHOP_CENTER) > 0.05:
			push_error("La geometria dell’officina non corrisponde alla build 164.")
			set_physics_process(false)
			return
		restore_contact()
		step = read_step()
		active = true
		restore_checkpoint()
		if step != Step.COMPLETE:
			install_access()
			bag = build_bag()
			add_child(bag)
			bag.global_position = BAG_POSITION
			install_workshop_props()
			install_eli()
		refresh_objective()
	if world.paused or world.admin:
		return
	update_workshop_props(delta)
	tick_dialogue(delta)
	if not can_present() or delayed_objective:
		return
	if not is_instance_valid(chapter.base_actor):
		restore_contact()
		refresh_objective()
	if step != Step.COMPLETE and not is_instance_valid(eli):
		install_eli()
	if step == Step.WORKSHOP and world.hero.is_on_floor() and not world.hud.is_driving and world.hero.global_position.distance_to(BAG_POSITION) < 4.1:
		jam_shutter()
		return
	if step == Step.COMPLETE:
		return
	var prompt := action_at_player()
	if prompt != shown_action:
		refresh_objective()
	if prompt.is_empty() or dialogue_wait > 0.0:
		return
	if world.control.take(&"mission"):
		advance()

func _process(_delta: float) -> void:
	sync_presentation()

# The packed world's normal job sets the objective in its physics callback.
# Apply the Duke target after that callback, without writing the chapter's pin.
class LatePresentation extends Node:
	var driver: Node
	func _physics_process(_delta: float) -> void:
		driver.sync_presentation()

func can_present() -> bool:
	if not active or not is_instance_valid(world) or world.paused or world.admin or world.wave_state != 0:
		return false
	if world.control.blocked or world.hero.health <= 0.0:
		return false
	if is_instance_valid(world.shop_robbery) and world.shop_robbery.is_engaged():
		return false
	# A live timed job keeps its own prompts and navigation.
	if is_instance_valid(world.heist) and world.heist.phase in [1, 2]:
		return false
	return true

func sync_presentation() -> void:
	if not active or not is_instance_valid(world) or not is_instance_valid(world.minimap):
		return
	var map: Node = world.minimap
	var owns_gps := can_present() and not delayed_objective and step in [Step.WORKSHOP, Step.JAMMED, Step.OPEN, Step.RETURN, Step.COVER, Step.RESEARCH]
	if owns_gps and is_instance_valid(mission_pin):
		if map.objective != mission_pin:
			fallback_pin = map.objective
			fallback_label = map.objective_label
			map.objective = mission_pin
		map.objective_label = goal_label
	elif is_instance_valid(mission_pin) and map.objective == mission_pin:
		map.objective = fallback_pin if is_instance_valid(fallback_pin) else null
		map.objective_label = fallback_label
	if can_present() and not delayed_objective and (owns_gps or (step in [Step.OFFER, Step.TRUST, Step.REPORT] and not shown_action.is_empty())):
		if world.hud.mission_brief != brief:
			world.hud.set_mission_brief(brief)

func _input(event: InputEvent) -> void:
	if not can_present() or step == Step.COMPLETE or delayed_objective or dialogue_wait > 0.0:
		return
	if event is InputEventScreenTouch and event.pressed and not action_at_player().is_empty():
		var hud: Control = world.hud
		var point: Vector2 = hud.get_global_transform_with_canvas().affine_inverse() * event.position
		if hud.mission_button().has_point(point):
			get_viewport().set_input_as_handled()
			world.control.push(&"mission")

func can_start() -> bool:
	return is_instance_valid(chapter) and not world.scene_initializing and chapter.phase == Progress.Chapter.COMPLETE \
		and chapter.faction == &"duke" and Progress.read_chapter().faction == &"duke" \
		and chapter.caption_time <= 0.01 and chapter.offer_step < 0 and not world.control.blocked

func restore_contact() -> void:
	if not is_instance_valid(chapter.base_actor):
		# The packed campaign restores chapter state without recreating the welcome actor.
		chapter.base_actor = chapter.person(DUKE_ACTOR_POSITION, DUKE_ACTOR_ID, DUKE_ACTOR_COAT, DUKE_ACTOR_HAIR)
		chapter.base_actor.rotation.y = 0.44

func contact() -> Vector3:
	if is_instance_valid(chapter.base_actor):
		return chapter.base_actor.global_position
	return chapter.bases.get(&"duke", Vector3(33, 3.184, 171.4))

func action_at_player() -> String:
	if world.hud.is_driving or not world.hero.is_on_floor():
		return ""
	var target := contact()
	var label := ""
	var radius := 2.45
	match step:
		Step.OFFER: label = "Parla"
		Step.JAMMED:
			target = RELEASE_POSITION
			label = "Alza il fermo"
			radius = 1.5
		Step.OPEN:
			target = BAG_POSITION
			label = "Prendi"
			radius = 1.7
		Step.RETURN: label = "Consegna"
		Step.COVER:
			target = COVER_POSITION
			label = "Al riparo"
			radius = 1.05
		Step.TRUST: label = "Mostra la foto"
		Step.RESEARCH:
			target = LOCKER_POSITION
			label = "Riponi il registro"
			radius = 1.35
		Step.REPORT: label = "Parla"
	var offset: Vector3 = world.hero.global_position - target
	if Vector2(offset.x, offset.z).length() > radius or absf(offset.y) > 1.2:
		return ""
	return label

func refresh_objective() -> void:
	shown_action = action_at_player()
	if is_instance_valid(bag):
		bag.visible = step in [Step.WORKSHOP, Step.JAMMED, Step.OPEN]
	match step:
		Step.OFFER: set_goal("Base di Duke", "Parla con Duke quando sei pronto.", contact())
		Step.WORKSHOP: set_goal(TITLE, "Raggiungi il cortile dietro l’officina. Il tetto e la strada portano allo stesso posto.", BAG_POSITION)
		Step.JAMMED: set_goal(TITLE, "La saracinesca si è bloccata. Apri il fermo manuale sulla colonna gialla.", RELEASE_POSITION)
		Step.OPEN: set_goal(TITLE, "Recupera la borsa sotto la saracinesca.", BAG_POSITION)
		Step.RETURN: set_goal(TITLE, "Riporta il registro a Duke.", contact())
		Step.COVER: set_goal(TITLE, "Mettiti al riparo oltre la porta.", COVER_POSITION)
		Step.TRUST: set_goal(TITLE, "Mostra la foto a Duke quando sei pronto.", contact())
		Step.RESEARCH: set_goal(TITLE, "Riponi il registro nell’armadietto mentre Eli fa una telefonata.", LOCKER_POSITION)
		Step.REPORT: set_goal(TITLE, "Ascolta quello che ha scoperto Eli.", contact())
		Step.COMPLETE:
			brief.clear()
			sync_presentation()

func set_goal(title: String, description: String, target: Vector3) -> void:
	brief = PackedStringArray([title, description, shown_action])
	goal_label = title
	if not is_instance_valid(mission_pin):
		mission_pin = Node3D.new()
		mission_pin.name = "DukeMissionObjective"
		add_child(mission_pin)
	mission_pin.global_position = target
	sync_presentation()

func advance() -> void:
	match step:
		Step.OFFER:
			if transition(Step.WORKSHOP, true):
				start_scene(&"briefing", [
					"Duke|All’officina c’è la mia borsa. Dentro c’è il registro delle riparazioni pagate per chi vive qui.",
					"Eli|Nomi, indirizzi, perfino chi deve due euro. La Task Force è qui da stamattina.",
					"Duke|Se lo trovano, sanno a quali porte bussare. Prendi la borsa dal cortile dietro l’officina.",
					"Eli|La rampa sale al tetto. Se ti perdi, dal lato della strada ci arrivi con due scarpe."
				], base_focus())
		Step.JAMMED:
			if transition(Step.OPEN):
				play_shutter_sound(false)
		Step.OPEN:
			transition(Step.RETURN)
		Step.RETURN:
			if transition(Step.COVER, true):
				start_scene(&"arrivo", [
					"Eli|Duke. La Jeep nera è tornata.",
					"Duke|Dentro. Lascia parlare me."
				], base_focus())
		Step.COVER:
			if transition(Step.TRUST, true):
				start_cover_scene()
		Step.TRUST:
			if transition(Step.RESEARCH, true):
				start_scene(&"foto", [
					"Duke|Fammi vedere… Eli, senti chi lavora con lei. In privato.",
					"Eli|Ci penso io. Metti il registro nell’armadietto, per favore."
				], base_focus(), true)
		Step.RESEARCH:
			if transition(Step.REPORT, true):
				start_scene(&"telefonata", [
					"Eli|Pronto? Cerco Joanne. … Ah. Da quando?"
				], Vector3.INF)
		Step.REPORT:
			if transition(Step.COMPLETE, true):
				start_scene(&"notizie", [
					"Eli|Joanne è in vacanza. Al lavoro dicono che non sanno quando torna.",
					"Duke|Se richiama, lo saprai. Finché ti serve un posto dove stare, la porta è aperta."
				], base_focus())

func transition(next: int, defer_goal := false) -> bool:
	if defer_goal and next != Step.JAMMED:
		checkpoint_before_scene = step
	elif not save_step(next):
		chapter.line("Il salvataggio non è riuscito. Riprova.", "", 3.5, false)
		return false
	step = next
	delayed_objective = defer_goal
	if not defer_goal:
		refresh_objective()
	return true

func jam_shutter() -> void:
	if transition(Step.JAMMED, true):
		play_shutter_sound(true)
		dialogue.assign(["Eli · radio|È scattato il blocco. La leva è sul pilastro giallo, a sinistra della borsa."])
		speak_next()

func tick_dialogue(delta: float) -> void:
	if patrol_clock >= 0.0:
		update_patrol(delta)
		return
	if not delayed_objective:
		return
	scene_age += delta
	if scene_name == &"briefing" and is_instance_valid(eli) and scene_age < 3.2:
		var enter := smoothstep(0.65, 3.0, scene_age)
		move_cast(eli, ELI_INSIDE.lerp(ELI_DOOR, enter), world.hero.global_position, delta)
	if world.hero.health <= 0.0 and not scene_name.is_empty():
		finish_scene(false)
		return
	dialogue_wait = maxf(dialogue_wait - delta, 0.0)
	if dialogue_wait > 0.0:
		return
	if not dialogue.is_empty():
		speak_next()
	else:
		finish_scene()

func start_scene(label: StringName, copy: Array, focus: Vector3, photo := false) -> void:
	scene_name = label
	scene_age = 0.0
	dialogue.assign(copy)
	dialogue_wait = 0.62
	caption_started = not photo
	if focus.is_finite():
		world.hud.set_mission_brief(PackedStringArray())
		owns_controls = not world.control.blocked
		world.control.blocked = true
		world.control.discard_transient()
		if is_instance_valid(chapter.base_actor):
			chapter.face_visitor(chapter.base_actor, world.hero.global_position)
		if is_instance_valid(eli):
			chapter.face_visitor(eli, focus)
		if label == &"briefing":
			set_shot(Vector3(33.9, 4.94, 175.6), Vector3(32.98, 4.1, 171.5), 54.0)
		else:
			set_shot(focus + Vector3(1.7, 0.74, 3.2), focus + Vector3.UP * 0.95, 55.0)

func speak_next() -> void:
	var line: String = dialogue.pop_front()
	var speaker := line.get_slice("|", 0)
	var copy := line.get_slice("|", 1)
	dialogue_wait = maxf(2.8, float(copy.length()) / 17.0 + 0.35)
	var show_photo := scene_name == &"foto" and not caption_started
	caption_started = true
	chapter.line(copy, speaker, dialogue_wait - 0.16, show_photo)

func start_cover_scene() -> void:
	start_scene(&"copertura", [], COVER_POSITION)
	set_shot(Vector3(38.1, 4.76, 174.35), Vector3(32.25, 3.88, 174.9), 56.0)
	var patrol_model: PackedScene = load("res://assets/vehicles/task_force_4x4.glb")
	jeep = patrol_model.instantiate()
	jeep.name = "Pattuglia Task Force"
	add_child(jeep)
	jeep.rotation.y = PI / 2.0
	jeep.global_position = JEEP_START
	var siren := AudioStreamPlayer3D.new()
	siren.stream = load("res://assets/prologue/task_force_siren.wav")
	siren.volume_db = -17.0
	siren.max_distance = 31.0
	jeep.add_child(siren)
	siren.play()
	officer = chapter.person(OFFICER_START, 14309, Color("202735"), 1)
	officer.name = "Task Force · agente"
	officer.visible = false
	patrol_clock = 0.0

func update_patrol(delta: float) -> void:
	if world.hero.health <= 0.0:
		finish_scene(false)
		return
	var before := patrol_clock
	patrol_clock += delta
	var t := patrol_clock
	if t < 3.7:
		move_jeep(JEEP_START.lerp(JEEP_STOP, smoothstep(0.0, 3.7, t)))
	if t >= 3.5:
		officer.visible = true
		var forward := smoothstep(3.5, 5.85, t) - smoothstep(16.0, 18.35, t)
		move_cast(officer, OFFICER_START.lerp(OFFICER_STOP, forward),
			DUKE_THRESHOLD if t < 16.0 else OFFICER_START, delta)
	var duke: Node3D = chapter.base_actor
	var doorway := smoothstep(0.4, 2.7, t) - smoothstep(18.5, 21.3, t)
	move_cast(duke, DUKE_ACTOR_POSITION.lerp(DUKE_THRESHOLD, doorway),
		officer.global_position if t < 18.5 else world.hero.global_position, delta)
	if before < 4.15 and t >= 4.15:
		set_shot(Vector3(36.8, 4.76, 177.25), Vector3(32.56, 4.02, 174.35), 53.0)
	if before < 5.9 and t >= 5.9:
		chapter.line("Cerchiamo quello che è scappato. L’hanno visto girare qui.", "Task Force", 3.65, false)
	if before < 9.7 and t >= 9.7:
		chapter.line("Qui entrano i miei. Se avete una domanda, fatela a me.", "Duke", 3.65, false)
	if before < 13.55 and t >= 13.55:
		chapter.line("Avanti. Proviamo al prossimo isolato.", "Task Force", 2.4, false)
	if t >= 18.3:
		officer.hide()
		move_jeep(JEEP_STOP.lerp(JEEP_EXIT, smoothstep(18.3, 22.0, t)))
	if t >= 22.0:
		finish_scene()

func move_jeep(to: Vector3) -> void:
	var query := PhysicsRayQueryParameters3D.create(to + Vector3.UP, to - Vector3.UP * 1.6, 1)
	var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		to.y = hit.position.y + 0.04
	jeep.global_position = to

func move_cast(actor: Node3D, at: Vector3, toward: Vector3, delta: float) -> void:
	var pace := actor.global_position.distance_to(at) / maxf(delta, 0.001)
	actor.global_position = at
	chapter.face_visitor(actor, toward)
	actor.pose(delta, pace, 0, 0.0, 0.0)

func finish_scene(commit_progress := true) -> void:
	if checkpoint_before_scene >= 0:
		if not commit_progress or not save_step(step):
			step = checkpoint_before_scene
			if commit_progress:
				chapter.line("Il salvataggio non è riuscito. Riprova.", "", 3.5, false)
		checkpoint_before_scene = -1
	if is_instance_valid(jeep):
		jeep.queue_free()
	if is_instance_valid(officer):
		officer.queue_free()
	if scene_name == &"copertura" and is_instance_valid(chapter.base_actor):
		chapter.base_actor.global_position = DUKE_ACTOR_POSITION
	if is_instance_valid(previous_camera):
		previous_camera.make_current()
	if is_instance_valid(scene_camera):
		scene_camera.queue_free()
	scene_camera = null
	previous_camera = null
	if owns_controls:
		world.control.discard_transient()
		world.control.blocked = false
	owns_controls = false
	scene_name = &""
	patrol_clock = -1.0
	dialogue.clear()
	dialogue_wait = 0.0
	delayed_objective = false
	refresh_objective()

func base_focus() -> Vector3:
	var first: Vector3 = contact()
	var player: Vector3 = world.hero.global_position
	return (first + player) * 0.5

func set_shot(desired: Vector3, subject: Vector3, fov: float) -> void:
	var space := world.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(subject, desired, 1, [world.hero.get_rid()])
	var hit := space.intersect_ray(ray)
	var at := desired
	if not hit.is_empty():
		at = Vector3(hit.position) + Vector3(hit.normal) * 0.24
	if at.distance_to(subject) < 1.35:
		return
	if not is_instance_valid(scene_camera):
		previous_camera = get_viewport().get_camera_3d()
		scene_camera = Camera3D.new()
		scene_camera.name = "DukeSceneCamera"
		if is_instance_valid(previous_camera):
			# The native orbit camera excludes the auxiliary hero silhouette.
			scene_camera.cull_mask = previous_camera.cull_mask
		add_child(scene_camera)
	scene_camera.fov = fov
	scene_camera.far = 150.0
	scene_camera.global_position = at
	scene_camera.look_at(subject)
	scene_camera.make_current()

func read_step() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK or cfg.get_value("mission", "version", 0) != 1:
		return Step.OFFER
	var stored: Variant = cfg.get_value("mission", "step", 0)
	if typeof(stored) != TYPE_INT or stored < Step.OFFER or stored > Step.REPORT:
		return Step.OFFER
	if stored != Step.OFFER and stored != Step.COMPLETE:
		var marker: Vector3 = step_checkpoint(stored)
		var saved: Variant = cfg.get_value("mission", "checkpoint", marker)
		checkpoint = marker
		if typeof(saved) == TYPE_VECTOR3 and saved.is_finite() and saved.distance_to(marker) <= 3.5:
			checkpoint = saved
		var yaw: Variant = cfg.get_value("mission", "yaw", INF)
		if (yaw is float or yaw is int) and is_finite(float(yaw)):
			checkpoint_yaw = wrapf(float(yaw), -PI, PI)
	return stored

func restore_checkpoint() -> void:
	if not checkpoint.is_finite():
		return
	var space := world.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(checkpoint + Vector3.UP * 1.25, checkpoint - Vector3.UP * 1.65, 1)
	query.exclude = [world.hero.get_rid()]
	var floor_hit := space.intersect_ray(query)
	if floor_hit.is_empty() or Vector3(floor_hit.normal).y < 0.58:
		return
	var target := Vector3(floor_hit.position) + Vector3.UP * 0.05
	if world.hero.global_position.distance_to(target) > 1.4:
		world.hero.reset_at(target)
		if checkpoint_yaw != INF:
			world.hero.rotation.y = checkpoint_yaw
			world.camera.reset_shot(target + Vector3.UP * world.camera.target_height, checkpoint_yaw, -.21)

func step_checkpoint(value: int) -> Vector3:
	match value:
		Step.RETURN: return BAG_POSITION
		Step.JAMMED, Step.OPEN: return WORKSHOP_SAFE
		Step.COVER, Step.TRUST, Step.RESEARCH, Step.REPORT: return COVER_POSITION
	return contact()

func save_step(next: int) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("mission", "version", 1)
	cfg.set_value("mission", "step", next)
	if next != Step.OFFER and next != Step.COMPLETE:
		cfg.set_value("mission", "checkpoint", world.hero.global_position)
		cfg.set_value("mission", "yaw", world.hero.rotation.y)
	var pending := SAVE_PATH + ".tmp"
	if cfg.save(pending) != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(pending), ProjectSettings.globalize_path(SAVE_PATH)) == OK

func install_eli() -> void:
	eli = chapter.person(ELI_INSIDE, 14308, Color("344b78"), 4)
	eli.name = "Eli Mercer"
	eli.rotation.y = -0.5
	if is_instance_valid(locker):
		return
	locker = Node3D.new()
	locker.name = "Armadietto del registro"
	add_child(locker)
	locker.global_position = LOCKER_POSITION + Vector3(0.52, 0.42, 0)
	box(locker, Vector3(0.53, 0.84, 0.38), Vector3.ZERO, Color("555853"))
	box(locker, Vector3(0.29, 0.03, 0.04), Vector3(0, 0.12, 0.205), Color("252725"))
	box(locker, Vector3(0.36, 0.13, 0.01), Vector3(0, -0.13, 0.2), Color("a99f83"))

func install_workshop_props() -> void:
	var housing := Node3D.new()
	housing.name = "Saracinesca di ricambio"
	add_child(housing)
	housing.global_position = BAG_POSITION + Vector3(0, 0, -0.21)
	box(housing, Vector3(1.38, 0.15, 0.67), Vector3(0, 1.38, 0), Color("4a4b43"))
	for x in [-0.66, 0.66]:
		box(housing, Vector3(0.085, 1.4, 0.62), Vector3(x, 0.69, 0), Color("51544b"))
	shutter = AnimatableBody3D.new()
	housing.add_child(shutter)
	shutter.position = Vector3(0, 1.08, 0.31)
	shutter_collision = CollisionShape3D.new()
	var door_shape := BoxShape3D.new()
	door_shape.size = Vector3(1.3, 1.02, 0.07)
	shutter_collision.shape = door_shape
	shutter_collision.position.y = 0.48
	shutter_collision.disabled = true
	shutter.add_child(shutter_collision)
	box(housing, Vector3(1.28, 1.26, 0.1), Vector3(0, 0.63, -0.31), Color("3c4038"))
	for row in range(8):
		box(shutter, Vector3(1.3, 0.12, 0.055), Vector3(0, row * 0.13, 0), Color("63685e") if row % 2 == 0 else Color("4b5249"))
	box(shutter, Vector3(1.3, 0.07, 0.065), Vector3.ZERO, Color("c49b58"))
	var post := Node3D.new()
	post.name = "Fermo manuale"
	add_child(post)
	post.global_position = RELEASE_POSITION
	box(post, Vector3(0.19, 1.04, 0.21), Vector3(0, 0.52, 0), Color("7c7b63"))
	box(post, Vector3(0.38, 0.32, 0.23), Vector3(0, 0.95, 0.03), Color("c5a15e"))
	box(post, Vector3(0.12, 0.08, 0.028), Vector3(0, 1.01, 0.16), Color("5b3826"))
	release_handle = Node3D.new()
	post.add_child(release_handle)
	release_handle.position = Vector3(0, 0.89, 0.16)
	box(release_handle, Vector3(0.045, 0.23, 0.05), Vector3(0.025, 0.08, 0), Color("472924"))
	shutter_noise = AudioStreamPlayer3D.new()
	shutter_noise.max_distance = 15.0
	shutter_noise.position = Vector3(0, 0.9, 0)
	housing.add_child(shutter_noise)

func update_workshop_props(delta: float) -> void:
	if not is_instance_valid(shutter):
		return
	shutter.position.y = move_toward(shutter.position.y, 0.07 if step == Step.JAMMED else 1.08, delta * 2.2)
	var blocks := step == Step.JAMMED and shutter.position.y < 0.54
	if shutter_collision.disabled == blocks:
		shutter_collision.set_deferred("disabled", not blocks)
	release_handle.rotation.z = move_toward(release_handle.rotation.z, -0.85 if step == Step.OPEN else 0.0, delta * 4.0)
	if is_instance_valid(locker):
		locker.visible = step in [Step.COVER, Step.TRUST, Step.RESEARCH, Step.REPORT, Step.COMPLETE]

func play_shutter_sound(stuck: bool) -> void:
	shutter_noise.stream = load("res://assets/audio/heavy_contact.wav" if stuck else "res://assets/audio/toggle.wav")
	shutter_noise.pitch_scale = 0.78 if stuck else 0.88
	shutter_noise.volume_db = -4.0
	shutter_noise.play()

func install_access() -> void:
	service_ramp("Rampa sud dell’officina", SOUTH_FOOT, SOUTH_ROOF)
	service_ramp("Rampa nord dell’officina", NORTH_FOOT, NORTH_ROOF)
	# Bridge the original roof lip so the native controller can walk over it.
	var landing := StaticBody3D.new()
	landing.name = "Pianerottolo rampa sud"
	add_child(landing)
	landing.global_position = Vector3(32, 7.88, 122.52)
	var deck := BoxShape3D.new()
	deck.size = Vector3(1.95, 0.12, 1.68)
	var collider := CollisionShape3D.new()
	collider.shape = deck
	landing.add_child(collider)
	box(landing, deck.size, Vector3.ZERO, Color("55564e"))

func service_ramp(label: String, foot: Vector3, top: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = label
	add_child(body)
	var spine := top - foot
	body.global_position = (foot + top) * 0.5
	body.basis = Basis.looking_at(spine.normalized(), Vector3.UP)
	var deck := BoxShape3D.new()
	deck.size = Vector3(1.95, 0.14, spine.length() + 0.38)
	var shape := CollisionShape3D.new()
	shape.position.y = -0.07
	shape.shape = deck
	body.add_child(shape)
	box(body, deck.size, shape.position, Color("55564e"))
	var rail_color := Color("958766")
	for side: float in [-0.90, 0.90]:
		box(body, Vector3(0.055, 0.055, spine.length()), Vector3(side, 0.76, 0), rail_color)
		for index in range(5):
			var along := lerpf(-spine.length() * 0.48, spine.length() * 0.48, index / 4.0)
			box(body, Vector3(0.06, 0.78, 0.06), Vector3(side, 0.37, along), rail_color)

func build_bag() -> Node3D:
	var prop := Node3D.new()
	prop.name = "Borsa di Duke"
	var shell := MeshInstance3D.new()
	var canvas := CapsuleMesh.new()
	canvas.radius = 0.20
	canvas.height = 0.70
	shell.mesh = canvas
	shell.material_override = material(Color("66503a"))
	shell.rotation_degrees.z = 90
	shell.position.y = 0.22
	prop.add_child(shell)
	box(prop, Vector3(0.33, 0.04, 0.07), Vector3(0, 0.46, 0), Color("25201a"))
	for x: float in [-0.14, 0.14]:
		box(prop, Vector3(0.04, 0.35, 0.28), Vector3(x, 0.26, 0), Color("332b23"))
	return prop

func box(parent: Node3D, size: Vector3, at: Vector3, tint: Color) -> void:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material(tint)
	instance.position = at
	parent.add_child(instance)

func material(tint: Color) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = 0.84
	return surface
