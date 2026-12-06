extends Node

const C := preload("res://scripts/ui/cemento_theme.gd")

const ARENA := preload("res://scenes/sandbox/sandbox.tscn")
var arena: Node3D
var actor: SandboxDummy
var camera := Camera3D.new()
var archetype := OptionButton.new()
var region := OptionButton.new()
var impact_type := OptionButton.new()
var bearing := OptionButton.new()
var intensity := HSlider.new()
var readout := Label.new()
var pause_button: Button
var speed := 1.0
var angle := -.70
var old_touch := false
var ticket := 0

func _ready() -> void:
	old_touch = Input.emulate_mouse_from_touch
	Input.emulate_mouse_from_touch = true
	arena = ARENA.instantiate()
	arena.control.blocked = true
	add_child(arena)
	arena.hud.hide()
	arena.camera.set_physics_process(false)
	arena.commands.clear()
	arena.intelligence.enabled = false
	camera.fov = 48
	add_child(camera)
	camera.current = true
	build()
	call_deferred(&"unlock")
	call_deferred(&"reset_subject")

func unlock() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if OS.has_feature("web"):
		var document := JavaScriptBridge.get_interface("document")
		if document!=null:
			document.exitPointerLock()

func _exit_tree() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.emulate_mouse_from_touch = old_touch

func _process(_delta: float) -> void:
	if not is_instance_valid(actor):
		return
	var root := actor.global_position
	if actor.ragdoll.running:
		root = actor.ragdoll.bodies[0].global_position
	var focus := root+Vector3.UP*(.88 if not actor.ragdoll.running else .55)
	camera.global_position = focus+Vector3(sin(angle)*3.65,.42,cos(angle)*3.65)
	camera.look_at(focus)
	var state_name: String = SandboxDummy.State.keys()[actor.state]
	var clip: String = "Idle" if actor.graph.current==&"" else String(actor.graph.current)
	var hit := actor.condition.last
	readout.text = "%s · %s\nEquilibrio %.2f   Protezione %.2f" % [
		state_name,clip,actor.condition.stability,actor.protector.amount]
	if not hit.is_empty():
		readout.text += "\n%s · %s · %.2f" % [hit.region,hit.kind,hit.intensity]

func build() -> void:
	var interface := CanvasLayer.new()
	add_child(interface)
	var container := PanelContainer.new()
	container.position = Vector2(22,20)
	container.custom_minimum_size.x = 342
	container.add_theme_stylebox_override(&"panel",C.plate(C.BACK,C.EDGE,4,12.0))
	interface.add_child(container)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation",7)
	container.add_child(stack)
	var headline := Label.new()
	headline.text = "Damage & Reaction Lab"
	headline.add_theme_font_override(&"font",C.DISPLAY)
	headline.add_theme_font_size_override(&"font_size",22)
	stack.add_child(headline)
	var choices: Dictionary = EnemyProfile.LIBRARY.data.profiles
	for key in choices:
		archetype.add_item(str(choices[key].name))
		archetype.set_item_metadata(archetype.item_count-1,key)
	archetype.select(1)
	archetype.item_selected.connect(func(_value: int): reset_subject())
	field(stack,"Personaggio",archetype)
	for zone in BodyRegions.regions():
		region.add_item(BodyRegions.label(zone))
		region.set_item_metadata(region.item_count-1,zone)
	region.select(3)
	field(stack,"Zona di contatto",region)
	for entry in ["Pugno","Artigli","Impulso arcade"]:
		impact_type.add_item(entry)
	for entry in ["Fronte","Sinistra","Destra","Dietro"]:
		bearing.add_item(entry)
	var choices_row := HBoxContainer.new()
	stack.add_child(choices_row)
	for option in [impact_type,bearing]:
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		option.custom_minimum_size.y = 37
		choices_row.add_child(option)
	intensity.min_value = 1.2
	intensity.max_value = 5.2
	intensity.step = .1
	intensity.value = 3.2
	var strength := Label.new()
	strength.text = "Intensità 3,2"
	intensity.value_changed.connect(func(value: float): strength.text = ("Intensità %.1f" % value).replace(".",","))
	stack.add_child(strength)
	stack.add_child(intensity)
	row(stack,[["Applica contatto",simulate],["Caduta",force_fall]])
	row(stack,[["Fronte",func(): angle = 0],["Lato",func(): angle = -PI*.5],["Tre quarti",func(): angle = -.7]])
	row(stack,[["1×",func(): set_speed(1)],["0,5×",func(): set_speed(.5)],["0,25×",func(): set_speed(.25)]])
	var playback := HBoxContainer.new()
	stack.add_child(playback)
	pause_button = button(playback,"Ferma",toggle_paused)
	button(playback,"+1 fotogramma",step)
	var flags := HBoxContainer.new()
	stack.add_child(flags)
	flag(flags,"Hurtbox",func(value: bool): arena.debug.draw_hurt = value)
	flag(flags,"Target IK",func(value: bool): arena.debug.draw_protect = value)
	flag(flags,"Recupero",func(value: bool):
		arena.spawner.can_recover = value
		arena.spawner.apply_options(),true)
	readout.custom_minimum_size.y = 67
	stack.add_child(readout)
	row(stack,[["Reset",reset_subject],["Sandbox",leave]])

func field(parent: VBoxContainer, title: String, entry: OptionButton) -> void:
	var label := Label.new()
	label.text = title
	parent.add_child(label)
	entry.custom_minimum_size.y = 35
	parent.add_child(entry)

func row(parent: VBoxContainer, entries: Array) -> void:
	var group := HBoxContainer.new()
	parent.add_child(group)
	for entry in entries:
		button(group,entry[0],entry[1])

func button(parent: Control, title: String, run: Callable) -> Button:
	var value := Button.new()
	value.text = title
	value.custom_minimum_size.y = 35
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.pressed.connect(run)
	parent.add_child(value)
	return value

func flag(parent: Control, title: String, set_value: Callable, value_start := false) -> void:
	var value := CheckButton.new()
	value.text = title
	value.button_pressed = value_start
	value.toggled.connect(set_value)
	parent.add_child(value)

func reset_subject() -> void:
	ticket += 1
	var current_ticket := ticket
	arena.spawner.clear()
	arena.intelligence.reset_events()
	arena.reset_player()
	arena.hero.set_camera_visibility(false)
	set_paused(false)
	await get_tree().physics_frame
	if current_ticket!=ticket:
		return
	var key := StringName(archetype.get_selected_metadata())
	if arena.spawner.spawn(1,key,&"neutral")==1:
		actor = arena.spawner.enemies[0]
		actor.position = arena.hero.position+Vector3(.64,0,1.28)
		actor.rotation.y = 0
		actor.infinite = true

func simulate() -> void:
	if not is_instance_valid(actor):
		return
	var zone := StringName(region.get_selected_metadata())
	var bone := BodyRegions.bone_for(zone)
	var index := actor.graph.skeleton.find_bone(bone)
	var rig := actor.graph.skeleton
	var point := rig.to_global(rig.get_bone_global_pose(index).origin)+actor.global_basis.z*.09
	var axes := [-actor.global_basis.z,-actor.global_basis.x,actor.global_basis.x,actor.global_basis.z]
	var direction: Vector3 = axes[bearing.selected]
	var mode: StringName = [&"fist",&"claw",&"pulse"][impact_type.selected]
	actor.receive_hit(8.0,direction*intensity.value+Vector3.UP*.13,point,
		arena.intelligence.next_event(),bone,mode)
	if not get_tree().paused:
		arena.feedback.flash(point,Color("#9be9dd"))

func force_fall() -> void:
	if is_instance_valid(actor) and not actor.ragdoll.running:
		actor.receive_hit(0.0,Vector3(.77,.15,5.25)*sqrt(actor.profile.mass),actor.global_position+Vector3.UP*1.03,
			arena.intelligence.next_event(),&"Chest",&"fist")

func set_speed(rate: float) -> void:
	speed = rate
	Engine.time_scale = speed
	set_paused(false)

func set_paused(active: bool) -> void:
	get_tree().paused = active
	pause_button.text = "Riprendi" if active else "Ferma"

func toggle_paused() -> void:
	set_paused(not get_tree().paused)

func step() -> void:
	get_tree().paused = true
	await get_tree().physics_frame
	Engine.time_scale = 1.0
	get_tree().paused = false
	call_deferred(&"end_step")

func end_step() -> void:
	set_paused(true)
	Engine.time_scale = speed

func leave() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/sandbox/sandbox.tscn")
