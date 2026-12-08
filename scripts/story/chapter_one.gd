extends Node3D

const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
const Captions := preload("res://scripts/ui/cemento_subtitles.gd")
const Civilian := preload("res://scripts/civilians/appearance.gd")
const PursuitVan := preload("res://scripts/story/chapter_one_van.gd")
const Robbery := preload("res://scripts/missions/shop_robbery.gd")
const Photo := preload("res://assets/prologue/joanne_memory.jpg")

var world: Node3D
var phase: int
var faction: StringName
var pin := Marker3D.new()
var captions := Captions.new()
var photo := TextureRect.new()
var platform: Node3D
var arrival: Node3D
var motel := Vector3.INF
var stranger: Node3D
var caption_time := 0.0
var task_van: Node3D
var van_attempted := false
var van_spotted := false
var robbery_started := false
var robbery_resolved := false
var return_caption := false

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
	if phase == State.TRAIN or not position.is_finite():
		platform.set_train_visible(true)
		position = platform.boarding_position() + Vector3.UP * .03
	world.home = position
	world.home_yaw = platform.rotation.y - PI * .5 if phase == State.TRAIN else world.home_yaw
	world.hero.reset_at(position)
	world.hero.rotation.y = world.home_yaw
	world.camera.reset_shot(position + Vector3.UP * world.camera.target_height, world.home_yaw, -.20)
	if phase <= State.MOTEL and motel.is_finite():
		stranger = person(motel, 12011, Color("#713d42"), 10)
		stranger.rotation.y = platform.rotation.y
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
	photo.visible = show_photo

func checkpoint(next: int, position: Vector3) -> bool:
	var result := Progress.save_chapter(next, position, faction)
	if result != OK:
		line("Salvataggio non riuscito. Riprova.")
		return false
	phase = next
	world.home = position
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
			photo.hide()
	match phase:
		State.TRAIN:
			objective("Capitolo 1", "Scendi dal piazzale dei binari e raggiungi il parcheggio.", arrival.global_position)
			if on_foot and at.distance_to(arrival.global_position) < 7.0:
				if checkpoint(State.MOTEL, at):
					platform.set_train_visible(false)
		State.MOTEL:
			if not motel.is_finite():
				objective("Oasis Motel", "Ingresso del motel indisponibile in questa mappa.", Vector3.INF)
			else:
				var close := on_foot and at.distance_to(motel) < 3.0
				objective("Oasis Motel", "Avvicinati alla donna davanti all’ingresso.", motel, "Mostra la foto" if close else "")
				if requested and close and checkpoint(State.VAN, at):
					var facing := Vector3(at.x, stranger.global_position.y, at.z)
					if facing.distance_squared_to(stranger.global_position) > .001:
						stranger.look_at(facing, Vector3.UP, true)
					line("Mi spiace. Hai sbagliato persona.", "Donna", 3.5, true)
		State.VAN:
			advance_van(delta, at)
		State.ROBBERY:
			return advance_robbery(at, on_foot, requested)
		State.RETURN:
			advance_return(at, on_foot, requested)
		State.COMPLETE:
			return false
	return true


func advance_van(delta: float, at: Vector3) -> void:
	if not van_attempted:
		van_attempted = true
		if motel.is_finite():
			task_van = PursuitVan.new()
			task_van.name = "ChapterOneTaskForceVan"
			add_child(task_van)
			if not task_van.install(world.island, motel):
				task_van.queue_free()
				task_van = null
	if not is_instance_valid(task_van):
		objective("Task Force", "Il furgone non è disponibile in questa mappa.", motel)
		return
	task_van.advance(delta, at)
	if caption_time == 0.0 and not van_spotted and at.distance_to(task_van.global_position) < PursuitVan.SPOT_RANGE:
		van_spotted = true
		line("Il simbolo sul furgone è lo stesso degli agenti nel bosco.")
	objective("Task Force", "Segui il furgone." if task_van.moving else "Individua il furgone fuori dal motel.", task_van.global_position)


# Follows the encounter already present in the baseline (Pine Fuel in the
# shipped build). The normal world owns the cinematic, NPC, QTE and pause.
func advance_robbery(at: Vector3, on_foot: bool, requested: bool) -> bool:
	var encounter: Node3D = world.shop_robbery
	if not is_instance_valid(encounter):
		objective("Rapina", "Incontro non disponibile in questa mappa.", Vector3.INF)
		return true
	var entrance: Vector3 = encounter.world_point(&"entry")
	if robbery_resolved:
		if checkpoint(State.RETURN, entrance):
			robbery_resolved = false
			return_caption = true
		return true
	if robbery_started and encounter.is_engaged():
		return false
	if robbery_started and encounter.phase == Robbery.Phase.ESCAPED:
		robbery_started = false
		line("Il rapinatore è scappato. Torna all'ingresso per riprovare.")
	var close := on_foot and at.distance_to(entrance) < 3.2
	var is_fuel := encounter.name == &"FuelShopRobbery"
	objective("Pine Fuel" if is_fuel else "Mercato del Ponte",
		"C'è qualcosa che non va all'interno." if close else "Raggiungi il negozio e controlla cosa succede.",
		entrance, "Controlla l'ingresso" if close else "")
	if close and requested:
		robbery_started = encounter.begin_after_van_crash()
		# Do not replay the same mission press into the encounter's QTE.
	return true

func _on_robbery_resolved(_lethal: bool) -> void:
	if phase != State.ROBBERY or not robbery_started:
		return
	# Both outcomes share the return. Leave the existing NPC's film reaction
	# and the final QTE feedback intact until the next physics update.
	robbery_resolved = true

func advance_return(at: Vector3, on_foot: bool, requested: bool) -> void:
	if return_caption:
		return_caption = false
		line("Qualcuno ti ha ripreso. Si sentono le sirene: torna al motel.")
	if not motel.is_finite():
		objective("Oasis Motel", "Ingresso del motel indisponibile in questa mappa.", Vector3.INF)
		return
	var close := on_foot and at.distance_to(motel) < 3.2
	objective("Oasis Motel", "Torna al motel dopo la rapina.", motel, "Rientra" if close else "")
	if close and requested and checkpoint(State.SWAN, at):
		line("Qualcuno bussa alla porta.", "", 2.4)
