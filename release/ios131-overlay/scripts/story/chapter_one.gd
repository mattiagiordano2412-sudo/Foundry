extends Node3D

const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
const Ribalta := preload("res://scripts/story/chapter_one_ribalta.gd")
const Rest := preload("res://scripts/story/chapter_one_rest.gd")
const Briefs := preload("res://scripts/story/chapter_one_briefs.gd")
const SpeakingCast := preload("res://scripts/story/chapter_one_speaking_cast.gd")
const BaseArrival := preload("res://scripts/story/chapter_one_base_arrival.gd")
const Captions := preload("res://scripts/ui/cemento_subtitles.gd")
const PoliceArrival := preload("res://scripts/story/chapter_one_police.gd")
const WitnessFilm := preload("res://scripts/story/chapter_one_witness_film.gd")
const Civilian := preload("res://scripts/civilians/appearance.gd")
const PursuitVan := preload("res://scripts/story/chapter_one_van.gd")
const Billboard := preload("res://scripts/story/chapter_one_billboard.gd")
const Choices := preload("res://scripts/story/chapter_one_choices.gd")
const Robbery := preload("res://scripts/missions/shop_robbery.gd")
const Photo := preload("res://assets/prologue/joanne_memory.jpg")

signal ribalta_requested(seconds: float, swipes: int)
signal ribalta_closed
var qte: Ribalta
var qte_time := 0.0
var qte_active := false
var qte_previous_block := false
var world: Node3D
var phase: int
var faction: StringName
var pin := Marker3D.new()
var captions := Captions.new()
var photo := TextureRect.new()
var platform: Node3D
var arrival: Node3D
var motel := Vector3.INF
var rest: Rest
var caption_time := 0.0
var keep_photo := false
var story_hud_visible := true
var motel_departure_delay := false
var task_van: Node3D
var van_attempted := false
var van_spotted := false
var robbery_started := false
var robbery_resolved := false
var police_pending := false
var return_caption := false
var chooser: Control
var was_blocked := false
var offer_step := -1
var witness_film: WitnessFilm
var police_arrival: PoliceArrival
var offer_actor: Node3D
var offer_actor_role := &""
var base_actor: Node3D
var base_arrival: BaseArrival
var base_outward := {}
var bases := {}
var base_locations_ready := false
var billboard: Node3D
var saved_crash_mark := Vector3.INF

func install(island_world: Node3D, train: Node3D, arrival_point: Node3D) -> void:
	world = island_world
	platform = train
	arrival = arrival_point
	add_child(pin)
	world.hud.add_child(captions)
	world.hud.add_child(photo)
	photo.texture = Photo
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	photo.size = Vector2(112, 132)
	photo.position = Vector2(34, 211)
	photo.hide()
	var saved := Progress.read_chapter()
	phase = saved.stage
	faction = saved.faction
	motel = find_motel()
	if is_instance_valid(world.shop_robbery):
		world.shop_robbery.resolved.connect(_on_robbery_resolved)
	var position: Vector3 = saved.position
	return_caption = phase == State.RETURN
	if phase in [State.CRASH, State.VAN_ESCAPE]:
		saved_crash_mark = position
	if phase == State.TRAIN or not position.is_finite():
		platform.set_train_visible(true)
		position = platform.boarding_position() + Vector3.UP * .03
	world.home = position
	if phase == State.TRAIN:
		world.home_yaw = platform.rotation.y - PI * .5
	elif is_finite(saved.yaw):
		world.home_yaw = saved.yaw
	world.hero.reset_at(position)
	world.hero.rotation.y = world.home_yaw
	world.camera.reset_shot(position + Vector3.UP * world.camera.target_height, world.home_yaw, -.20)
	if phase in [State.TRAIN, State.MOTEL, State.MOTEL_ACCESS, State.MOTEL_REST, State.MOTEL_EXIT, State.VAN_CHASE, State.VAN_ESCAPE]:
		rest = Rest.new()
		add_child(rest)
		rest.setup(self, world.stage.get_node_or_null("OasisStoryMotel"))
	if phase == State.TRAIN:
		line("La foto è l’unica cosa che ti porti dietro.", "", 4.0, true)

func find_motel() -> Vector3:
	var authored: Variant = world.island.get_meta(&"story_motel_entry", Vector3.INF)
	if authored is Vector3 and authored.is_finite():
		return authored
	var found := Vector3.INF
	var best := INF
	for sign: Label3D in world.island.find_children("*", "Label3D", true, false):
		if sign.text.strip_edges().to_upper() != "OASIS MOTEL":
			continue
		var point := sign.global_position + sign.global_basis.z.normalized() * 2.4
		var distance := point.distance_squared_to(arrival.global_position)
		if distance < best:
			best = distance
			found = at_grade(point)
	return found

func at_grade(point: Vector3) -> Vector3:
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(point + Vector3.UP * 5.0, point - Vector3.UP * 8.0, 1))
	return Vector3(hit.position) + Vector3.UP * .04 if not hit.is_empty() else point

func person(at: Vector3, id: int, coat: Color, hair: int) -> Node3D:
	var actor := Civilian.new()
	actor.fit({"id": id, "height": 1.65, "stride": .44, "frame": 3, "cut": 1,
		"hair": hair, "hair_color": Color("#59382b"), "face": 2, "wardrobe": 6,
		"prop": 0, "fabric": coat, "accent": Color("#a9a49a")})
	add_child(actor)
	actor.global_position = at
	return actor

func line(copy: String, speaker := "", seconds := 4.0, show_photo := false) -> void:
	captions.set_layout(world.hud.safe_margin, 110.0)
	captions.set_line(copy, speaker)
	caption_time = seconds
	keep_photo = show_photo
	photo.visible = story_hud_visible and keep_photo

func set_story_hud_visible(show_story: bool) -> void:
	if story_hud_visible == show_story:
		return
	story_hud_visible = show_story
	captions.set_suppressed(not show_story)
	if is_instance_valid(witness_film):
		witness_film.set_presented(show_story)
	if is_instance_valid(qte):
		qte.visible = show_story
		qte.set_process_input(show_story)
	photo.visible = show_story and caption_time > 0.0 and keep_photo
	if not show_story and is_instance_valid(chooser) and chooser.visible:
		close_choice()

# Admin rehearsal remains independent of the campaign, even if it runs inside
# the story's own world scene rather than from the main menu.
func enter_debug_rehearsal() -> void:
	stop_ribalta()
	if is_instance_valid(rest):
		rest.cancel_shot()
		rest.clear_passerby()
	clear_base_arrival()
	clear_police_arrival()
	stop_witness_film()
	if phase in [State.DUKE, State.BASE]:
		offer_step = -1
	if not robbery_resolved:
		robbery_started = false
	clear_own_objective()
	line("", "", 0.0)

# Called after the real world reset, not after every input release.
# Retain the saved stage; only a transient encounter or dialogue is restarted.
func on_world_respawn() -> void:
	stop_ribalta()
	if is_instance_valid(rest):
		rest.cancel_shot()
		rest.clear_passerby()
	clear_base_arrival()
	clear_police_arrival()
	stop_witness_film()
	if is_instance_valid(chooser) and chooser.visible:
		close_choice()
	offer_step = -1
	line("", "", 0.0)
	match phase:
		State.VAN, State.VAN_CHASE:
			if is_instance_valid(task_van):
				task_van.reset_fight()
				task_van.name = "RetiredTaskForceVan"
				task_van.hide()
				task_van.set_deferred("collision_layer", 0)
				task_van.queue_free()
				task_van = null
			if is_instance_valid(billboard):
				billboard.queue_free()
				billboard = null
			van_attempted = false
			van_spotted = false
			motel_departure_delay = false
			line("Torna sulla strada e segui il furgone.", "", 2.4)
		State.ROBBERY:
			if not robbery_resolved:
				# The world already ran the venue's normal cancel routine,
				# including release of its intro camera/input lock.
				robbery_started = false
				line("Rientra nel negozio per riprendere l'intervento.", "", 2.4)
		State.RETURN:
			return_caption = true

# Called by a Focus adapter. This does not publish a minimap pin.
func rest_focus_target() -> Vector3:
	return rest.focus_target() if is_instance_valid(rest) else Vector3.INF

func clear_own_objective() -> void:
	if world.minimap.objective == pin:
		world.minimap.objective = null
		world.minimap.objective_label = ""
		world.hud.set_mission_brief([])
		world.hud.set_mission_grapple(Vector2(-1, -1))

func checkpoint(next: int, position: Vector3, facing := INF) -> bool:
	var heading: float = facing if is_finite(facing) else world.hero.rotation.y
	var result := Progress.save_chapter(next, position, faction, Progress.SAVE_PATH, heading)
	if result != OK:
		line("Salvataggio non riuscito. Riprova.")
		return false
	phase = next
	world.home = position
	world.home_yaw = wrapf(heading, -PI, PI)
	return true

func objective(title: String, detail: String, position: Vector3, action := "") -> void:
	world.hud.set_mission_brief(PackedStringArray([title, detail, action]))
	world.hud.set_mission_grapple(Vector2(-1, -1))
	world.minimap.objective = pin if position.is_finite() else null
	world.minimap.objective_label = title
	if position.is_finite():
		pin.global_position = position

func advance(delta: float, at: Vector3, on_foot: bool, requested: bool) -> bool:
	if caption_time > 0.0:
		caption_time = maxf(0.0, caption_time - delta)
		if caption_time == 0.0:
			captions.set_line("")
			keep_photo = false
			photo.hide()
	match phase:
		State.TRAIN:
			objective("Capitolo 1", "Scendi dal piazzale dei binari e raggiungi il parcheggio.", arrival.global_position)
			if on_foot and at.distance_to(arrival.global_position) < 7.0:
				if checkpoint(State.MOTEL, at):
					platform.set_train_visible(false)
		State.MOTEL, State.MOTEL_ACCESS, State.MOTEL_REST, State.MOTEL_EXIT:
			rest.tick(delta, at, on_foot, requested)
		State.VAN, State.VAN_CHASE:
			advance_van(delta, at, on_foot, requested)
		State.VAN_ESCAPE:
			advance_van_escape(delta, at, on_foot)
		State.CRASH:
			advance_crash(at, on_foot, requested)
		State.ROBBERY:
			return advance_robbery(at, on_foot, requested)
		State.RETURN:
			advance_return(at, on_foot, requested)
		State.SWAN, State.DUKE:
			advance_offers(at, on_foot, requested, delta)
		State.CHOOSE:
			advance_choice(at, on_foot, requested)
		State.BASE:
			advance_base(at, on_foot, requested)
		State.COMPLETE:
			clear_own_objective()
			# During the live farewell the speaker stays in view. Loading an
			# already complete save never reconstructs that transient actor.
			if is_instance_valid(base_actor) and (caption_time <= 0.0 or at.distance_to(base_actor.global_position) > 22.0):
				clear_base_arrival()
			return false
	return true


func oasis_driveway_cue(at: Vector3) -> Vector3:
	# The shipped Oasis has a building between the courtyard and the van.
	# Lead the player down the driveway, without requiring that waypoint.
	var oasis_reference := Vector3(-1921.14, 1.4, -783.0)
	var driveway_exit := Vector3(-1922.0, 1.48, -810.0)
	if motel.distance_to(oasis_reference) < 10.0 and at.z > driveway_exit.z + 2.4 and at.x > driveway_exit.x - 3.0 and at.distance_to(motel) < 36.0:
		return driveway_exit
	return Vector3.INF


func advance_van(delta: float, at: Vector3, on_foot: bool, requested: bool) -> void:
	if not van_attempted:
		van_attempted = true
		if motel.is_finite():
			task_van = PursuitVan.new()
			task_van.name = "ChapterOneTaskForceVan"
			task_van.chase_mode = phase == State.VAN_CHASE and is_instance_valid(world.hero.get("parkour"))
			add_child(task_van)
			if not task_van.install(world.island, motel):
				task_van.queue_free()
				task_van = null
			else:
				task_van.world = world
				task_van.impact.connect(van_impact)
				prepare_van_billboard()
	if not is_instance_valid(task_van):
		objective("Task Force", "Il furgone non è disponibile in questa mappa.", motel)
		return
	if task_van.chase_mode:
		advance_foot_chase(delta, at, on_foot)
		return
	# During the exchange, show the next marker without sending the van away.
	if motel_departure_delay and caption_time > 0.0:
		var exit_pin := oasis_driveway_cue(at)
		if exit_pin.is_finite():
			objective("Task Force", "Esci dal vialetto del motel.", exit_pin)
		else:
			objective("Task Force", "Individua il furgone fuori dal motel.", task_van.global_position)
		return
	motel_departure_delay = false
	task_van.advance(delta, at, world.hero, on_foot, requested)
	if caption_time == 0.0 and not van_spotted and at.distance_to(task_van.global_position) < PursuitVan.SPOT_RANGE:
		van_spotted = true
		line("Il simbolo sul furgone è lo stesso degli agenti nel bosco.")
	var can_grab: bool = on_foot and task_van.near_rear(at) and (task_van.missed or (not task_van.boarding and not task_van.boarded))
	var instruction := "Segui il furgone e raggiungi il predellino dietro."
	if task_van.boarding:
		instruction = "Salta sul predellino e da lì sul tetto."
	if task_van.boarded:
		instruction = "Puoi scendere dalla scala prima dell’urto." if task_van.cleared else "Affronta l’agente sul tetto."
	if task_van.missed:
		instruction = "Torna dietro al furgone per riprovare."
	if task_van.reached_junction:
		van_impact()
		return
	if not can_grab and not task_van.boarding and not task_van.boarded and not task_van.missed:
		var exit_pin := oasis_driveway_cue(at)
		if exit_pin.is_finite():
			objective("Task Force", "Esci dal vialetto del motel, poi raggiungi il retro del furgone.", exit_pin)
			return
	var target: Vector3 = task_van.roof.global_position if task_van.boarding or task_van.boarded else task_van.to_global(Vector3(0, 0, -5.7))
	objective("Task Force", instruction, target,
		("Riprova" if task_van.missed else "Agganciati") if can_grab else "")

func advance_foot_chase(delta: float, at: Vector3, on_foot: bool) -> void:
	if qte_active:
		qte_time -= delta
		if qte_time <= 0.0:
			resolve_ribalta(false)
		elif is_instance_valid(qte):
			qte.advance(delta)
		return
	if rest.kind == &"spot":
		rest.advance_chase_shot(delta)
		return
	var separation: float = at.distance_to(task_van.global_position)
	var driveway := oasis_driveway_cue(at)
	if not van_spotted:
		if driveway.is_finite():
			objective("Task Force", "Esci dal vialetto.", driveway)
			return
		if on_foot and separation < 38.0:
			van_spotted = true
			rest.chase_shot(&"spot", task_van)
			return
		objective("Task Force", "Raggiungi il furgone.", task_van.global_position)
		return
	task_van.advance(delta, at, world.hero, on_foot, false)
	if phase == State.VAN_ESCAPE:
		return
	if task_van.boarded and not task_van.cleared:
		begin_ribalta()
		return
	if task_van.cleared:
		var left: float = task_van.route.get_baked_length() - task_van.distance
		if rest.kind == &"" and left < 6.0:
			rest.chase_shot(&"crash", task_van)
		elif rest.kind == &"crash":
			rest.advance_chase_shot(delta)
		if task_van.reached_junction:
			van_impact()
		return
	var relative: Vector3 = task_van.to_local(at)
	var jump_gap := 21.3 - maxf(0.0, task_van.speed * 1.15)
	if is_finite(task_van.shoulder_start) and task_van.distance >= task_van.shoulder_start - 7.7:
		jump_gap = 21.3
	var aligned := absf(relative.z + jump_gap) < 1.3 and absf(relative.x) < 1.3
	var sprinting: bool = world.hero.graph.quad_mix > .78
	var prompt := "Estrai gli artigli e attiva lo sprint a quattro zampe."
	if world.hero.claws.state == ClawRig.State.EXTENDED:
		prompt = "Tieni premuto Salto ora." if aligned and sprinting else "Scatta dietro al van e tieni premuto Salto."
	objective("Task Force", prompt, task_van.global_position)

func begin_ribalta() -> void:
	qte_previous_block = world.control.blocked
	world.hud.release_all()
	world.control.discard_transient()
	world.control.blocked = true
	qte_time = 3.4
	qte_active = true
	objective("", "", Vector3.INF)
	if ribalta_requested.has_connections():
		ribalta_requested.emit(qte_time, 4)
	else:
		qte = Ribalta.new()
		world.hud.add_child(qte)
		qte.finished.connect(resolve_ribalta)
		qte.arm(qte_time, 4)

func stop_ribalta() -> void:
	if not qte_active:
		return
	qte_active = false
	qte_time = 0.0
	if is_instance_valid(qte):
		qte.hide()
		qte.set_process_input(false)
		qte.queue_free()
		qte = null
	ribalta_closed.emit()
	world.hud.release_all()
	world.control.discard_transient()
	world.control.blocked = qte_previous_block or world.paused or world.admin
	world.control.focus()

func resolve_ribalta(success: bool) -> void:
	if not qte_active or world.paused or world.admin:
		return
	stop_ribalta()
	if not is_instance_valid(task_van) or not task_van.boarded or task_van.cleared:
		return
	if success:
		task_van.cleared = true
		return
	task_van.retry_chase()
	var space := get_world_3d().direct_space_state
	for offset: Vector3 in [Vector3(0, .35, -20.0), Vector3(2.2, .35, -18.0), Vector3(-2.2, .35, -18.0)]:
		var want: Vector3 = task_van.to_global(offset)
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(want + Vector3.UP, want - Vector3.UP * 1.4, 1, [world.hero.get_rid()]))
		if floor_hit.is_empty() or Vector3(floor_hit.normal).y < .85:
			continue
		var place: Vector3 = floor_hit.position + Vector3.UP * .05
		var shape := CapsuleShape3D.new()
		shape.radius = .31
		shape.height = 1.7
		var test := PhysicsShapeQueryParameters3D.new()
		test.shape = shape
		test.transform.origin = place + Vector3.UP * .90
		test.exclude = [world.hero.get_rid()]
		test.collision_mask = 1
		if not space.intersect_shape(test, 1).is_empty():
			continue
		world.hero.reset_at(place)
		world.hero.rotation.y = task_van.rotation.y
		world.camera.reset_shot(place + Vector3.UP * world.camera.target_height, task_van.rotation.y, -.20)
		break
	line("Riprova il salto dalla strada.", "", 2.0)

func advance_van_escape(delta: float, at: Vector3, on_foot: bool) -> void:
	if rest.kind in [&"crash", &"reveal"]:
		rest.advance_chase_shot(delta)
		return
	if not is_instance_valid(billboard):
		var yaw: float = Progress.read_chapter().yaw
		var forward := Basis(Vector3.UP, yaw if is_finite(yaw) else 0.0).z
		var support := at_grade(saved_crash_mark + forward * 8.0)
		billboard = Billboard.new()
		billboard.name = "MaxiCorpCrashBillboard"
		add_child(billboard)
		billboard.dress(support, support - forward * 8.0)
		billboard.scale = Vector3.ONE * 1.46
		billboard.impact()
	objective("Allontanati dalla zona", "Mettiti al riparo vicino al cartellone.", saved_crash_mark)
	var detached := not is_instance_valid(task_van) or at.distance_to(task_van.global_position) > 5.0
	if detached and on_foot and at.distance_to(saved_crash_mark) < 3.0:
		rest.chase_shot(&"reveal", billboard)


func prepare_van_billboard() -> void:
	var length: float = task_van.route.get_baked_length()
	var end: Vector3 = task_van.route.sample_baked(length)
	var behind: Vector3 = task_van.route.sample_baked(length - 1.0)
	var forward := (end - behind).slide(Vector3.UP).normalized()
	var board_at := at_grade(end + forward * 2.20)
	var facing := behind
	if task_van.chase_mode:
		if task_van.billboard_ground.is_finite():
			forward = Basis(Vector3.UP, task_van.escape_heading).z
		var shoulder := forward.cross(Vector3.UP)
		board_at = at_grade(end + forward * 2.50 + shoulder * maxf(5.5, task_van.road_width * .5 + 1.0))
		if task_van.billboard_ground.is_finite():
			board_at = task_van.billboard_ground
		facing = board_at - forward * 8.0
	billboard = Billboard.new()
	billboard.name = "MaxiCorpCrashBillboard"
	add_child(billboard)
	billboard.dress(board_at, facing)
	if task_van.chase_mode:
		billboard.scale = Vector3.ONE * 1.46
	billboard.box(billboard, Vector3(0, 1.06, 0), Vector3(4.6, .20, .22), Color("#403f43"))

func van_impact() -> void:
	if phase not in [State.VAN, State.VAN_CHASE] or not is_instance_valid(billboard):
		return
	var spot: Vector3 = billboard.reveal.global_position + billboard.global_basis.x * 2.8
	if phase == State.VAN_CHASE and task_van.chase_mode:
		var heading: float = task_van.escape_heading if is_finite(task_van.escape_heading) else task_van.rotation.y
		var retreat := at_grade(billboard.global_position - Basis(Vector3.UP, heading).z * 8.0)
		if checkpoint(State.VAN_ESCAPE, retreat, heading):
			saved_crash_mark = retreat
			billboard.impact()
		return
	if mark_task_force_crash(at_grade(spot)):
		billboard.impact()
		line("Il cartellone. Quel volto…", "", 3.2)


# Follows the encounter already present in the baseline (Pine Fuel in the
# shipped build). The normal world owns the cinematic, NPC, QTE and pause.
func advance_robbery(at: Vector3, on_foot: bool, requested: bool) -> bool:
	var encounter: Node3D = world.shop_robbery
	if not is_instance_valid(encounter):
		objective("Rapina", "Incontro non disponibile in questa mappa.", Vector3.INF)
		return true
	var entrance: Vector3 = encounter.world_point(&"entry")
	if robbery_resolved:
		persist_robbery_victory(encounter)
		return true
	if robbery_started and encounter.is_engaged():
		# The packed Pine Fuel version starts the witness film at resolution.
		# Record its common pre-outcome beat without replacing the shipped shop.
		if not encounter.preview and encounter.phase == Robbery.Phase.INTERVENE \
				and is_instance_valid(encounter.witness) and encounter.witness.current_clip != &"film":
			encounter.witness.play_role(&"film")
		return false
	if robbery_started and encounter.phase == Robbery.Phase.ESCAPED:
		robbery_started = false
		line("Il rapinatore è scappato. Torna all'ingresso per riprovare.")
	var close := on_foot and at.distance_to(entrance) < 3.2
	var is_fuel := encounter.name == &"FuelShopRobbery"
	objective("Pine Fuel" if is_fuel else "Mercato del Ponte",
		Briefs.robbery(close, at.distance_to(entrance), on_foot),
		entrance, "Controlla l'ingresso" if close else "")
	if close and requested:
		# The route from the cartellone can cross the entire map. Save the
		# shop threshold before the encounter, so a retry never repeats it.
		var inward: Vector3 = entrance.direction_to(encounter.world_point(&"counter"))
		var heading := atan2(inward.x, inward.z)
		var orientation_is_saved := absf(wrapf(world.home_yaw - heading, -PI, PI)) < .1
		if world.home.distance_squared_to(entrance) > .04 or not orientation_is_saved:
			if not checkpoint(State.ROBBERY, entrance, heading):
				return true
		if encounter.preview:
			encounter.preview = false
			encounter.phase = Robbery.Phase.DORMANT
		robbery_started = encounter.begin_after_van_crash()
		# Do not replay the same mission press into the encounter's QTE.
	return true

func _on_robbery_resolved(_lethal: bool) -> void:
	if phase != State.ROBBERY or not robbery_started or world.shop_robbery.preview:
		return
	# Save before returning from the completion signal: the process may close
	# before the next physics frame. Leave visual effects on the normal tick.
	robbery_resolved = true
	persist_robbery_victory(world.shop_robbery)

func persist_robbery_victory(encounter: Node3D) -> void:
	if checkpoint(State.RETURN, encounter.world_point(&"entry")):
		robbery_resolved = false
		return_caption = true
		police_pending = not encounter.preview

func clear_police_arrival() -> void:
	police_pending = false
	if is_instance_valid(police_arrival):
		remove_child(police_arrival)
		police_arrival.queue_free()
		police_arrival = null

func advance_return(at: Vector3, on_foot: bool, requested: bool) -> void:
	if police_pending:
		police_pending = false
		var encounter: Node3D = world.shop_robbery
		if is_instance_valid(encounter) and not encounter.preview:
			police_arrival = PoliceArrival.new()
			add_child(police_arrival)
			police_arrival.arrive(encounter, world.settings.sound)
	if return_caption:
		return_caption = false
		line("Qualcuno ti ha ripreso. Arriva la polizia: torna al motel." if is_instance_valid(police_arrival)
			else "Qualcuno ti ha ripreso. Torna al motel.")
	if not motel.is_finite():
		objective("Oasis Motel", "Ingresso del motel indisponibile in questa mappa.", Vector3.INF)
		return
	var close := on_foot and at.distance_to(motel) < 3.2
	objective("Oasis Motel", Briefs.motel_return(close, at.distance_to(motel), on_foot), motel, "Rientra" if close else "")
	if close and requested and checkpoint(State.SWAN, at):
		clear_police_arrival()
		line("Qualcuno bussa alla porta.", "", 2.4)


func advance_offers(at: Vector3, on_foot: bool, requested: bool, delta := 0.0) -> void:
	var close := on_foot and at.distance_to(motel) < 3.2
	var is_swan := phase == State.SWAN
	var role := &"swan" if is_swan else &"duke"
	var speaker := "Rod Swan" if is_swan else "Reclutatore di Duke"
	var offset := Vector3(-1.6, 0, -.25) if is_swan else Vector3(1.7, 0, .55)
	if motel.is_finite() and at.distance_to(motel) < 25.0 and offer_actor_role != role:
		if is_instance_valid(offer_actor):
			offer_actor.queue_free()
		offer_actor = SpeakingCast.spawn(self, at_grade(motel + offset), &"swan" if is_swan else &"recruiter")
		offer_actor_role = role
	if offer_step >= 0 and not close:
		stop_witness_film()
		offer_step = -1
		line("", "", 0.0)
	if offer_step >= 0:
		objective(speaker, "Ascolta l'offerta.", motel)
		if is_instance_valid(witness_film) and witness_film.active:
			witness_film.advance(delta)
			if witness_film.active:
				return
		if caption_time > 0.0:
			return
		if is_swan and offer_step == 0:
			offer_step = 1
			line("Non devi decidere adesso.", speaker, 4.1)
		elif checkpoint(State.DUKE if is_swan else State.CHOOSE, at):
			offer_step = -1
			if not is_swan:
				line("Duke James Jr. ti vuole con noi. Facciamo un accordo: tu ci dai una mano e noi ti copriamo dalla Task Force.", speaker, 4.1)
			elif is_instance_valid(offer_actor):
				offer_actor.queue_free()
				offer_actor = null
		return
	var prompt := "Apri a Rod" if is_swan else "Guarda il filmato"
	objective(speaker, "Parla al motel." if is_swan else "Qualcuno ti aspetta fuori dal motel.", motel, prompt if close and caption_time == 0.0 else "")
	if close and requested and caption_time == 0.0:
		offer_step = 0
		if is_instance_valid(offer_actor):
			var look := Vector3(at.x, offer_actor.global_position.y, at.z)
			if look.distance_squared_to(offer_actor.global_position) > .001:
				offer_actor.look_at(look, Vector3.UP, true)
		line("Sono Rod Swan. Dirigo i Servizi Segreti. Lavora con noi e ti teniamo fuori dalle mani di Banero."
			if is_swan else "Guarda qui. Qualcuno ha ripreso l’intervento. Il video ha già fatto il giro.", speaker, 4.3)
		if not is_swan and is_instance_valid(world.shop_robbery):
			if not is_instance_valid(witness_film):
				witness_film = WitnessFilm.new()
				world.hud.add_child(witness_film)
			witness_film.play(world.shop_robbery)

func stop_witness_film() -> void:
	if is_instance_valid(witness_film):
		witness_film.stop()

func find_bases() -> void:
	if base_locations_ready:
		return
	base_locations_ready = true
	for key: StringName in [&"swan", &"duke"]:
		var named: Node3D = world.stage.find_child("SwanServicesBase" if key == &"swan" else "DukeHoodBase", true, false) as Node3D
		if not is_instance_valid(named):
			continue
		# Both authored headquarters have a central front door on local +Z.
		# Query below the ceiling so a rooftop is never used as a respawn.
		var desired := named.to_global(Vector3(0, .22, 5.4))
		var sample := PhysicsRayQueryParameters3D.create(desired + Vector3.UP * .32, desired - Vector3.UP * 1.1, 1)
		var floor_hit := get_world_3d().direct_space_state.intersect_ray(sample)
		if not floor_hit.is_empty():
			bases[key] = Vector3(floor_hit.position) + Vector3.UP * .04
			base_outward[key] = named.global_basis.z

func advance_choice(at: Vector3, on_foot: bool, requested: bool) -> void:
	var close := on_foot and at.distance_to(motel) < 3.4
	objective("Le due offerte", "Decidi a chi chiedere aiuto per trovare Joanne.", motel, "Scegli una fazione" if close else "")
	if not close or not requested or caption_time > 0.0 or (is_instance_valid(chooser) and chooser.visible):
		return
	find_bases()
	if not is_instance_valid(chooser):
		chooser = Choices.new()
		chooser.z_index = 45
		world.hud.add_child(chooser)
		chooser.selected.connect(choose_faction)
		chooser.dismissed.connect(close_choice)
	was_blocked = world.control.blocked
	world.hud.release_all()
	world.control.discard_transient()
	world.control.blocked = true
	chooser.present()

func choose_faction(key: StringName) -> void:
	if phase != State.CHOOSE or key not in [&"swan", &"duke"]:
		return
	if not bases.has(key):
		chooser.show_error("L'ingresso della base non è pronto.")
		return
	faction = key
	if not checkpoint(State.BASE, world.hero.global_position):
		faction = &""
		chooser.show_error("Non ho potuto salvare. Riprova.")
		return
	close_choice()
	if is_instance_valid(offer_actor):
		offer_actor.queue_free()
		offer_actor = null
	if key == &"swan":
		line("Ti aspettiamo al magazzino. Ti diamo una stanza e ci occupiamo di Banero.", "Rod Swan")
	else:
		line("Vieni nella Hood. Da oggi dormi da noi. Banero se la vede con Duke.", "Reclutatore di Duke")

func close_choice() -> void:
	if is_instance_valid(chooser):
		chooser.hide()
	world.control.discard_transient()
	world.control.blocked = was_blocked or world.paused or world.admin
	if not world.control.blocked:
		world.control.focus()

func advance_base(at: Vector3, on_foot: bool, requested: bool) -> void:
	find_bases()
	if not bases.has(faction):
		objective("Base della fazione", "Ingresso non disponibile in questa mappa.", Vector3.INF)
		return
	var pin_at: Vector3 = bases[faction]
	var nearby := on_foot and at.distance_to(pin_at) < 3.0
	var is_swan := faction == &"swan"
	var contact := "Rod Swan" if is_swan else "Duke"
	if at.distance_to(pin_at) < 22.0:
		if not is_instance_valid(base_arrival):
			var heading: Vector3 = base_outward.get(faction, Vector3.BACK)
			base_arrival = BaseArrival.new()
			add_child(base_arrival)
			base_arrival.install(pin_at, heading, faction)
			var beside := Vector3.UP.cross(heading.slide(Vector3.UP).normalized())
			base_actor = SpeakingCast.spawn(self, pin_at + beside * (1.08 if is_swan else -1.08) - heading * .25,
				&"swan" if is_swan else &"duke")
		if nearby:
			base_arrival.face_contact(base_actor, at)
	else:
		clear_base_arrival()
	if offer_step >= 0 and not nearby:
		offer_step = -1
		line("", "", 0.0)
		if is_instance_valid(base_arrival):
			base_arrival.set_engaged(false)
	objective("Magazzino dei Servizi" if is_swan else "Base di Duke", Briefs.base(nearby, at.distance_to(pin_at), on_foot, offer_step >= 0), pin_at,
		("Mostra la foto al controllo" if is_swan else "Mostra la foto all’ingresso") if nearby and offer_step < 0 else "")
	if nearby and requested and caption_time == 0.0 and offer_step < 0:
		offer_step = 0
		base_arrival.set_engaged(true)
		line("Lasciami la foto un secondo. Controllo con i miei." if is_swan
			else "Quella della foto? Aspetta. Conosco chi sa dove gira.", contact, 3.5, true)
	if offer_step >= 0 and caption_time == 0.0 and checkpoint(State.COMPLETE, pin_at):
		offer_step = -1
		line("Abbiamo controllato: Joanne è in vacanza." if is_swan
			else "Mi hanno risposto adesso. Joanne è in vacanza.", contact, 5.0, true)
		clear_base_cue()

func clear_base_cue() -> void:
	if is_instance_valid(base_arrival):
		base_arrival.hide()
		base_arrival.queue_free()
	base_arrival = null

func clear_base_arrival() -> void:
	clear_base_cue()
	if is_instance_valid(base_actor):
		base_actor.hide()
		base_actor.queue_free()
	base_actor = null


## VAN controller calls this only after the actual rooftop encounter and
## impact. This keeps the reveal and saved recovery independent of camera cuts.
func mark_task_force_crash(inspection_position: Vector3) -> bool:
	if phase not in [State.VAN, State.VAN_CHASE] or not inspection_position.is_finite():
		return false
	var facing := INF
	if is_instance_valid(task_van) and task_van.reached_junction:
		facing = task_van.rotation.y
	if not checkpoint(State.CRASH, inspection_position, facing):
		return false
	saved_crash_mark = inspection_position
	return true

func advance_crash(at: Vector3, on_foot: bool, requested: bool) -> void:
	if not saved_crash_mark.is_finite():
		return
	if not is_instance_valid(billboard):
		var forward := Vector3.FORWARD
		if is_instance_valid(task_van) and task_van.reached_junction:
			forward = task_van.global_basis.z
		elif motel.is_finite():
			var flat := saved_crash_mark - motel
			flat.y = 0.0
			if flat.length_squared() > .5:
				forward = flat.normalized()
		var board_at := at_grade(saved_crash_mark + forward * 3.8)
		var heading: float = Progress.read_chapter().yaw
		if not is_instance_valid(task_van) and is_finite(heading):
			var route_basis := Basis(Vector3.UP, heading)
			board_at = at_grade(saved_crash_mark + route_basis.z * 4.0 + route_basis.x * 2.8)
		billboard = Billboard.new()
		billboard.name = "MaxiCorpCrashBillboard"
		add_child(billboard)
		billboard.dress(board_at, saved_crash_mark)
		billboard.impact()
	var nearby := on_foot and at.distance_to(saved_crash_mark) < 3.1
	objective("Il cartellone", Briefs.crash(nearby, at.distance_to(saved_crash_mark), on_foot), saved_crash_mark, "Confronta la foto" if nearby else "")
	if nearby and requested and checkpoint(State.ROBBERY, saved_crash_mark):
		line("È la stessa donna. Joanne dirige la MaxiCorp.", "", 4.8, true)
