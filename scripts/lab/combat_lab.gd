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
var combo_patterns := ["LLLL","LLH","LHL","HLL","LLLH","HH","LHH","HLH"]
var combo_choice: OptionButton

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	get_tree().paused = false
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
	var travel := actor.get_real_velocity()
	var state := "FERALE" if actor.quad_active else ("BIP. SPRINT" if actor.get_real_velocity().length()>5.5 else "BIP.")
	var air := "VOLO" if actor.airborne else ("STACCO" if actor.takeoff>=0 else "TERRA")
	if not actor.combat.active.is_empty():
		desc += " · Link %.0f%%" % (100*float(actor.combat.active.link_at))
	status.text = "%s\n%s\nH %.2f / V %.2f m/s · %s · %s\nCarica %.2f s · Buffer %.0f ms · %d appoggi" % [
		String(last_clip) if name.is_empty() else name,desc,Vector2(travel.x,travel.z).length(),travel.y,state,air,
		actor.sprint_charge,actor.combat.input_window*1000,
		actor.planted.count(true)+actor.hand_planted.count(true)]

func create_controls() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = 24
	panel.offset_right = 400
	panel.offset_top = 22
	panel.offset_bottom = -22
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(.055,.085,.12,.94)
	skin.border_color = Color("#40576b")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(12)
	for edge in [SIDE_TOP,SIDE_BOTTOM,SIDE_LEFT,SIDE_RIGHT]:
		skin.set_content_margin(edge,12)
	panel.add_theme_stylebox_override(&"panel",skin)
	layer.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.add_theme_constant_override(&"separation",7)
	scroll.add_child(stack)
	var title := Label.new()
	title.text = "Combat Animation Lab"
	title.add_theme_font_size_override(&"font_size",24)
	stack.add_child(title)
	clips = OptionButton.new()
	clips.custom_minimum_size = Vector2(282,42)
	clips.get_popup().max_size.y = 510
	stack.add_child(clips)
	for name in actor.graph.player.get_animation_list():
		if name.begins_with("claw_") or name.begins_with("unarmed_") or name.begins_with("feral_") or name.begins_with("bipedal_") or name in ["jump_run","hero_quadruped_sprint"] or (
			name.begins_with("claws_") and name.get_slice_count("_")==3 and
			name.get_slice("_",1) in ["extend","retract"]):
			clips.add_item(name)
	button(stack,"Riproduci clip",play_clip)
	row(stack,[["Combo A",func(): play_route(0)],["Combo B",func(): play_route(1)],["Combo C",func(): play_route(2)]])
	combo_choice = OptionButton.new()
	for pattern: String in combo_patterns:
		combo_choice.add_item(pattern)
	stack.add_child(combo_choice)
	button(stack,"Riproduci combo L/H",func(): play_route(0,combo_patterns[combo_choice.selected]))
	row(stack,[["Sprint",func(): sprint_demo(false)],["Sprint e salto",func(): sprint_demo(true)]])
	row(stack,[["Fronte",func(): angle = 0.0],["Lato SX",func(): angle = PI*.5],
		["Lato DX",func(): angle = -PI*.5],["Tre quarti",func(): angle = -.89]])
	row(stack,[["1×",func(): set_speed(1)],["0,5×",func(): set_speed(.5)],["0,25×",func(): set_speed(.25)]])
	row(stack,[["Ferma / Riprendi",func(): get_tree().paused = not get_tree().paused],["Un fotogramma",step]])
	var debug := CheckButton.new()
	debug.text = "Traiettorie e hitbox"
	debug.toggled.connect(func(enabled: bool):
		sandbox.debug.draw_paths = enabled
		sandbox.debug.draw_hurt = enabled)
	stack.add_child(debug)
	var skeleton := CheckButton.new()
	skeleton.text = "Scheletro e appoggi"
	skeleton.toggled.connect(func(enabled: bool): sandbox.debug.draw_skeleton = enabled)
	stack.add_child(skeleton)
	var dummy := CheckButton.new()
	dummy.text = "Bersaglio"
	dummy.toggled.connect(func(enabled: bool): show_target = enabled)
	stack.add_child(dummy)
	status = Label.new()
	status.custom_minimum_size.y = 82
	stack.add_child(status)
	track = ProgressBar.new()
	track.max_value = 1.0
	track.show_percentage = false
	track.tooltip_text = "Avanzamento della clip in riproduzione"
	track.custom_minimum_size.y = 10
	stack.add_child(track)
	for item in [["Sprint bipede","biped_sprint_speed",5.7,7.2], ["Sprint ferale","quad_speed",8.0,12.0],
		["Carica ferale","quad_confirmation",.6,2.4],["Accelerazione","acceleration",7.0,25.0],
		["Decelerazione","braking",8.0,28.0],["Controllo aereo","air_control",.10,.75],
		["Altezza salto","jump_height",.55,1.3],["Fermo impatto","impact_pause",0.0,.085],
		["Assistenza direzionale","aim_assist",0.0,1.0]]:
		parameter(stack,item[0],item[1],item[2],item[3])
	button(stack,"Torna alla sandbox",func(): get_tree().change_scene_to_file("res://scenes/sandbox/sandbox.tscn"))

func parameter(container: Container, title: String, property: String, low: float, high: float) -> void:
	var line := HBoxContainer.new()
	container.add_child(line)
	var caption := Label.new()
	caption.custom_minimum_size.x = 160
	line.add_child(caption)
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = (high-low)/100
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 28
	slider.value = float(actor.tuning.get(property))
	caption.text = "%s %.2f" % [title,slider.value]
	slider.value_changed.connect(func(value: float):
		actor.tuning.set(property,value)
		caption.text = "%s %.2f" % [title,value])
	line.add_child(slider)

func step() -> void:
	get_tree().paused = true
	await get_tree().physics_frame
	Engine.time_scale = 1.0
	get_tree().paused = false
	call_deferred(&"end_step")

func end_step() -> void:
	get_tree().paused = true
	Engine.time_scale = speed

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
	get_tree().paused = false
	sandbox.control.blocked = true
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

func play_route(route: int, pattern := "LLL") -> void:
	var sharp := String(chosen()).begins_with("claw")
	var current_ticket := prepare(sharp)
	for i in 12:
		await get_tree().physics_frame
	if current_ticket!=ticket:
		return
	actor.combat.route_index = route
	sandbox.control.push(&"heavy" if pattern[0]=="H" else &"attack")
	var count := 1
	var last := -1
	for i in 900:
		await get_tree().physics_frame
		if current_ticket!=ticket or count>=pattern.length():
			return
		if not actor.combat.active.is_empty() and actor.combat.strike_id!=last and actor.combat.phase()>=.42:
			last = actor.combat.strike_id
			sandbox.control.push(&"heavy" if pattern[count]=="H" else &"attack")
			count += 1

func sprint_demo(jump: bool) -> void:
	var current_ticket := prepare(String(chosen()).begins_with("claw"))
	actor.position = Vector3(0,.035,-20)
	sandbox.control.blocked = false
	sandbox.control.stick = Vector2.UP
	sandbox.control.touch_running = true
	for i in 235:
		await get_tree().physics_frame
		if current_ticket!=ticket:
			return
		if jump and i==153:
			sandbox.control.push(&"jump")
	sandbox.control.stick = Vector2.ZERO
	sandbox.control.touch_running = false
	sandbox.control.blocked = true
