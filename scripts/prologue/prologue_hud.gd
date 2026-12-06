class_name PrologueHUD
extends SandboxHUD

const StoryTheme := preload("res://scripts/ui/cemento_theme.gd")
const Subtitles := preload("res://scripts/ui/cemento_subtitles.gd")
const Tutorial := preload("res://scripts/prologue/tutorial_overlay.gd")
const LIDS := preload("res://assets/prologue/eyelids.gdshader")
enum Mode { OPENING, EXPLORE, COMBAT, ON_FOOT, DRIVING, STATION_DRIVING, PLATFORM, END }

var mode := Mode.OPENING
var objective := ""
var wanted := 0
var searching := false
var blink := false
var photo_near := false
var can_retry := false:
	set(value):
		can_retry = value
		if is_instance_valid(retry_button):
			retry_button.disabled = not value
var retry_button: Button
var overlay := Tutorial.new()
var subtitles := Subtitles.new()
var objective_plate: StyleBoxFlat
var completion_plate: StyleBoxFlat
var eyelids := ColorRect.new()
var subject_hint := Rect2()
var current_tip := ""
var current_word := ""
var current_action := &""
var end_opacity := 0.0
var cinematic := false
var letterbox := 0.0:
	set(value):
		if not is_equal_approx(letterbox,value):
			letterbox = value
			if is_instance_valid(subtitles):
				subtitles.set_layout(safe_margin,_subtitle_clearance())
var near_train := false

func build_panels() -> void:
	super.build_panels()
	objective_plate = StoryTheme.plate(Color("#202124eb"),Color("#46474a"),4)
	completion_plate = StoryTheme.plate(StoryTheme.PANEL,Color("#46474a"),4)
	var content := pause_menu.get_child(0)
	row(content, [["Riprova dall’ultimo checkpoint", "prologue_retry"]])
	retry_button = content.get_child(-1).get_child(0) as Button
	retry_button.disabled = not can_retry
	row(content, [["Salta il prologo", "skip_prologue"]])
	eyelids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eyelids.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = LIDS
	eyelids.material = material
	add_child(eyelids)
	add_child(overlay)
	add_child(subtitles)
	move_child(pause_menu,-1)

func set_lids(openness: float, haze: float) -> void:
	eyelids.visible = openness<.999 or haze>.04
	eyelids.material.set_shader_parameter("opening",openness)
	eyelids.material.set_shader_parameter("blur",haze)

func layout() -> void:
	super.layout()
	if input==null or menu==null:
		return
	var right := size.x-safe_margin.z
	var bottom := size.y-safe_margin.w
	match mode:
		Mode.OPENING, Mode.END:
			buttons.clear()
		Mode.EXPLORE:
			buttons.clear()
			if photo_near:
				buttons[&"vehicle"] = [Vector2(right-72,bottom-295),40.0]
		Mode.PLATFORM:
			buttons.clear()
			if near_train:
				buttons[&"vehicle"] = [Vector2(right-72,bottom-138),48.0]
	update_spotlight()

func set_train_interaction(value: bool) -> void:
	if near_train!=value:
		near_train=value
		layout()

func set_mode(next: Mode, collectible := false) -> void:
	if mode!=next or photo_near!=collectible:
		if mode!=next:
			release_all()
		mode = next
		photo_near = collectible
		layout()

func hint(message := "",word := "",action := &"",subject := Rect2()) -> void:
	current_tip = message
	current_word = word
	current_action = action
	subject_hint = subject
	update_spotlight()

func update_spotlight() -> void:
	var focus := Rect2()
	if current_action==&"subject":
		focus = subject_hint
	elif current_action==&"look" and not desktop:
		focus = Rect2(size.x*.57,size.y*.21,size.x*.35,size.y*.56)
	elif current_action==&"stick" and not desktop:
		focus = Rect2(joy_home-Vector2.ONE*78,Vector2.ONE*156)
	elif not desktop and buttons.has(current_action):
		var spot: Array = buttons[current_action]
		var radius: float = spot[1]+6.0
		focus = Rect2(spot[0]-Vector2.ONE*radius,Vector2.ONE*2.0*radius)
	overlay.show_hint("" if in_pause else current_tip,current_word,focus,safe_margin)
	subtitles.set_layout(safe_margin,_subtitle_clearance())

func _subtitle_clearance() -> float:
	var clearance := size.y*.082*letterbox
	return maxf(clearance,0.0 if current_tip.is_empty() else 60.0)

func set_subtitle(line: String,speaker := "") -> void:
	subtitles.set_line(line,speaker)
	subtitles.set_layout(safe_margin,_subtitle_clearance())

func clear_subtitle() -> void:
	subtitles.set_line("")

func show_panels(admin: bool,paused: bool) -> void:
	super.show_panels(admin,paused)
	subtitles.set_suppressed(admin or paused)
	update_spotlight()

func _input(event: InputEvent) -> void:
	if cinematic and not in_pause:
		return
	if mode==Mode.END and not in_pause:
		if event is InputEventScreenTouch and event.pressed or event is InputEventKey and event.pressed and event.physical_keycode==KEY_ENTER or event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			command.emit("prologue_leave")
			get_viewport().set_input_as_handled()
		return
	super._input(event)

func _draw() -> void:
	if input==null or not at.has(&"pause"):
		return
	var font := StoryTheme.BODY
	var display := StoryTheme.DISPLAY
	if mode==Mode.END and not in_pause:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.035,.035,.04,end_opacity*.92))
		if end_opacity>.45:
			var usable := Vector2(maxf(1.0,size.x-safe_margin.x-safe_margin.z),maxf(1.0,size.y-safe_margin.y-safe_margin.w))
			var center := Vector2(safe_margin.x,safe_margin.y)+usable*.5
			var width := minf(420.0,usable.x)
			var card := Rect2(center-Vector2(width*.5,55),Vector2(width,110))
			draw_style_box(completion_plate,card)
			draw_rect(Rect2(card.position+Vector2(7,12),Vector2(2,card.size.y-24)),StoryTheme.RED)
			center_text(display,"PROLOGO COMPLETATO",center-Vector2(0,4),33,StoryTheme.INK)
			center_text(font,"Tocca per tornare all’isola" if not desktop else "Invio per tornare all’isola",center+Vector2(0,25),16,StoryTheme.MUTED)
		return
	if letterbox>.0 and not in_pause:
		var height := size.y*.082*letterbox
		draw_rect(Rect2(0,0,size.x,height),Color("#0b0b0d"))
		draw_rect(Rect2(0,size.y-height,size.x,height),Color("#0b0b0d"))
	if cinematic and not in_pause:
		return
	var anchor := Vector2(safe_margin.x,safe_margin.y)
	var pause_center: Vector2 = at[&"pause"].get_center()
	header_idle.draw(get_canvas_item(),at[&"pause"])
	draw_symbol(pause_center,&"play" if in_pause else &"pause",20.0,StoryTheme.INK)
	var y := 0.0
	if not objective.is_empty():
		var descriptor := "OBIETTIVO"
		var subtitle := vehicle_label if mode in [Mode.DRIVING,Mode.STATION_DRIVING] else ""
		var width := maxf(display.get_string_size(objective,HORIZONTAL_ALIGNMENT_LEFT,-1,26).x,
			font.get_string_size(subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+32.0
		width = clampf(width,124.0,maxf(124.0,(at[&"pause"] as Rect2).position.x-safe_margin.x-10.0))
		var height := 55.0 if subtitle.is_empty() else 73.0
		draw_style_box(objective_plate,Rect2(anchor,Vector2(width,height)))
		draw_rect(Rect2(anchor+Vector2(5,8),Vector2(2,height-16)),StoryTheme.RED)
		draw_string(font,anchor+Vector2(16,19),descriptor,HORIZONTAL_ALIGNMENT_LEFT,-1,12,StoryTheme.MUTED)
		draw_string(display,anchor+Vector2(16,43),objective,HORIZONTAL_ALIGNMENT_LEFT,width-26.0,26,StoryTheme.INK)
		if not subtitle.is_empty():
			draw_string(font,anchor+Vector2(16,63),subtitle,HORIZONTAL_ALIGNMENT_LEFT,width-26.0,14,StoryTheme.MUTED)
		y = height+7.0
	if mode==Mode.COMBAT:
		var meters := anchor+Vector2(0,y)
		draw_style_box(objective_plate,Rect2(meters,Vector2(211,57)))
		draw_rect(Rect2(meters+Vector2(9,8),Vector2(193,4)),StoryTheme.PANEL.lightened(.20))
		draw_rect(Rect2(meters+Vector2(9,8),Vector2(193*clampf(health/100.0,0.0,1.0),4)),StoryTheme.ACCENT)
		draw_story_meter(font,meters+Vector2(9,33),"RAGE",ability_charge.x,StoryTheme.ACCENT)
		draw_story_meter(font,meters+Vector2(111,33),"FOCUS",ability_charge.y,StoryTheme.FOCUS)
		y += 64.0
	if wanted>0:
		var badge := anchor+Vector2(0,y)
		var width := 217.0 if searching else 151.0
		draw_style_box(objective_plate,Rect2(badge,Vector2(width,34)))
		draw_string(font,badge+Vector2(10,22),"TASK FORCE",HORIZONTAL_ALIGNMENT_LEFT,-1,12,StoryTheme.INK)
		for i in 3:
			var lit := i<wanted and (not searching or blink)
			draw_circle(badge+Vector2(104+i*15,17),4.5,StoryTheme.ACCENT if lit else StoryTheme.PANEL.lightened(.35),true,-1.0,true)
		if searching:
			draw_string(font,badge+Vector2(151,21),"TI CERCANO",HORIZONTAL_ALIGNMENT_LEFT,-1,10,StoryTheme.MUTED)
	if desktop or in_pause or mode==Mode.OPENING:
		return
	draw_touch_controls(font,"FOTO" if photo_near else ("PRESA" if near_train and mode==Mode.PLATFORM else ""))

func draw_story_meter(font: Font,point: Vector2,title: String,charge: float,tint: Color) -> void:
	draw_string(font,point,title,HORIZONTAL_ALIGNMENT_LEFT,-1,12,StoryTheme.INK)
	draw_rect(Rect2(point+Vector2(0,6),Vector2(91,4)),StoryTheme.PANEL.lightened(.2))
	draw_rect(Rect2(point+Vector2(0,6),Vector2(91*clampf(charge,0.0,1.0),4)),tint)
