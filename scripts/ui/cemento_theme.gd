extends RefCounted
## Cemento Vivo: charcoal and chalk, signal red for actions worth noticing.
const INK := Color("#F2EEE6")
const BACK := Color("#202124")
const PANEL := Color("#292A2D")
const RED := Color("#C52F40")
const ACCENT := Color("#FF6B78")
const MUTED := Color("#B9B7B0")
const FOCUS := Color("#D9D4CA")
const EDGE := Color("#696969")
const BODY := preload("res://assets/ui/cemento/fonts/IBMPlexSans.ttf")
const DISPLAY := preload("res://assets/ui/cemento/fonts/Teko.ttf")
static var shared_theme: Theme

static func plate(fill: Color,border := Color.TRANSPARENT,radius := 4,padding := 0.0) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=border
	s.set_border_width_all(1 if border.a>0.0 else 0)
	s.set_corner_radius_all(radius)
	s.anti_aliasing=true
	s.content_margin_left=padding
	s.content_margin_right=padding
	s.content_margin_top=padding*.65
	s.content_margin_bottom=padding*.65
	return s

static func build() -> Theme:
	if is_instance_valid(shared_theme):
		return shared_theme
	var skin:=Theme.new()
	skin.default_font=BODY
	skin.default_font_size=17
	skin.default_base_scale=1.0
	for kind in [&"Label",&"Button",&"CheckButton",&"OptionButton",&"CheckBox",&"PopupMenu",&"LineEdit",&"RichTextLabel",&"TabBar",&"TabContainer",&"Window"]:
		skin.set_color(&"font_color",kind,INK)
		skin.set_color(&"font_hover_color",kind,INK)
		skin.set_color(&"font_focus_color",kind,INK)
		skin.set_color(&"font_pressed_color",kind,INK)
		skin.set_color(&"font_disabled_color",kind,MUTED)
		skin.set_color(&"font_selected_color",kind,INK)
		skin.set_color(&"font_hover_pressed_color",kind,INK)
	skin.set_color(&"default_color",&"RichTextLabel",INK)
	skin.set_color(&"title_color",&"Window",INK)
	skin.set_font(&"title_font",&"Window",DISPLAY)
	skin.set_font_size(&"title_font_size",&"Window",24)
	var base:=plate(PANEL,EDGE,4,12.0)
	var up:=plate(Color("#38393C"),FOCUS,4,12.0)
	var pressed:=plate(RED,ACCENT,4,12.0)
	var disabled:=plate(Color("#28292A"),Color("#464648"),4,12.0)
	var focus:=plate(Color.TRANSPARENT,FOCUS,4,0.0)
	focus.draw_center=false
	focus.set_border_width_all(2)
	for kind in [&"Button",&"OptionButton",&"CheckButton",&"CheckBox"]:
		skin.set_stylebox(&"normal",kind,base)
		skin.set_stylebox(&"hover",kind,up)
		skin.set_stylebox(&"pressed",kind,pressed)
		skin.set_stylebox(&"hover_pressed",kind,pressed)
		skin.set_stylebox(&"disabled",kind,disabled)
		skin.set_stylebox(&"focus",kind,focus)
	skin.set_stylebox(&"panel",&"PanelContainer",plate(BACK,EDGE,4,15.0))
	skin.set_stylebox(&"panel",&"Panel",plate(BACK,EDGE,4,12.0))
	skin.set_stylebox(&"panel",&"PopupMenu",plate(BACK,EDGE,4,8.0))
	skin.set_stylebox(&"hover",&"PopupMenu",pressed)
	skin.set_stylebox(&"separator",&"PopupMenu",plate(EDGE,Color.TRANSPARENT,0,1.0))
	skin.set_stylebox(&"background",&"ProgressBar",plate(Color("#37383A"),Color.TRANSPARENT,2,0.0))
	skin.set_stylebox(&"fill",&"ProgressBar",plate(RED,Color.TRANSPARENT,2,0.0))
	skin.set_stylebox(&"embedded_border",&"Window",plate(BACK,EDGE,4,12.0))
	skin.set_stylebox(&"embedded_unfocused_border",&"Window",plate(BACK,EDGE,4,12.0))
	skin.set_stylebox(&"normal",&"LineEdit",base)
	skin.set_stylebox(&"focus",&"LineEdit",focus)
	skin.set_constant(&"v_separation",&"PopupMenu",9)
	skin.set_constant(&"h_separation",&"HBoxContainer",8)
	skin.set_constant(&"separation",&"VBoxContainer",8)
	shared_theme=skin
	return skin

static func skin_text(control: Control,large := false) -> void:
	control.add_theme_font_override(&"font",DISPLAY if large else BODY)
	control.add_theme_color_override(&"font_color",INK)
