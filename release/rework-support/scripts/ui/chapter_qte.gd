extends Control
## Canvas-only QTE. Owns touch gestures, never the existing encounter state.
## Mount in a CanvasLayer above the regular HUD. HUD/encounter chooses when to close.
signal action
signal resolved(success: bool)

enum Mode { OFF, TAP_RESCUE, SWIPE_RIGHT }

const C := preload("res://scripts/ui/cemento_theme.gd")
const DEEP := Color(0.06, 0.07, 0.08, 0.90)
const LINE := Color(0.60, 0.61, 0.63)
const TEAL := Color("#73E4D9")
const GOLD := Color("#FFC579")
const RIGHT_OVER_Y := 1.65

var mode := Mode.OFF
var progress := 0.0
var remaining_fraction := 0.0
var remaining_seconds := -1.0
var last_feedback := 0.0
var desktop := false
var swipe_goal := 1
var swipes := 0
var swipe_limit := 1.0
var swipe_remaining := 0.0
var finger := -1
var origin := Vector2.ZERO
var touch_age := 0.0
var mouse_held := false
var mouse_origin := Vector2.ZERO
var suspended := false
var passthrough := Rect2()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	resized.connect(queue_redraw)
	close()

@warning_ignore("shadowed_variable")
func show_rescue(value: float, remaining: float, desktop := false, seconds := -1.0) -> void:
	if mode != Mode.TAP_RESCUE:
		open(Mode.TAP_RESCUE, desktop)
	if value > progress:
		last_feedback = 0.23
	progress = clampf(value, 0.0, 1.0)
	remaining_fraction = clampf(remaining, 0.0, 1.0)
	remaining_seconds = seconds
	queue_redraw()

func begin_swipe(steps: int, seconds: float, use_keyboard := false) -> void:
	open(Mode.SWIPE_RIGHT, use_keyboard)
	swipe_goal = maxi(1, steps)
	swipes = 0
	swipe_limit = maxf(0.1, seconds)
	swipe_remaining = swipe_limit
	progress = 0.0
	remaining_fraction = 1.0
	remaining_seconds = swipe_remaining
	queue_redraw()

func open(next: Mode, use_keyboard: bool) -> void:
	mode = next
	suspended = false
	desktop = use_keyboard
	progress = 0.0
	last_feedback = 0.0
	finger = -1
	mouse_held = false
	show()
	set_process(true)
	set_process_input(true)

func close() -> void:
	mode = Mode.OFF
	suspended = false
	finger = -1
	mouse_held = false
	hide()
	set_process(false)
	set_process_input(false)

func advance_swipe(delta: float) -> void:
	if mode != Mode.SWIPE_RIGHT or suspended:
		return
	swipe_remaining = maxf(0.0, swipe_remaining - maxf(delta, 0.0))
	remaining_fraction = swipe_remaining / swipe_limit
	remaining_seconds = swipe_remaining
	if swipe_remaining <= 0.0:
		finish(false)
	queue_redraw()

## Pause a swipe without burning its timer. Do not retain a finger over suspend.
func set_suspended(value: bool) -> void:
	if mode == Mode.OFF or value == suspended:
		return
	suspended = value
	finger = -1
	mouse_held = false
	visible = not value
	set_process(not value)
	set_process_input(not value)

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		finger = -1
		mouse_held = false

func finish(success: bool) -> void:
	close()
	resolved.emit(success)

func _process(delta: float) -> void:
	touch_age += delta
	if last_feedback > 0.0:
		last_feedback = maxf(last_feedback - delta, 0.0)
		queue_redraw()

func accepts_swipe(displacement: Vector2, seconds: float) -> bool:
	var min_x := clampf(size.x * 0.076, 42.0, 105.0)
	return seconds <= 0.82 and displacement.x >= min_x and displacement.x >= absf(displacement.y) * RIGHT_OVER_Y

func credit() -> void:
	if mode == Mode.TAP_RESCUE:
		action.emit()
		return
	if mode != Mode.SWIPE_RIGHT or swipe_remaining <= 0.0:
		return
	swipes += 1
	last_feedback = 0.23
	progress = clampf(float(swipes) / swipe_goal, 0.0, 1.0)
	queue_redraw()
	if swipes >= swipe_goal:
		finish(true)

func _input(event: InputEvent) -> void:
	if mode == Mode.OFF or not is_visible_in_tree():
		return
	var viewport := get_viewport()
	if event is InputEventKey:
		var allowed: bool = event.physical_keycode in [KEY_G, KEY_SPACE] if mode == Mode.TAP_RESCUE else event.physical_keycode == KEY_RIGHT
		if allowed:
			if event.pressed and not event.echo:
				credit()
			viewport.set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		if event.canceled:
			if event.index == finger:
				finger = -1
			viewport.set_input_as_handled()
			return
		if event.pressed:
			if passthrough.has_point(event.position):
				return
			if finger == -1:
				finger = event.index
				origin = event.position
				touch_age = 0.0
		elif event.index == finger:
			finger = -1
			var motion: Vector2 = event.position - origin
			if (mode == Mode.TAP_RESCUE and motion.length() <= maxf(24.0, size.x * .029) and touch_age < .60) or (mode == Mode.SWIPE_RIGHT and accepts_swipe(motion, touch_age)):
				credit()
		viewport.set_input_as_handled()
	elif event is InputEventScreenDrag:
		viewport.set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not mouse_held and passthrough.has_point(event.position):
			return
		viewport.set_input_as_handled()
		if event.device == InputEvent.DEVICE_ID_EMULATION or not desktop:
			return
		if event.pressed:
			mouse_held = true
			mouse_origin = event.position
			touch_age = 0.0
		elif mouse_held:
			mouse_held = false
			var movement: Vector2 = event.position - mouse_origin
			if (mode == Mode.TAP_RESCUE and movement.length() < 24.0 and touch_age < .60) or (mode == Mode.SWIPE_RIGHT and accepts_swipe(movement, touch_age)):
				credit()

func _draw() -> void:
	if mode == Mode.OFF:
		return
	var scale_ui := clampf(minf(size.x / 1100.0, size.y / 620.0), 0.52, 1.60)
	var center := Vector2(size.x * .50, size.y * .57)
	var main_radius := 57.0 * scale_ui
	var timer_radius := 73.0 * scale_ui
	var accent := TEAL if mode == Mode.SWIPE_RIGHT else C.ACCENT
	var urgent := GOLD.lerp(C.ACCENT, 1.0 - clampf(remaining_fraction * 2.0, 0.0, 1.0))
	var pi2 := PI * 2.0
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.045, 0.06, 0.32))
	var edge := size.y * .21
	var shadow := Color(.025, .027, .033, .56)
	var clear_shadow := Color(.025, .027, .033, 0.0)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, edge), Vector2(0, edge)]),
		PackedColorArray([shadow, shadow, clear_shadow, clear_shadow]))
	draw_polygon(PackedVector2Array([Vector2(0, size.y - edge), Vector2(size.x, size.y - edge), size, Vector2(0, size.y)]),
		PackedColorArray([clear_shadow, clear_shadow, shadow, shadow]))
	draw_circle(center, main_radius - 9.0 * scale_ui, DEEP, true, -1.0, true)
	draw_arc(center, timer_radius, -PI * .5, PI * 1.5, 96, Color(LINE, .44), maxf(1, 2.0 * scale_ui), true)
	draw_arc(center, main_radius, -PI * .5, PI * 1.5, 96, Color(LINE, .71), 7.0 * scale_ui, true)
	if remaining_fraction > .0:
		draw_arc(center, timer_radius, -PI * .5, -PI * .5 + remaining_fraction * pi2, 96, urgent, 3.8 * scale_ui, true)
	if progress > .0:
		draw_arc(center, main_radius, -PI * .5, -PI * .5 + progress * pi2, 96, accent, 7.0 * scale_ui, true)
	if last_feedback > 0.0:
		draw_arc(center, main_radius + 7.0 * scale_ui, .0, pi2, 96, Color(accent, last_feedback * 2.4), 2.0 * scale_ui, true)
	if mode == Mode.SWIPE_RIGHT:
		for i in 2:
			var p := center + Vector2((-15.0 + 19.0 * i) * scale_ui, 0.0)
			draw_polyline(PackedVector2Array([p + Vector2(-7, -13) * scale_ui, p + Vector2(6, 0) * scale_ui, p + Vector2(-7, 13) * scale_ui]), C.INK if i == 1 else accent, 4.0 * scale_ui, true)
	else:
		var tap_center := center + Vector2(0.0, -2.0 * scale_ui)
		draw_circle(tap_center, 10.0 * scale_ui, C.INK, true, -1.0, true)
		draw_arc(tap_center, 22.0 * scale_ui, -.24 * PI, .97 * PI, 38, accent, 3.0 * scale_ui, true)
		draw_arc(tap_center, 22.0 * scale_ui, 1.12 * PI, 1.69 * PI, 24, accent, 3.0 * scale_ui, true)
	var heading := "RIBALTA" if mode == Mode.SWIPE_RIGHT else "TIENI LA PRESA"
	var helper := ("PREMI → RIPETUTAMENTE" if desktop else "SCORRI A DESTRA PIÙ VOLTE") if mode == Mode.SWIPE_RIGHT else ("PREMI G RAPIDAMENTE" if desktop else "TOCCA RAPIDAMENTE LO SCHERMO")
	_text(C.DISPLAY, heading, Vector2(size.x * .5, center.y - 94.0 * scale_ui), roundi(49.0 * scale_ui), C.INK)
	_text(C.BODY, helper, Vector2(size.x * .5, center.y + 104.0 * scale_ui), roundi(21.0 * scale_ui), C.INK)
	var w := minf(size.x * .58, 510.0 * scale_ui)
	var track := Rect2(center.x - w * .5, center.y + 119.0 * scale_ui, w, 4.0 * scale_ui)
	draw_rect(track, Color(LINE, .64))
	draw_rect(Rect2(track.position, Vector2(w * remaining_fraction, track.size.y)), urgent)
	var time_label := "%.1f s" % remaining_seconds if remaining_seconds >= 0.0 else "%d%%" % roundi(remaining_fraction * 100.0)
	_text(C.BODY, time_label, Vector2(size.x * .5, center.y + 147.0 * scale_ui), roundi(17.0 * scale_ui), urgent)

func _text(font: Font, value: String, baseline: Vector2, px: int, color: Color) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var point := baseline - Vector2(width * .5, .0)
	draw_string_outline(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0.022, 0.025, 0.03, .92))
	draw_string(font, point, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)
