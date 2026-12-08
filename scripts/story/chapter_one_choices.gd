extends Control

signal selected(faction: StringName)
signal dismissed
const Cemento := preload("res://scripts/ui/cemento_theme.gd")

var button_swan: Button
var button_duke: Button
var error_label: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Cemento.build()
	var veil := ColorRect.new()
	veil.color = Color("#17181ac2")
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 328.0
	center.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	panel.add_child(stack)
	var headline := Label.new()
	headline.text = "DA CHE PARTE STAI?"
	Cemento.skin_text(headline, true)
	headline.add_theme_font_size_override(&"font_size", 32)
	stack.add_child(headline)
	var lead := Label.new()
	lead.text = "Entrambe le fazioni offrono una base\ne protezione dalla Task Force."
	lead.add_theme_color_override(&"font_color", Cemento.MUTED)
	stack.add_child(lead)
	button_swan = make_button(stack, "Servizi Segreti · Rod Swan", &"swan")
	button_duke = make_button(stack, "Gang · Duke James Jr.", &"duke")
	error_label = Label.new()
	error_label.add_theme_color_override(&"font_color", Cemento.ACCENT)
	error_label.hide()
	stack.add_child(error_label)
	var cancel := Button.new()
	cancel.text = "Ci penso"
	cancel.custom_minimum_size.y = 42.0
	stack.add_child(cancel)
	cancel.pressed.connect(func(): dismissed.emit())
	hide()

func make_button(row: VBoxContainer, title: String, key: StringName) -> Button:
	var button := Button.new()
	button.text = title
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 52.0
	row.add_child(button)
	button.pressed.connect(func(): selected.emit(key))
	return button

func present() -> void:
	error_label.hide()
	show()
	button_swan.grab_focus()

func show_error(message: String) -> void:
	error_label.text = message
	error_label.show()
