extends PanelContainer
## Pass approved dialogue via set_line; an empty line hides the whole caption.

const Cemento := preload("res://scripts/ui/cemento_theme.gd")

var speaker_label := Label.new()
var line_label := Label.new()
var safe_margin := Vector4(24,22,24,24)
var lower_clearance := 0.0
var suppressed := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel",Cemento.plate(Color("#202124f5"),Color("#46474a"),4,12.0))
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation",1)
	add_child(stack)
	for label in [speaker_label,line_label]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(label)
	speaker_label.add_theme_font_override("font",Cemento.DISPLAY)
	speaker_label.add_theme_font_size_override("font_size",19)
	speaker_label.add_theme_color_override("font_color",Cemento.ACCENT)
	line_label.add_theme_font_override("font",Cemento.BODY)
	line_label.add_theme_font_size_override("font_size",19)
	line_label.add_theme_color_override("font_color",Cemento.INK)
	hide()
	(get_parent() as Control).resized.connect(_reflow)
	minimum_size_changed.connect(_reflow)

func set_line(line: String,speaker := "") -> void:
	line_label.text = line
	speaker_label.text = speaker.to_upper()
	speaker_label.visible = not speaker.is_empty()
	visible = not suppressed and not line.strip_edges().is_empty()
	_reflow()

func set_suppressed(next: bool) -> void:
	suppressed = next
	visible = not suppressed and not line_label.text.strip_edges().is_empty()
	_reflow()

func set_layout(safe: Vector4,clearance := 0.0) -> void:
	if safe_margin == safe and lower_clearance == clearance:
		return
	safe_margin = safe
	lower_clearance = clearance
	_reflow()

func _reflow() -> void:
	if not is_inside_tree() or not visible:
		return
	var screen := (get_parent() as Control).size
	var usable := maxf(1.0,screen.x-safe_margin.x-safe_margin.z)
	var text_width := Cemento.BODY.get_string_size(line_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
	var speaker_width := Cemento.DISPLAY.get_string_size(speaker_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
	var panel_width := minf(usable,minf(630.0,maxf(120.0,maxf(text_width,speaker_width)+34.0)))
	size = Vector2(panel_width,0)
	position = Vector2(safe_margin.x+(usable-size.x)*.5,maxf(safe_margin.y,screen.y-safe_margin.w-lower_clearance-size.y-12.0))
