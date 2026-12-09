extends Control
## Local fallback while the shared QTE is integrated. One right swipe per touch.
signal finished(success: bool)

const Cemento := preload("res://scripts/ui/cemento_theme.gd")
var total := 4
var accepted := 0
var remaining := 0.0
var window := 1.0
var finger := -1
var start := Vector2.ZERO
var credited := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 45
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func arm(seconds: float, count: int) -> void:
	window = seconds
	remaining = seconds
	total = count
	queue_redraw()

func advance(delta: float) -> void:
	remaining = maxf(0.0, remaining - delta)
	queue_redraw()
	if remaining == 0.0:
		finished.emit(false)

func _input(event: InputEvent) -> void:
	if remaining <= 0.0:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_RIGHT:
		increment()
		get_viewport().set_input_as_handled()
	if event is InputEventScreenTouch:
		if event.pressed and finger < 0:
			finger = event.index
			start = event.position
			credited = false
		elif not event.pressed and event.index == finger:
			finger = -1
	if event is InputEventScreenDrag and event.index == finger and not credited:
		var step: Vector2 = event.position - start
		if step.x >= clampf(size.x * .085, 47.0, 100.0) and step.x > absf(step.y) * 1.55:
			credited = true
			increment()
		get_viewport().set_input_as_handled()

func increment() -> void:
	accepted += 1
	queue_redraw()
	if accepted >= total:
		finished.emit(true)

func _draw() -> void:
	var center := size * Vector2(.5, .47)
	var radius := clampf(size.y * .18, 46.0, 124.0)
	var bars := Rect2(center + Vector2(-radius * 1.52, radius + 24), Vector2(radius * 3.04, 12))
	draw_circle(center, radius, Color("#181a20e8"), true, -1.0, true)
	draw_arc(center, radius, -PI * .5, TAU - PI * .5, 65, Color("#a58887"), 9, true)
	if accepted > 0:
		draw_arc(center, radius, -PI * .5, TAU * float(accepted) / total - PI * .5, 65, Color("#ef4b54"), 10, true)
	else:
		draw_arc(center, radius, -PI * .5, -.8, 24, Color("#ef4b54"), 10, true)
	draw_string(Cemento.DISPLAY, center + Vector2(-radius, -4), "RIBALTA  ››", HORIZONTAL_ALIGNMENT_CENTER, radius * 2, 31, Color("#fff1da"))
	draw_string(Cemento.BODY, center + Vector2(-radius, 19), "Scorri a destra" if DisplayServer.is_touchscreen_available()
		else "Scorri a destra / →", HORIZONTAL_ALIGNMENT_CENTER, radius * 2, 15, Color("#fff1da"))
	draw_rect(bars, Color("#342b30"))
	draw_rect(Rect2(bars.position, Vector2(bars.size.x * remaining / window, bars.size.y)), Color("#eed6b1"))
