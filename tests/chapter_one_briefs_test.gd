extends SceneTree
const Briefs := preload("res://scripts/story/chapter_one_briefs.gd")
const Cemento := preload("res://scripts/ui/cemento_theme.gd")
const HUD := preload("res://scripts/input/mobile_hud.gd")
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "), label)
	failures += int(not ok)

func run() -> void:
	var hud := HUD.new()
	hud.size = Vector2(640, 360)
	var width := hud.mission_card().size.x - 24.0
	hud.free()
	var details := {
		"CRASH": Briefs.crash,
		"ROBBERY": Briefs.robbery,
		"RETURN": Briefs.motel_return,
		"BASE": func(nearby: bool, distance: float, foot: bool): return Briefs.base(nearby, distance, foot, false),
	}
	for stage: String in details:
		var detail: Callable = details[stage]
		var close: String = detail.call(true, 2.0, true)
		var walk: String = detail.call(false, 40.0, true)
		var far: String = detail.call(false, 250.0, true)
		var driving: String = detail.call(false, 250.0, false)
		expect("Prendi un’auto" in far and "Segui l’indicatore" in far and "Prendi" not in driving
			and "Prendi" not in close and "Prendi" not in walk, stage + " selects useful travel guidance")
		for copy: String in [close, walk, far, driving]:
			check_detail(stage, copy, width)
	for title in ["Il cartellone", "Pine Fuel", "Mercato del Ponte", "Oasis Motel", "Base di Duke", "Magazzino dei Servizi"]:
		var pixels := Cemento.DISPLAY.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		expect(pixels <= width, "%s title %.1f / %.1f px" % [title, pixels, width])
	var waiting := Briefs.base(true, 2.0, true, true)
	check_detail("BASE waiting", waiting, width)
	expect("Intervento filmato. Torna all’Oasis." in Briefs.motel_return(false, 250.0, true), "RETURN preserves context after reload")
	expect("MaxiCorp" in Briefs.robbery(false, 250.0, true), "ROBBERY preserves the lead")
	expect("Joanne" not in Briefs.base(false, 250.0, true, false) and "vacanza" not in waiting, "BASE does not disclose the lead")
	quit(failures)

func check_detail(label: String, copy: String, width: float) -> void:
	var text := TextParagraph.new()
	text.width = width
	text.add_string(copy, Cemento.BODY, 15)
	var widest := 0.0
	for index in text.get_line_count():
		widest = maxf(widest, text.get_line_size(index).x)
	expect(text.get_line_count() <= 2 and widest <= width,
		"%s detail %d lines, %.1f / %.1f px" % [label, text.get_line_count(), widest, width])
