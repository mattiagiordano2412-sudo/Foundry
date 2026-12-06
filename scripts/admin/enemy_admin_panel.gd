class_name EnemyAdminPanel
extends PanelContainer

signal requested(command: String)

const Cemento := preload("res://scripts/ui/cemento_theme.gd")

var world: EnemyWorld
var archetype := OptionButton.new()
var faction := OptionButton.new()
var amount := SpinBox.new()

func setup(environment: EnemyWorld, style: StyleBox, max_count: int, aim_assist: float) -> void:
	world = environment
	add_theme_stylebox_override(&"panel",style)
	custom_minimum_size = Vector2(448,412)
	var stack := VBoxContainer.new()
	add_child(stack)
	var caption := Label.new()
	caption.text = "IA, FAZIONI E DANNO"
	caption.add_theme_font_override(&"font",Cemento.DISPLAY)
	caption.add_theme_font_size_override(&"font_size",22)
	stack.add_child(caption)
	var tabs := TabContainer.new()
	tabs.add_theme_stylebox_override(&"panel",Cemento.plate(Cemento.BACK,Cemento.EDGE,4,10.0))
	tabs.add_theme_stylebox_override(&"tab_selected",Cemento.plate(Cemento.RED,Color.TRANSPARENT,3,10.0))
	tabs.add_theme_stylebox_override(&"tab_unselected",Cemento.plate(Cemento.PANEL,Cemento.EDGE,3,10.0))
	tabs.add_theme_stylebox_override(&"tab_hovered",Cemento.plate(Color("#38393c"),Cemento.FOCUS,3,10.0))
	tabs.add_theme_stylebox_override(&"tab_disabled",Cemento.plate(Cemento.PANEL,Cemento.EDGE,3,10.0))
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(tabs)
	var spawn_tab := column(tabs,"Spawn")
	for entry in EnemyProfile.LIBRARY.data.profiles:
		archetype.add_item(world.profiles[StringName(entry)].label)
		archetype.set_item_metadata(archetype.item_count-1,entry)
	for name in [&"default",&"player",&"neutral",&"hostile",&"guard",&"civilian",&"red",&"blue"]:
		faction.add_item("Fazione dell'archetipo" if name==&"default" else String(name).capitalize())
		faction.set_item_metadata(faction.item_count-1,"" if name==&"default" else String(name))
	archetype.custom_minimum_size.y = 40
	faction.custom_minimum_size.y = 40
	spawn_tab.add_child(archetype)
	spawn_tab.add_child(faction)
	var quick := HBoxContainer.new()
	spawn_tab.add_child(quick)
	for count in [1,5,10,20]:
		action(quick,"+%d" % count,func(): spawn_count(count))
	amount.min_value = 1
	amount.max_value = max_count
	amount.value = 10
	amount.custom_minimum_size.y = 38
	spawn_tab.add_child(amount)
	var groups := HBoxContainer.new()
	spawn_tab.add_child(groups)
	action(groups,"Quantità",func(): spawn_count(int(amount.value)))
	action(groups,"Misti",func(): requested.emit("mixed:%d" % int(amount.value)))
	action(groups,"Due fazioni",func(): requested.emit("rivals:%d" % int(amount.value)))
	action(groups,"Spawn All Types",func(): requested.emit("spawn_all_types"))
	action(spawn_tab,"Damage & Reaction Lab",func(): requested.emit("damage_lab"))
	var options := column(tabs,"Opzioni")
	var difficulty := OptionButton.new()
	for name in EnemyProfile.DIFFICULTIES:
		difficulty.add_item(name)
	difficulty.select(world.difficulty)
	difficulty.item_selected.connect(func(index: int): requested.emit("difficulty:%d" % index))
	options.add_child(difficulty)
	var toggles := GridContainer.new()
	toggles.columns = 2
	options.add_child(toggles)
	for item in [["IA","enabled",true],["Sola navigazione","navigation_only",false],
			["Attacchi","attacks_enabled",true],["Armi virtuali","weapons_enabled",true],
			["Paura","fear_enabled",true],["Personalità individuali","variation_enabled",true],
			["HUD IA e FOV","debug_ai",false],["NavMesh","debug_nav",false]]:
		var control := CheckButton.new()
		control.text = item[0]
		control.button_pressed = item[2]
		control.custom_minimum_size.y = 38
		var setting: String = item[1]
		control.toggled.connect(func(value: bool): requested.emit("ai:%s:%d" % [setting,int(value)]))
		toggles.add_child(control)
	var aim := HBoxContainer.new()
	options.add_child(aim)
	var assistance := Label.new()
	assistance.text = "Assistenza direzionale"
	aim.add_child(assistance)
	var slider := HSlider.new()
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 32
	slider.max_value = 1.0
	slider.step = .05
	slider.value = aim_assist
	slider.value_changed.connect(func(value: float): requested.emit("aim_assist:%f" % value))
	aim.add_child(slider)
	var scroll := ScrollContainer.new()
	scroll.name = "Inspector"
	tabs.add_child(scroll)
	var inspector := AIInspector.new()
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inspector)
	inspector.build(world)
	action(stack,"Torna all'admin",func(): requested.emit("ai_menu"))

func column(parent: Control, heading: String) -> VBoxContainer:
	var stack := VBoxContainer.new()
	stack.name = heading
	stack.add_theme_constant_override(&"separation",7)
	parent.add_child(stack)
	return stack

func action(parent: Control, caption: String, run: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 38
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(run)
	parent.add_child(button)

func spawn_count(number: int) -> void:
	requested.emit("spawn:%d:%s:%s" % [number,archetype.get_selected_metadata(),faction.get_selected_metadata()])

func close_popups() -> void:
	for option in find_children("*","OptionButton",true,false):
		option.get_popup().hide()
