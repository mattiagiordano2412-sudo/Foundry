extends SceneTree
const C := preload("res://scripts/ui/cemento_theme.gd")
const Options := preload("res://scripts/ui/game_options.gd")
var failures:=0
func _initialize() -> void: run.call_deferred()
func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	failures+=int(not ok)
func run() -> void:
	root.size=Vector2i(1280,720)
	root.content_scale_size=Vector2i(1280,720)
	change_scene_to_file("res://scenes/story/cemento_main_menu.tscn")
	await scene_changed
	await process_frame
	var menu:=current_scene
	expect(menu.theme.default_font==C.BODY,"Cemento menu uses bundled Plex Sans")
	expect(menu.get_node("CementoBackdrop").texture.resource_path.ends_with("title_backdrop.webp"),"uses the ImageGen backdrop texture")
	expect(menu.list.get_node("Continue").get_theme_stylebox(&"normal").bg_color==C.RED,"main action uses signal red")
	expect(menu.list.get_node("Continue").icon.resource_path.ends_with("play.png"),"main button uses imported PNG rather than a code icon")
	menu.list.get_node("Settings").pressed.emit()
	expect(menu.settings.visible and not menu.list.visible,"settings switch real panels")
	var saved:=Options.volume()
	menu.volume_slider.value=47.0
	expect(menu.volume_text.text=="47%" and is_equal_approx(AudioServer.get_bus_volume_db(0),linear_to_db(.47)),
		"volume applies to game's real audio bus")
	menu.close_settings()
	expect(is_equal_approx(Options.volume(),.47) and menu.list.visible,"volume choice persists from settings")
	Options.apply_volume(saved)
	Options.save_volume(saved)
	expect(menu.confirm.theme.default_font==C.BODY,"native confirmation shares the same theme")
	expect(menu.shell.get_global_rect().size.x<380,"landscape menu panel remains compact")
	print("CEMENTO_MENU_TEST failures=",failures)
	quit(failures)
