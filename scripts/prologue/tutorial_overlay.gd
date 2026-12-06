extends Control
## Screen-space prompt and spotlight shared by action-driven lessons.

const Cemento := preload("res://scripts/ui/cemento_theme.gd")

var caption := ""
var keyword := ""
var focus := Rect2()
var safe_margin := Vector4(24,22,24,24)
var prompt_plate: StyleBoxFlat
var focus_rim: StyleBoxFlat

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prompt_plate = Cemento.plate(Color("#202124f5"),Color("#46474a"),4)
	focus_rim = Cemento.plate(Color.TRANSPARENT,Cemento.FOCUS,6)
	resized.connect(queue_redraw)

func show_hint(message := "",word := "",region := Rect2(),margin := Vector4(24,22,24,24)) -> void:
	if message==caption and word==keyword and focus==region and margin==safe_margin:
		return
	caption = message
	keyword = word
	focus = region
	safe_margin = margin
	queue_redraw()

func _draw() -> void:
	if caption.is_empty() or prompt_plate == null:
		return
	var tint := Color(.045,.047,.05,.22)
	var view := Rect2(Vector2.ZERO,size)
	var cut := focus.intersection(view)
	if cut.has_area():
		draw_rect(Rect2(0,0,size.x,cut.position.y),tint)
		draw_rect(Rect2(0,cut.end.y,size.x,size.y-cut.end.y),tint)
		draw_rect(Rect2(0,cut.position.y,cut.position.x,cut.size.y),tint)
		draw_rect(Rect2(cut.end.x,cut.position.y,size.x-cut.end.x,cut.size.y),tint)
		draw_style_box(focus_rim,cut)
	var font := Cemento.BODY
	var body_size := clampi(roundi(size.y*.032),15,23)
	var available := maxf(1.0,size.x-safe_margin.x-safe_margin.z)
	var limit := maxf(1.0,available-36.0)
	var width := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size).x
	while width>limit and body_size>13:
		body_size -= 1
		width = font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size).x
	var index := caption.find(keyword) if not keyword.is_empty() else -1
	var parts := [caption] if index<0 else [caption.left(index),keyword,caption.substr(index+keyword.length())]
	var panel_width := minf(available,width+32.0)
	var panel_height := font.get_height(body_size)+18.0
	var panel := Rect2(safe_margin.x+(available-panel_width)*.5,size.y-safe_margin.w-panel_height-14.0,panel_width,panel_height)
	draw_style_box(prompt_plate,panel)
	draw_rect(Rect2(panel.position+Vector2(4,6),Vector2(2,panel.size.y-12)),Cemento.RED)
	var point := panel.position+Vector2(16,9+font.get_ascent(body_size))
	for part: String in parts:
		if part.is_empty():
			continue
		var remaining := panel.end.x-point.x-10.0
		if remaining <= 0.0:
			break
		draw_string(font,point,part,HORIZONTAL_ALIGNMENT_LEFT,remaining,body_size,Cemento.ACCENT if part==keyword else Cemento.INK)
		point.x += font.get_string_size(part,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size).x
