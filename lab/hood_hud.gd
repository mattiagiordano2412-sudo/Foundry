extends CanvasLayer

const INK := Color("#f4efe4")
const MUTED := Color("#aab5a8")
const SAGE := Color("#a8d1b3")
const GOLD := Color("#f0bb83")
const PANEL := Color(.075,.11,.105,.91)
const KEYS := {KEY_G: &"use", KEY_SPACE: &"jump", KEY_Q: &"claws", KEY_F: &"focus"}
const SPOTS := {&"use": Vector2(893,463), &"jump": Vector2(820,468),
	&"claws": Vector2(895,390), &"hit": Vector2(814,391), &"focus": Vector2(745,461)}
const NAMES := {&"use": "AZIONE", &"jump": "SALTA", &"claws": "ARTIGLI", &"hit": "COLPISCI", &"focus": "FOCUS"}
const JOY := Vector2(91,447)

var view: Control
var use_touch := false
var held_index := -1
var touch_move := Vector2.ZERO
var actions := {}
var title := ""
var objective := ""
var prompt := ""
var dialogue := []
var can_continue := false
var guidance := false
var claws := false
var target := Vector3.INF
var position_hint := Vector3.ZERO
var notice := ""


func setup() -> void:
	use_touch = OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
	view = Control.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view.draw.connect(draw_frame)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if KEYS.has(event.physical_keycode):
			actions[KEYS[event.physical_keycode]] = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		actions[&"hit"] = true
	elif event is InputEventScreenTouch:
		if not event.pressed:
			if event.index == held_index:
				touch_move = Vector2.ZERO
				held_index = -1
			return
		use_touch = true
		if event.position.distance_to(JOY) < 70.0:
			held_index = event.index
			touch_move = ((event.position-JOY)/42.0).limit_length()
		else:
			for key in SPOTS:
				if event.position.distance_to(SPOTS[key]) <= 35.0:
					actions[key] = true
					break
	elif event is InputEventScreenDrag and event.index == held_index:
		touch_move = ((event.position-JOY)/42.0).limit_length()


func move() -> Vector2:
	var keyboard := Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	return (keyboard+touch_move).limit_length()


func take(key: StringName) -> bool:
	return actions.erase(key)


func refresh() -> void:
	view.queue_redraw()


func card(rect: Rect2, color: Color) -> void:
	var shape := StyleBoxFlat.new()
	shape.bg_color = color
	shape.border_color = Color(.71,.81,.72,.24)
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(10)
	view.draw_style_box(shape,rect)


func word(value: String, at: Vector2, height: int, color: Color) -> void:
	view.draw_string(view.get_theme_default_font(),at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,height,color)


func centered(value: String, at: Vector2, height: int, color: Color) -> void:
	var width := view.get_theme_default_font().get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x
	word(value,at-Vector2(width*.5,0),height,color)


func draw_frame() -> void:
	card(Rect2(24,22,445,82),PANEL)
	view.draw_rect(Rect2(25,41,3,44),SAGE)
	word(title,Vector2(42,54),22,INK)
	word(objective,Vector2(42,82),15,MUTED)
	if target.is_finite():
		draw_minimap()
	if not notice.is_empty():
		centered(notice,Vector2(480,134),15,GOLD)
	if not dialogue.is_empty():
		card(Rect2(184,363,592,92),PANEL)
		centered(dialogue[0],Vector2(480,384),13,GOLD)
		var font := view.get_theme_default_font()
		var rows := font.get_multiline_string_size(dialogue[1],HORIZONTAL_ALIGNMENT_CENTER,554,17)
		view.draw_multiline_string(font,Vector2(203,408),dialogue[1],HORIZONTAL_ALIGNMENT_CENTER,554,17,-1,INK)
		if can_continue:
			centered("Continua" if use_touch else "G  ·  Continua",Vector2(480,maxf(442,411+rows.y)),12,MUTED)
	elif not prompt.is_empty():
		var lead := "" if use_touch else "G  ·  "
		card(Rect2(282,449,396,39),PANEL)
		centered(lead+prompt,Vector2(480,474),16,INK)
	if use_touch:
		view.draw_circle(JOY,52,PANEL,true,-1,true)
		view.draw_arc(JOY,52,0,TAU,48,MUTED,1.3,true)
		view.draw_circle(JOY+touch_move*31,19,SAGE,true,-1,true)
		for key in SPOTS:
			var spot: Vector2 = SPOTS[key]
			var active: bool = key == &"use" and (not prompt.is_empty() or can_continue)
			active = active or key == &"claws" and claws or key == &"focus" and guidance
			view.draw_circle(spot,30,Color("#415d50") if active else PANEL,true,-1,true)
			view.draw_arc(spot,30,0,TAU,36,SAGE if active else MUTED,1.2,true)
			centered(NAMES[key],spot+Vector2(0,4),11,INK)
	else:
		centered("WASD  Movimento     G  Interagisci     Spazio  Salta     Q  Artigli     Clic  Colpisci     F  Focus",
			Vector2(480,521),13,INK)


func draw_minimap() -> void:
	var origin := Vector2(867,90)
	view.draw_circle(origin,49,PANEL,true,-1,true)
	view.draw_arc(origin,49,0,TAU,48,MUTED,1.2,true)
	view.draw_line(origin+Vector2(-32,-12),origin+Vector2(30,-12),Color("#354b44"),7,true)
	view.draw_line(origin+Vector2(12,-36),origin+Vector2(12,37),Color("#354b44"),7,true)
	view.draw_line(origin+Vector2(-31,18),origin+Vector2(34,18),Color("#354b44"),5,true)
	var direction := Vector2(target.x-position_hint.x,target.z-position_hint.z)
	var pick := origin+(direction*2.35).limit_length(39)
	view.draw_circle(origin,4,INK,true,-1,true)
	view.draw_circle(pick,5,GOLD,true,-1,true)
	centered("N",origin+Vector2(0,-29),10,MUTED)
