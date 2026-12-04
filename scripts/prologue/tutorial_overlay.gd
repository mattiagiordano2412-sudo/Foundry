extends Control
## Screen-space prompt and spotlight shared by action-driven lessons.

var caption := ""
var keyword := ""
var focus := Rect2()
var bottom_margin := 31.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func show_hint(message := "",word := "",region := Rect2(),margin := 31.0) -> void:
	if message==caption and word==keyword and focus==region and margin==bottom_margin:
		return
	caption = message
	keyword = word
	focus = region
	bottom_margin = margin
	queue_redraw()

func _draw() -> void:
	if caption.is_empty():
		return
	var tint := Color(.014,.019,.027,.29)
	var view := Rect2(Vector2.ZERO,size)
	var cut := focus.intersection(view)
	if cut.has_area():
		draw_rect(Rect2(0,0,size.x,cut.position.y),tint)
		draw_rect(Rect2(0,cut.end.y,size.x,size.y-cut.end.y),tint)
		draw_rect(Rect2(0,cut.position.y,cut.position.x,cut.size.y),tint)
		draw_rect(Rect2(cut.end.x,cut.position.y,size.x-cut.end.x,cut.size.y),tint)
		draw_rect(cut,Color("#f4cd85a0"),false,1.3)
	else:
		draw_rect(view,tint)
	var font := get_theme_default_font()
	var scale_value := clampf(size.y*.032,15.0,23.0)
	var body_size := roundi(scale_value)
	var index := caption.find(keyword) if not keyword.is_empty() else -1
	var parts := [caption] if index<0 else [caption.left(index),keyword,caption.substr(index+keyword.length())]
	var width := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size).x
	var point := Vector2((size.x-width)*.5,size.y-bottom_margin)
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#171d26dd")
	background.set_corner_radius_all(7)
	draw_style_box(background,Rect2(point-Vector2(13,body_size+3),Vector2(width+26,body_size+12)))
	for part: String in parts:
		draw_string(font,point,part,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size,Color("#ffd38b") if part==keyword else Color("#f7f3ed"))
		point.x += font.get_string_size(part,HORIZONTAL_ALIGNMENT_LEFT,-1,body_size).x
