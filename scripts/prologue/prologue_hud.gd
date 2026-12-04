class_name PrologueHUD
extends SandboxHUD

const Tutorial := preload("res://scripts/prologue/tutorial_overlay.gd")
const LIDS := preload("res://assets/prologue/eyelids.gdshader")
const NAMES := {
	&"attack": "ATTACCO", &"heavy": "PESANTE", &"claws": "ARTIGLI",
	&"jump": "SALTO", &"dodge": "SCHIVA", &"rage": "RAGE", &"focus_ability": "FOCUS",
	&"vehicle": "SALI", &"vehicle_brake": "FRENO"
}
enum Mode { OPENING, EXPLORE, COMBAT, ON_FOOT, DRIVING, END }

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
var eyelids := ColorRect.new()
var subject_hint := Rect2()
var current_tip := ""
var current_word := ""
var current_action := &""
var end_opacity := 0.0
var cinematic := false

func build_panels() -> void:
	super.build_panels()
	var content := pause_menu.get_child(0)
	row(content, [["Riprova dall’ultimo checkpoint", "prologue_retry"]])
	retry_button = content.get_child(-1).get_child(0) as Button
	retry_button.disabled = not can_retry
	eyelids.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eyelids.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var material := ShaderMaterial.new()
	material.shader = LIDS
	eyelids.material = material
	add_child(eyelids)
	add_child(overlay)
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
				buttons[&"vehicle"] = [Vector2(right-83,bottom-82),46.0]
		Mode.COMBAT:
			buttons.erase(&"run")
			buttons[&"dodge"] = [Vector2(right-181,bottom-164),36.0]
		Mode.ON_FOOT:
			buttons.clear()
			if can_board:
				buttons[&"vehicle"] = [Vector2(right-82,bottom-83),49.0]
		Mode.DRIVING:
			buttons.erase(&"vehicle")
	update_spotlight()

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
	overlay.show_hint("" if in_pause else current_tip,current_word,focus,safe_margin.w+15.0)

func _input(event: InputEvent) -> void:
	if mode==Mode.END and not in_pause:
		if event is InputEventScreenTouch and event.pressed or event is InputEventKey and event.pressed and event.physical_keycode==KEY_ENTER or event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			command.emit("prologue_leave")
			get_viewport().set_input_as_handled()
		return
	super._input(event)

func _draw() -> void:
	if input==null:
		return
	var font := get_theme_default_font()
	if mode==Mode.END and not in_pause:
		draw_rect(Rect2(Vector2.ZERO,size),Color(.015,.021,.029,end_opacity*.92))
		if end_opacity>.45:
			center_text(font,"Prologo completato",size*.5-Vector2(0,10),30,INK)
			center_text(font,"Tocca per tornare all’isola" if not desktop else "Invio per tornare all’isola",size*.5+Vector2(0,31),15,MUTED)
		return
	if cinematic and not in_pause:
		var height := size.y*.073
		draw_rect(Rect2(0,0,size.x,height),Color("#0b0d13"))
		draw_rect(Rect2(0,size.y-height,size.x,height),Color("#0b0d13"))
		return
	var anchor := Vector2(safe_margin.x,safe_margin.y)
	var pause_center: Vector2 = at[&"pause"].get_center()
	header_idle.draw(get_canvas_item(),at[&"pause"])
	for x in [-4,4]:
		draw_line(pause_center+Vector2(x,-7),pause_center+Vector2(x,7),INK,2.1,true)
	if not objective.is_empty():
		draw_string(font,anchor+Vector2(0,18),objective,HORIZONTAL_ALIGNMENT_LEFT,-1,17,INK)
	if mode==Mode.COMBAT:
		draw_rect(Rect2(anchor+Vector2(0,34),Vector2(108,4)),Color("#30424e"))
		draw_rect(Rect2(anchor+Vector2(0,34),Vector2(108*health/100.0,4)),Color("#e79a77"))
		draw_ability_bar(font,anchor+Vector2(0,48),"RAGE",ability_charge.x,RAGE_COLOR)
		draw_ability_bar(font,anchor+Vector2(105,48),"FOCUS",ability_charge.y,FOCUS_COLOR)
	elif mode==Mode.DRIVING and not vehicle_label.is_empty():
		draw_string(font,anchor+Vector2(0,40),vehicle_label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,MUTED)
	if wanted>0:
		draw_string(font,anchor+Vector2(0,68),"TASK FORCE",HORIZONTAL_ALIGNMENT_LEFT,-1,12,INK)
		for i in 3:
			var lit := i<wanted and (not searching or blink)
			draw_circle(anchor+Vector2(7+i*19,82),5.0,Color("#ff8b67") if lit else Color("#515d6a"))
		if searching:
			draw_string(font,anchor+Vector2(0,106),"TI CERCANO",HORIZONTAL_ALIGNMENT_LEFT,-1,12,MUTED)
	if desktop or in_pause or mode==Mode.OPENING:
		return
	draw_circle(joy_home,72,GLASS)
	draw_arc(joy_home,72,0,TAU,48,MUTED,1.3,true)
	draw_circle(joy_home+joy,25,Color(.85,.91,.96,.43))
	for action in buttons:
		var spot: Array = buttons[action]
		var center: Vector2 = spot[0]
		var radius: float = spot[1]
		var active: bool = action in origins.values()
		draw_circle(center,radius,Color("#6b513c") if active else GLASS)
		draw_arc(center,radius,0,TAU,36,ACCENT if active else MUTED,1.3,true)
		var caption: String = "FOTO" if photo_near and action==&"vehicle" else NAMES[action]
		center_text(font,caption,center+Vector2(0,4),11,INK)
