extends SceneTree

var town: Node
var hero: SandboxHero
var control: SandboxInput
var title := Label.new()
var subtitle := Label.new()
var contacts := 0
var current_chapter := ""

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func chapter(name: String, description: String, place: Vector3, yaw: float, range_m := 4.15) -> void:
	current_chapter = name
	title.text = name
	subtitle.text = description
	control.stick = Vector2.ZERO
	control.touch_running = false
	town.spawner.clear()
	hero.reset_at(place)
	hero.rotation.y = yaw
	town.camera.yaw = yaw
	town.camera.pitch = -.18
	town.camera.distance = range_m
	town.camera.actual_distance = range_m
	town.camera.global_position = place + Vector3.UP*1.13
	town.camera.look_ahead = Vector3.ZERO
	print("CHAPTER ",name)
	await frames(9)

func caption_box() -> void:
	var layer := CanvasLayer.new()
	var box := PanelContainer.new()
	var style := SandboxHUD.style_box(Color(.045,.074,.067,.88),Color(.55,.65,.51,.5),9)
	box.add_theme_stylebox_override(&"panel",style)
	layer.add_child(box)
	box.position = Vector2(26,575)
	var entries := VBoxContainer.new()
	box.add_child(entries)
	var brand := Label.new()
	brand.text = "PINE CREEK  /  BETA 0.6"
	brand.add_theme_color_override(&"font_color",Color("#edc988"))
	brand.add_theme_font_size_override(&"font_size",14)
	entries.add_child(brand)
	title.add_theme_font_size_override(&"font_size",27)
	entries.add_child(title)
	entries.add_child(subtitle)
	root.add_child(layer)

func walk(ticks: int, sprint := false) -> void:
	control.stick = Vector2.UP
	control.touch_running = sprint
	await frames(ticks)
	control.stick = Vector2.ZERO
	control.touch_running = false

func combo(sharp: bool) -> void:
	await chapter("Combo con artigli" if sharp else "Combo a pugni",
		"Contatti nel piazzale  ·  leggera + leggera + pesante",
		Vector3(13.75,.035,-16.8),.05,3.8)
	town.intelligence.enabled = false
	town.spawner.spawn_at(hero.global_position+Vector3(-.055,0,.81),Vector3.BACK,
		town.intelligence.profiles[&"brawler"],&"hostile")
	var opponent: SandboxDummy = town.spawner.enemies.back()
	opponent.physical = false
	opponent.infinite = true
	await frames(15)
	if sharp:
		control.push(&"claws")
		await frames(32)
	for i in 3:
		var prior := hero.combat.strike_id
		control.push(&"heavy" if i==2 else &"attack")
		for tick in 55:
			await physics_frame
			if hero.combat.strike_id!=prior and hero.combat.phase()>=.42:
				break
	await frames(55)

func run() -> void:
	change_scene_to_file("res://scenes/forest_town/forest_town.tscn")
	await scene_changed
	town = current_scene
	hero = town.hero
	control = town.control
	town.hud.hide()
	town.intelligence.attacks_enabled = false
	town.settings.sound = DisplayServer.get_name()!="headless"
	caption_box()
	hero.combat.impact.connect(func(_point: Vector3,_heavy: bool,_sharp: bool): contacts += 1; print("HIT ",current_chapter))
	await frames(4)
	await chapter("Arrivo a Pine Creek","Strada di contea e ingresso al distributore",town.home,.10)
	await walk(120)
	await chapter("Il piazzale","Pensilina, pompe e parcheggio",Vector3(6.7,.035,-26),.65)
	town.populate()
	await walk(135)
	await chapter("Le cabine","Vialetti e accesso al sentiero",Vector3(-7.3,.035,-11.2),-1.77)
	await walk(126)
	await chapter("Il North Loop","Il sentiero torna sulla strada principale",Vector3(-29.5,.035,-12.1),-.25)
	await walk(117)
	await combo(false)
	await combo(true)
	await chapter("Sprint e salto","Accelerazione bipede, galoppo e atterraggio senza frenata",
		Vector3(-1.5,.035,-30.4),0)
	control.touch_running = true
	control.stick = Vector2.UP
	await frames(156)
	control.push(&"jump")
	await frames(67)
	print("FILM_CONTACTS ",contacts)
	control.stick = Vector2.ZERO
	control.touch_running = false
	town.settings.sound = false
	for voice: AudioStreamPlayer3D in town.feedback.voices:
		voice.stop()
		voice.stream = null
	await frames(24)
	quit()
