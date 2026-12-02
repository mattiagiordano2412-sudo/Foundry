extends Node

const ARENA := preload("res://scenes/sandbox/sandbox.tscn")
var sandbox: Node3D
var actor: SandboxHero
var view: Camera3D
var target: SandboxDummy
var clips: OptionButton
var status: Label
var track: ProgressBar
var speed := 1.0
var angle := -.89
var show_target := false
var ticket := 0
var prior_touch_emulation := false
var last_clip: StringName = &""

func _ready() -> void:
	prior_touch_emulation = Input.emulate_mouse_from_touch
	Input.emulate_mouse_from_touch = true
	sandbox = ARENA.instantiate()
	sandbox.control.blocked = true
	add_child(sandbox)
	actor = sandbox.hero
	actor.combat.started.connect(func(name: StringName): last_clip = name)
	sandbox.hud.hide()
	sandbox.commands.clear()
	view = Camera3D.new()
	view.fov = 49
	add_child(view)
	view.current = true
	create_controls()
	call_deferred(&"unlock_cursor")

func unlock_cursor() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if OS.has_feature("web"):
		var document := JavaScriptBridge.get_interface("document")
		if document != null:
			document.exitPointerLock()


func _exit_tree() -> void:
	Input.emulate_mouse_from_touch = prior_touch_emulation
	Engine.time_scale = 1.0

func _physics_process(_delta: float) -> void:
	var focus := actor.global_position+Vector3.UP*.90
	if show_target and is_instance_valid(target):
		var separation := (target.global_position-actor.global_position)*Vector3(1,0,1)
		focus += separation.limit_length(1.25)*.37
	view.global_position = focus+Vector3(sin(angle)*3.3,.51,cos(angle)*3.3)
	view.look_at(focus)
	var phase: float = actor.combat.phase()
	var name := String(actor.graph.current)
	var desc := "Pronto"
	if not actor.combat.active.is_empty():
		desc = "Colpo %d · %d%%" % [actor.combat.chain,roundi(clampf(phase,0,1)*100)]
		for window in actor.combat.active.impacts:
			if phase>=float(window[1]) and phase<=float(window[2]):
				desc += " · Contatto attivo"
				break
	elif not name.is_empty() and actor.graph.duration>0.0:
		phase = actor.graph.action_time/actor.graph.duration
		if actor.graph.player.get_animation(actor.graph.current).loop_mode!=Animation.LOOP_NONE:
			phase = fposmod(phase,1.0)
		desc = "%d%%" % roundi(clampf(phase,0,1)*100)
	track.value = clampf(phase,0,1)
	if name.is_empty() and last_clip!=&"":
		status.text = "Ultima clip\n"+String(last_clip)
	else:
		status.text = desc if name.is_empty() else name+"\n"+desc

func create_controls() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(24,22)
	panel.custom_minimum_size.x = 317
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(.055,.085,.12,.94)
	skin.border_color = Color("#40576b")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(12)
	for edge in [SIDE_TOP,SIDE_BOTTOM,SIDE_LEFT,SIDE_RIGHT]:
		skin.set_content_margin(edge,12)
	panel.add_theme_stylebox_override(&"panel",skin)
	layer.add_child(panel)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation",7)
	panel.add_child(stack)
	var title := Label.new()
	title.text = "Combat Animation Lab"
	title.add_theme_font_size_override(&"font_size",24)
	stack.add_child(title)
	clips = OptionButton.new()
	clips.custom_minimum_size = Vector2(282,42)
	clips.get_popup().max_size.y = 510
	stack.add_child(clips)
	for name in actor.graph.player.get_animation_list():
		if name.begins_with("claw_") or name.begins_with("unarmed_") or (
			name.begins_with("claws_") and name.get_slice_count("_")==3 and
			name.get_slice("_",1) in ["extend","retract"]):
			clips.add_item(name)
	button(stack,"Riproduci clip",play_clip)
	row(stack,[["Combo A",func(): play_route(0)],["Combo B",func(): play_route(1)],["Combo C",func(): play_route(2)]])
	row(stack,[["Fronte",func(): angle = 0.0],["Lato SX",func(): angle = PI*.5],
		["Lato DX",func(): angle = -PI*.5],["Tre quarti",func(): angle = -.89]])
	row(stack,[["1×",func(): set_speed(1)],["0,5×",func(): set_speed(.5)],["0,25×",func(): set_speed(.25)]])
	var debug := CheckButton.new()
	debug.text = "Traiettorie e hitbox"
	debug.toggled.connect(func(enabled: bool):
		sandbox.debug.draw_paths = enabled
		sandbox.debug.draw_hurt = enabled)
	stack.add_child(debug)
	var dummy := CheckButton.new()
	dummy.text = "Bersaglio"
	dummy.toggled.connect(func(enabled: bool): show_target = enabled)
	stack.add_child(dummy)
	status = Label.new()
	status.custom_minimum_size.y = 49
	stack.add_child(status)
	track = ProgressBar.new()
	track.max_value = 1.0
	track.show_percentage = false
	track.tooltip_text = "Avanzamento della clip in riproduzione"
	track.custom_minimum_size.y = 10
	stack.add_child(track)
	button(stack,"Torna alla sandbox",func(): get_tree().change_scene_to_file("res://scenes/sandbox/sandbox.tscn"))

func button(container: Container, label: String, action: Callable) -> void:
	var new := Button.new()
	new.text = label
	new.custom_minimum_size.y = 39
	new.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	new.pressed.connect(action)
	container.add_child(new)

func row(container: Container, entries: Array) -> void:
	var group := HBoxContainer.new()
	container.add_child(group)
	for entry in entries:
		button(group,entry[0],entry[1])

func set_speed(rate: float) -> void:
	speed = rate
	Engine.time_scale = speed

func prepare(sharp: bool) -> int:
	ticket += 1
	sandbox.spawner.clear()
	sandbox.reset_player()
	sandbox.control.pending.clear()
	if show_target and sandbox.spawner.spawn(1)==1:
		target = sandbox.spawner.enemies[0]
		target.position = actor.position+Vector3(.12,0,.79)
		target.infinite = true
	actor.claws.wanted = sharp
	actor.claws.state = ClawRig.State.EXTENDED if sharp else ClawRig.State.RETRACTED
	actor.claws.fraction = 1.0 if sharp else 0.0
	return ticket

func chosen() -> StringName:
	return StringName(clips.get_item_text(clips.selected))

func play_clip() -> void:
	var name := chosen()
	last_clip = name
	var toggle := String(name).begins_with("claws_")
	var sharp := String(name).begins_with("claw_") or (toggle and String(name).contains("retract"))
	var current_ticket := prepare(sharp)
	for i in 12:
		await get_tree().physics_frame
	if current_ticket!=ticket:
		return
	if actor.combat.attacks.has(name):
		var info: Dictionary = actor.combat.attacks[name]
		if info.context=="air":
			sandbox.control.push(&"jump")
			for i in 60:
				await get_tree().physics_frame
				if current_ticket!=ticket:
					return
				if actor.airborne and not actor.is_on_floor():
					break
		actor.combat.begin(name,false)
	elif toggle:
		actor.claws.wanted = not sharp
		actor.claws.state = ClawRig.State.EXTENDING if not sharp else ClawRig.State.RETRACTING
		actor.claws.active_clip = name
		actor.claws.duration = actor.graph.player.get_animation(name).length
		actor.claws.travel = 0.0
		actor.on_claw_motion(name)
	else:
		actor.graph.play(name,.09,.11)

func play_route(route: int) -> void:
	var sharp := String(chosen()).begins_with("claw")
	var current_ticket := prepare(sharp)
	for i in 12:
		await get_tree().physics_frame
	if current_ticket!=ticket:
		return
	actor.combat.route_index = route
	sandbox.control.push(&"attack")
	var count := 0
	var last := -1
	for i in 900:
		await get_tree().physics_frame
		if current_ticket!=ticket or count>=2:
			return
		if not actor.combat.active.is_empty() and actor.combat.strike_id!=last and actor.combat.phase()>=.42:
			last = actor.combat.strike_id
			count += 1
			sandbox.control.push(&"attack")
