extends Node3D

enum Step { OFFER, WORKSHOP, RETURN, COMPLETE }

const Progress = preload("res://scripts/story/prologue_progress.gd")
const SAVE_PATH := "user://duke_first_job.cfg"
const WORKSHOP_CENTER := Vector3(38.91, 4.601, 118.7)
const BAG_POSITION := Vector3(35.0, 1.426, 113.0)
const SOUTH_FOOT := Vector3(32, 1.60, 135)
const SOUTH_ROOF := Vector3(32, 7.79, 122)
const NORTH_ROOF := Vector3(32, 7.79, 116.3)
const NORTH_FOOT := Vector3(32, 1.43, 107.4)
const TITLE := "La borsa dell’officina"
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
			push_error("La geometria dell’officina non corrisponde alla build 163.")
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
		refresh_objective()
	if not can_present():
		return
	if dialogue_wait > 0.0:
		dialogue_wait = maxf(dialogue_wait - delta, 0)
	if dialogue_wait <= 0.0 and not dialogue.is_empty():
		speak_next()
	if step == Step.COMPLETE or world.control.blocked:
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
	var owns_gps := can_present() and step in [Step.WORKSHOP, Step.RETURN]
	if owns_gps and is_instance_valid(mission_pin):
		if map.objective != mission_pin:
			fallback_pin = map.objective
			fallback_label = map.objective_label
			map.objective = mission_pin
		map.objective_label = goal_label
	elif is_instance_valid(mission_pin) and map.objective == mission_pin:
		map.objective = fallback_pin if is_instance_valid(fallback_pin) else null
		map.objective_label = fallback_label
	if can_present() and (owns_gps or (step == Step.OFFER and not shown_action.is_empty())):
		if world.hud.mission_brief != brief:
			world.hud.set_mission_brief(brief)

func _input(event: InputEvent) -> void:
	if not can_present() or step == Step.COMPLETE or dialogue_wait > 0.0:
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
	var target := BAG_POSITION if step == Step.WORKSHOP else contact()
	var offset: Vector3 = world.hero.global_position - target
	if Vector2(offset.x, offset.z).length() > 2.45 or absf(offset.y) > 1.25:
		return ""
	match step:
		Step.OFFER: return "Parla"
		Step.WORKSHOP: return "Prendi"
		Step.RETURN: return "Consegna"
	return ""

func refresh_objective() -> void:
	shown_action = action_at_player()
	if is_instance_valid(bag):
		bag.visible = step == Step.WORKSHOP
	match step:
		Step.OFFER:
			set_goal("Base di Duke", "Parla con Duke quando sei pronto.", contact())
		Step.WORKSHOP:
			set_goal(TITLE, "La borsa è dietro l’officina. Passa dal tetto o dal lato della strada.", BAG_POSITION)
		Step.RETURN:
			set_goal(TITLE, "Riporta la borsa a Duke.", contact())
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
	var next := step + 1
	if not save_step(next):
		chapter.line("Il salvataggio non è riuscito. Riprova.", "", 3.5, false)
		return
	step = next
	refresh_objective()
	match step:
		Step.WORKSHOP:
			dialogue.assign([
				"All’officina c’è la mia borsa. Dentro ci sono le ricevute delle riparazioni pagate per chi vive qui.",
				"Ci sono nomi e indirizzi. La Task Force sta facendo domande nel quartiere. Se trova quella borsa, sa a quali porte bussare.",
				"Il cortile è dietro la serranda. C’è un passaggio sui tetti. A piedi puoi girare dal lato della strada."
			])
		Step.COMPLETE:
			dialogue.assign([
				"Tutti i nomi sono ancora qui. Domani il meccanico può aprire alla solita ora.",
				"Qui dentro sei sotto la mia responsabilità. Se ti cercano, prima devono parlare con me."
			])
	if not dialogue.is_empty():
		speak_next()

func speak_next() -> void:
	var line: String = dialogue.pop_front()
	dialogue_wait = maxf(3.2, float(line.length()) / 19.0)
	chapter.line(line, "Duke", dialogue_wait, false)

func read_step() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK or cfg.get_value("mission", "version", 0) != 1:
		return Step.OFFER
	var stored: Variant = cfg.get_value("mission", "step", 0)
	if typeof(stored) != TYPE_INT or stored < Step.OFFER or stored > Step.COMPLETE:
		return Step.OFFER
	if stored == Step.WORKSHOP or stored == Step.RETURN:
		var marker := BAG_POSITION if stored == Step.RETURN else contact()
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

func save_step(next: int) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("mission", "version", 1)
	cfg.set_value("mission", "step", next)
	if next == Step.WORKSHOP or next == Step.RETURN:
		cfg.set_value("mission", "checkpoint", world.hero.global_position)
		cfg.set_value("mission", "yaw", world.hero.rotation.y)
	var pending := SAVE_PATH + ".tmp"
	if cfg.save(pending) != OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(pending), ProjectSettings.globalize_path(SAVE_PATH)) == OK

func install_access() -> void:
	service_ramp("Rampa sud dell’officina", SOUTH_FOOT, SOUTH_ROOF)
	service_ramp("Rampa nord dell’officina", NORTH_FOOT, NORTH_ROOF)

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
