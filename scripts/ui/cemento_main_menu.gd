extends Control
const C := preload("res://scripts/ui/cemento_theme.gd")
const Progress := preload("res://scripts/story/prologue_progress.gd")
const Loader := preload("res://scripts/story/island_loading.gd")
const Options := preload("res://scripts/ui/game_options.gd")
const BACKDROP := preload("res://assets/ui/cemento/title_backdrop.webp")
const PLAY := preload("res://assets/ui/cemento/icons/play.png")
const SETTINGS := preload("res://assets/ui/cemento/icons/settings.png")
const BACK := preload("res://assets/ui/cemento/icons/back.png")
var shell: MarginContainer
var list: VBoxContainer
var settings: VBoxContainer
var volume_slider: HSlider
var volume_text: Label
var msg: Label
var confirm: ConfirmationDialog

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	theme=C.build()
	var image:=TextureRect.new()
	image.name="CementoBackdrop"
	image.texture=BACKDROP
	image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(image)
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	shell=MarginContainer.new()
	add_child(shell)
	shell.set_anchor_and_offset(SIDE_LEFT,.075,0)
	shell.set_anchor_and_offset(SIDE_RIGHT,.075,348)
	shell.set_anchor_and_offset(SIDE_TOP,0.0,0)
	shell.set_anchor_and_offset(SIDE_BOTTOM,1.0,0)
	var stack:=VBoxContainer.new()
	stack.alignment=BoxContainer.ALIGNMENT_CENTER
	stack.add_theme_constant_override(&"separation",4)
	shell.add_child(stack)
	var label:=make_label("UNHINGED",104,true)
	stack.add_child(label)
	var rule:=ColorRect.new()
	rule.color=C.RED
	rule.custom_minimum_size=Vector2(45,4)
	rule.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	stack.add_child(rule)
	var space:=Control.new()
	space.custom_minimum_size.y=17
	stack.add_child(space)
	list=VBoxContainer.new()
	stack.add_child(list)
	var resume:=menu_button(list,"Continua",PLAY,true)
	resume.name="Continue"
	resume.pressed.connect(continue_playing)
	var options:=menu_button(list,"Impostazioni",SETTINGS)
	options.name="Settings"
	options.pressed.connect(show_settings)
	var replay:=menu_button(list,"Rigioca il prologo",BACK)
	replay.name="Replay"
	replay.visible=Progress.launch_scene()==Progress.WORLD
	replay.pressed.connect(func():confirm.popup_centered(Vector2i(424,170)))

	settings=VBoxContainer.new()
	settings.visible=false
	stack.add_child(settings)
	var volume_row:=HBoxContainer.new()
	settings.add_child(volume_row)
	var volume_label:=make_label("Volume",19)
	volume_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	volume_row.add_child(volume_label)
	volume_text=make_label("",18)
	volume_row.add_child(volume_text)
	volume_slider=HSlider.new()
	volume_slider.name="MasterVolume"
	volume_slider.min_value=0
	volume_slider.max_value=100
	volume_slider.step=1
	volume_slider.custom_minimum_size.y=42
	settings.add_child(volume_slider)
	volume_slider.value_changed.connect(change_volume)
	volume_slider.value=Options.volume()*100.0
	change_volume(volume_slider.value)
	volume_slider.drag_ended.connect(func(changed: bool):
		if changed: Options.save_volume(volume_slider.value/100.0))
	menu_button(settings,"Indietro",BACK).pressed.connect(close_settings)
	msg=make_label("",15)
	msg.modulate=C.MUTED
	settings.add_child(msg)

	confirm=ConfirmationDialog.new()
	confirm.title="Rigiocare il prologo?"
	confirm.dialog_text="Lo sblocco dell’isola resta salvato."
	confirm.ok_button_text="Rigioca"
	confirm.cancel_button_text="Indietro"
	confirm.theme=theme
	confirm.confirmed.connect(open_prologue)
	add_child(confirm)
	resized.connect(on_resize)
	on_resize()
	resume.grab_focus.call_deferred()

func make_label(copy: String,points: int,headline := false) -> Label:
	var label:=Label.new()
	label.text=copy
	label.add_theme_font_override(&"font",C.DISPLAY if headline else C.BODY)
	label.add_theme_font_size_override(&"font_size",points)
	return label

func menu_button(parent: VBoxContainer,copy: String,glyph: Texture2D,primary := false) -> Button:
	var button:=Button.new()
	button.text=copy
	button.icon=glyph
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.expand_icon=true
	button.add_theme_constant_override(&"icon_max_width",21)
	button.add_theme_constant_override(&"h_separation",15)
	button.add_theme_font_size_override(&"font_size",19)
	button.custom_minimum_size.y=54
	if primary:
		button.add_theme_stylebox_override(&"normal",C.plate(C.RED,C.ACCENT,4,12))
		button.add_theme_stylebox_override(&"hover",C.plate(Color("#D23848"),C.INK,4,12))
	parent.add_child(button)
	return button

func on_resize() -> void:
	var safe:=DisplayServer.get_display_safe_area()
	var screen:=DisplayServer.screen_get_size()
	var safe_fraction:=.0
	if screen.x>0 and safe.size.x>0:
		safe_fraction=clampf(float(safe.position.x)/float(screen.x),0.0,.2)
	var inset:=maxf(.075,safe_fraction+.026)
	shell.set_anchor_and_offset(SIDE_LEFT,inset,0)
	shell.set_anchor_and_offset(SIDE_RIGHT,inset,clampf(size.x*.37,265,350))
	var headline:=shell.get_child(0).get_child(0) as Label
	headline.add_theme_font_size_override(&"font_size",clampi(roundi(size.y*.14),61,103))

func continue_playing() -> void:
	if Progress.launch_scene()==Progress.WORLD:
		Loader.open(get_tree())
	else:
		open_prologue()

func open_prologue() -> void:
	get_tree().paused=false
	get_tree().call_deferred(&"change_scene_to_file",Progress.PROLOGUE)

func show_settings() -> void:
	list.hide()
	settings.show()
	msg.text=""
	volume_slider.grab_focus()

func close_settings() -> void:
	Options.save_volume(volume_slider.value/100.0)
	settings.hide()
	list.show()
	list.get_node("Settings").grab_focus()

func change_volume(level: float) -> void:
	Options.apply_volume(level/100.0)
	volume_text.text="%d%%" % roundi(level)
