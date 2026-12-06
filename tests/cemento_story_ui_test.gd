extends SceneTree

const StoryHUD := preload("res://scripts/prologue/prologue_hud.gd")
const Controls := preload("res://scripts/input/game_input.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool,message: String) -> void:
	print(("PASS " if value else "FAIL ")+message)
	failures += int(not value)

func run() -> void:
	var surface := Control.new()
	surface.size = Vector2(940,440)
	root.add_child(surface)
	var input := Controls.new()
	surface.add_child(input)
	input.desktop = false
	var hud := StoryHUD.new()
	hud.offer_prologue = false
	surface.add_child(hud)
	hud.setup(input,false,true,null,0)
	hud.measured_screen = Vector2i(940,440)
	hud.measured_safe = Rect2i(50,22,845,382)
	hud.layout()
	hud.set_mode(StoryHUD.Mode.EXPLORE,true)
	hud.hint("Raccogli la foto","foto",&"vehicle")
	await process_frame
	expect(hud.buttons.has(&"vehicle") and hud.overlay.focus.has_area(),"photo control survives and retains its lesson spotlight")
	expect(not hud.subtitles.visible,"no invented prologue dialogue on initialization")
	hud.set_subtitle("Una riga di prova con abbastanza caratteri per verificare la posizione nella zona sicura e i sottotitoli multilinea.","Speaker di prova")
	await process_frame
	await process_frame
	var rect := hud.subtitles.get_rect()
	expect(hud.subtitles.visible and hud.subtitles.speaker_label.visible,"authored lines can include a speaker")
	expect(rect.position.x>=hud.safe_margin.x and rect.end.x<=hud.size.x-hud.safe_margin.z
		and rect.end.y<hud.size.y-hud.safe_margin.w-53.0,"long subtitle stays inside safe area above tutorial")
	hud.show_panels(false,true)
	expect(not hud.subtitles.visible and hud.overlay.caption.is_empty(),"pause hides noninteractive story overlays")
	hud.show_panels(false,false)
	expect(hud.subtitles.visible and not hud.overlay.caption.is_empty(),"resume restores overlays without losing text")
	hud.clear_subtitle()
	expect(not hud.subtitles.visible,"clearing subtitle removes its whole plate")
	hud.set_mode(StoryHUD.Mode.PLATFORM)
	hud.set_train_interaction(true)
	expect(hud.buttons.has(&"vehicle"),"train interaction remains available on touch")
	quit(failures)
