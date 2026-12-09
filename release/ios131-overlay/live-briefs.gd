extends SceneTree
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures += int(not ok)

func run() -> void:
	var cases := {
		"crash": [State.CRASH, &"", "Il cartellone", "Confronta la foto", "Il volto"],
		"robbery": [State.ROBBERY, &"", "Pine Fuel", "Controlla l'ingresso", "MaxiCorp"],
		"return": [State.RETURN, &"", "Oasis Motel", "Rientra", "Intervento filmato"],
		"base-swan": [State.BASE, &"swan", "Magazzino dei Servizi", "Mostra la foto al controllo", "La tua nuova base"],
		"base-duke": [State.BASE, &"duke", "Base di Duke", "Mostra la foto all’ingresso", "La tua nuova base"],
	}
	root.size = Vector2i(640, 360)
	root.content_scale_size = Vector2i(640, 360)
	var item: Array = cases[OS.get_cmdline_user_args()[-1]]
	var mark := Vector3(-1922, 1.48, -810)
	expect(Progress.save_chapter(item[0], mark, item[1]) == OK, "seed persisted stage")
	var world := (load(Progress.WORLD) as PackedScene).instantiate()
	world.settings = world.settings.duplicate()
	world.settings.sound = false
	root.add_child(world)
	current_scene = world
	for i in range(10):
		await physics_frame
	var chapter: Node3D = world.chapter
	if not is_instance_valid(chapter):
		expect(false, "real chapter restored")
		quit(failures)
		return
	expect(chapter.phase == item[0] and chapter.faction == item[1], "reopened exact stage")
	chapter.advance(6., world.hero.global_position, true, false)
	var pin: Vector3 = chapter.pin.global_position
	expect(pin.is_finite() and world.minimap.objective == chapter.pin, "same live pin on reopen")
	for mode: String in ["far-foot", "far-vehicle", "nearby"]:
		var near := mode == "nearby"
		chapter.advance(6., pin if near else pin + Vector3(250,0,0), mode != "far-vehicle", false)
		var brief: PackedStringArray = world.hud.mission_brief
		expect(brief.size() == 3 and brief[0] == item[2] and world.minimap.objective == chapter.pin
			and chapter.pin.global_position.is_equal_approx(pin), mode + " same live location/title/pin")
		if brief.size() == 3:
			expect(brief[2] == (item[3] if near else ""), mode + " unchanged action threshold")
			expect(("Prendi un’auto" in brief[1]) == (mode == "far-foot"), mode + " only suggests car when remote and on foot")
			expect((("Segui l’indicatore" in brief[1]) != near), mode + " distant marker advice")
			expect((item[4] in brief[1]) or (near and item[0] == State.ROBBERY), mode + " persistent context")
			expect("vacanza" not in brief[1] and brief[1].split("\n").size() <= 2, mode + " no spoilers / two lines")
	expect(Progress.read_chapter().stage == item[0] and not world.control.blocked, "preview untouched save and input")
	world.queue_free()
	await process_frame
	quit(failures)
