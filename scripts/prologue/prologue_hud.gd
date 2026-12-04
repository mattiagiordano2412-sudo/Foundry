class_name PrologueHUD
extends SandboxHUD

const MEMORY: Texture2D = preload("res://assets/prologue/joanne_memory.jpg")
const BUTTON_NAMES := {
	&"attack": "ATTACCO", &"heavy": "PESANTE", &"claws": "ARTIGLI",
	&"jump": "SALTO", &"dodge": "SCHIVA", &"rage": "RAGE", &"focus_ability": "FOCUS",
	&"vehicle": "SALI", &"vehicle_brake": "FRENO"
}

enum Mode { OPENING, COMBAT, ON_FOOT, DRIVING }

var mode := Mode.OPENING
var wake_time := 0.0
var objective := ""
var tutorial := ""
var wanted := 0
var searching := false
var blink := false
var car_near := false
var can_retry := false:
	set(value):
		if can_retry != value:
			can_retry = value
			retry_button.disabled = not value
var retry_button: Button
var rage_active := false
var focus_active := false
var car_integrity := 100.0
var speed_kmh := 0


func build_panels() -> void:
	super.build_panels()
	subheading.text = "Prologo in pausa"
	var content := pause_menu.get_child(0)
	row(content, [["Riprova dall’ultimo checkpoint", "prologue_retry"]])
	retry_button = content.get_child(-1).get_child(0) as Button
	retry_button.disabled = true


func layout() -> void:
	super.layout()
	var right := size.x - safe_margin.z
	var bottom := size.y - safe_margin.w
	match mode:
		Mode.OPENING:
			buttons.clear()
		Mode.COMBAT:
			buttons.erase(&"run")
			buttons[&"dodge"] = [Vector2(right-181,bottom-164),39.0]
			buttons[&"rage"] = [Vector2(right-248,bottom-222),36.0]
			buttons[&"focus_ability"] = [Vector2(right-151,bottom-246),36.0]
			if desktop:
				buttons.clear()
		Mode.ON_FOOT:
			buttons.clear()
			if car_near and not desktop:
				buttons[&"vehicle"] = [Vector2(right-82,bottom-83),54.0]
		Mode.DRIVING:
			buttons.clear()
			if not desktop:
				buttons[&"vehicle_brake"] = [Vector2(right-79,bottom-75),52.0]


func update_input(next: Mode, nearby := false) -> void:
	if mode != next or car_near != nearby:
		if mode != next:
			release_all()
		mode = next
		car_near = nearby
		layout()


func _input(event: InputEvent) -> void:
	if mode == Mode.OPENING and not in_pause:
		return
	super._input(event)


func _draw() -> void:
	if input == null:
		return
	var font := get_theme_default_font()
	var anchor := Vector2(safe_margin.x, safe_margin.y)
	if mode == Mode.OPENING:
		draw_opening()
		if not in_pause:
			return
	var card := Rect2(anchor, Vector2(minf(size.x - safe_margin.x - safe_margin.z - 84, 442), 98))
	header_idle.draw(get_canvas_item(), card)
	draw_rect(Rect2(anchor + Vector2(0,13), Vector2(3,27)), ACCENT)
	draw_string(font, anchor + Vector2(15,27), objective, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 26, 19, INK)
	var meter := car_integrity if mode == Mode.DRIVING else health
	var caption := "%d km/h   ·   AUTO" % speed_kmh if mode == Mode.DRIVING else "VITA"
	bar(font, anchor + Vector2(15,49), caption, meter / 100.0, Color("#f39c78"), 160.0)
	if mode == Mode.COMBAT:
		bar(font, anchor + Vector2(15,75), "RAGE", ability_charge.x, Color("#ed8d6a"), 158, rage_active)
		bar(font, anchor + Vector2(196,75), "FOCUS", ability_charge.y, Color("#85bcea"), 158, focus_active)
	if wanted > 0:
		draw_wanted(font, anchor + Vector2(card.size.x - 137,52))
	draw_pause()
	if in_pause:
		return
	var tip := ability_hint if mode == Mode.COMBAT and not ability_hint.is_empty() else tutorial
	if not tip.is_empty():
		var p := Vector2(size.x * .5, size.y * .61)
		var width := minf(size.x - 48, font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 42)
		header_idle.draw(get_canvas_item(), Rect2(p - Vector2(width * .5,26), Vector2(width,42)))
		center_text(font, tip, p, 18, INK)
	if desktop:
		var hint := "WASD · Spazio freno" if mode == Mode.DRIVING else "WASD · Mouse"
		if mode == Mode.COMBAT:
			hint += "  ·  Clic attacca  ·  C schiva  ·  Q artigli  ·  R Rage  ·  F Focus"
		center_text(font, hint, Vector2(size.x * .5,size.y-safe_margin.w), 13, MUTED)
	else:
		draw_touch(font)


func draw_opening() -> void:
	var veil := 1.0 - smoothstep(.96, 2.19, wake_time)
	draw_rect(Rect2(Vector2.ZERO, size), Color(.025,.027,.046,veil))
	var memory := smoothstep(.25,.43,wake_time) * (1.0-smoothstep(.70,1.02,wake_time))
	if memory > 0.0:
		var scale_to_cover := maxf(size.x / MEMORY.get_width(), size.y / MEMORY.get_height())
		var frame := MEMORY.get_size() * scale_to_cover * (1.0 + .035 * wake_time)
		draw_texture_rect(MEMORY, Rect2((size-frame)*.5,frame), false, Color(1,1,1,memory))
		draw_rect(Rect2(Vector2.ZERO,size), Color(.52,.46,.61,memory * .095))
		var matte := size.y * .092
		draw_rect(Rect2(Vector2.ZERO,Vector2(size.x,matte)),Color(.015,.014,.025,memory))
		draw_rect(Rect2(Vector2(0,size.y-matte),Vector2(size.x,matte)),Color(.015,.014,.025,memory))


func draw_pause() -> void:
	var rect: Rect2 = at[&"pause"]
	header_idle.draw(get_canvas_item(), rect)
	var point := rect.get_center()
	for x in [-4,4]:
		draw_line(point + Vector2(x,-7), point + Vector2(x,7), INK, 2.5, true)


func bar(font: Font, point: Vector2, caption: String, fraction: float, color: Color, width: float, active := false) -> void:
	draw_string(font, point, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color if active else MUTED)
	var track := Rect2(point + Vector2(0,5), Vector2(width,4))
	draw_rect(track, Color("#2a3948"))
	track.size.x *= clampf(fraction, 0.0, 1.0)
	draw_rect(track,color)


func draw_wanted(font: Font, point: Vector2) -> void:
	draw_string(font, point, "TASK FORCE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	for i in 3:
		var p := point + Vector2(8 + i * 22, 18)
		var color := Color("#e9735c") if i < wanted and (not searching or blink) else Color("#52606c")
		draw_circle(p, 6, color, true, -1, true)
	if searching:
		draw_string(font, point + Vector2(0,38), "TI CERCANO", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED)


func draw_touch(font: Font) -> void:
	draw_circle(joy_home,72,GLASS,true,-1,true)
	draw_arc(joy_home,72,0,TAU,48,MUTED,1.3,true)
	draw_circle(joy_home+joy,25,Color(.85,.91,.96,.43),true,-1,true)
	if mode == Mode.DRIVING:
		center_text(font,"GUIDA",joy_home+Vector2(0,97),12,INK)
	for key in buttons:
		var spot: Array = buttons[key]
		var point: Vector2 = spot[0]
		var radius: float = spot[1]
		var on: bool = key in origins.values() or (key == &"claws" and state != ClawRig.State.RETRACTED)
		on = on or (key == &"rage" and rage_active) or (key == &"focus_ability" and focus_active)
		draw_circle(point,radius,Color("#5e493a") if on else GLASS,true,-1,true)
		draw_arc(point,radius,0,TAU,48,ACCENT if on else MUTED,1.4,true)
		center_text(font,BUTTON_NAMES[key],point + Vector2(0,4),12,INK)
