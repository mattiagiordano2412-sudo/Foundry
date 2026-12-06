class_name SandboxHUD
extends Control

signal command(item: String)
signal safe_area_changed
const INK := Color("#edf5fa")
const MUTED := Color("#aabecb")
const ACCENT := Color("#f7d29a")
const RAGE_COLOR := Color("#ff655b")
const FOCUS_COLOR := Color("#91ded9")
const GLASS := Color(0.055,0.09,0.13,.77)
const TOUCH_PLATE := Color(.025,.05,.085,.88)
const CHARGE_TRACK := Color("#52616f")

var input: SandboxInput
var buttons := {}
var at := {}
var origins := {}
var joy := Vector2.ZERO
var joy_home := Vector2.ZERO
var joy_id := -1
var look_id := -1
var show_admin := false
var in_pause := false
var can_admin := true
var enemy_count := 0
var state := ClawRig.State.RETRACTED
var fps := false
var animations := false
var current: StringName
var actual_speed := 0.0
var menu: PanelContainer
var pause_menu: PanelContainer
var status: Label
var heading: Label
var subheading: Label
var toggles: Dictionary = {}
var running_icon := false
var quadruped := false
var visible_fps := 0
var header_idle: StyleBoxFlat
var header_active: StyleBoxFlat
var desktop := true
var run_toggle := true
var ai_menu: EnemyAdminPanel
var ai_menu_open := false
var prior_touch_emulation := false
var header_mouse: StringName
var release_emulation := false
var health := 100.0
var offer_prologue := true
var island_switch_title := ""
var ability_charge := Vector2.ONE
var ability_hint := ""
var vehicle_label := ""
var is_driving := false
var civilian_horn := false
var can_board := false
var map_heading := "ALPHA 0.5  /  SANDBOX"
var wave_status := ""
var mission_brief := PackedStringArray()
var mission_grapple := Vector2(-1.0,-1.0)
var development_content: VBoxContainer
var alternate_map_title := "Vai alla mappa grande"
var weather_readout: Label
var weather_forecast: Label
var safe_margin := Vector4(24,22,24,24)
var measured_safe := Rect2i()
var measured_screen := Vector2i.ZERO
var measured_orientation := -1
var next_display_sample := 0

func setup(controls: SandboxInput, privileged: bool, toggle_run: bool, world: EnemyWorld, max_count: int, aim_assist := .45) -> void:
	input = controls
	prior_touch_emulation = Input.emulate_mouse_from_touch
	desktop = controls.desktop
	can_admin = privileged
	run_toggle = toggle_run
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(layout)
	build_panels()
	if privileged:
		ai_menu = EnemyAdminPanel.new()
		add_child(ai_menu)
		ai_menu.setup(world,style_box(Color("#142432"),Color("#536977"),16),max_count,aim_assist)
		ai_menu.resized.connect(layout)
		ai_menu.requested.connect(func(action: String): command.emit(action))
		ai_menu.hide()
	header_idle = style_box(GLASS,Color(0.75,.85,.92,.4),12)
	header_active = style_box(Color("#375063"),Color(0.75,.85,.92,.4),12)
	layout()

func _exit_tree() -> void:
	if show_admin or in_pause or release_emulation:
		Input.emulate_mouse_from_touch = prior_touch_emulation

func layout() -> void:
	if size.x <= 0.0 or menu == null:
		return
	var safe := measured_safe if measured_screen.x>0 else DisplayServer.get_display_safe_area()
	var screen := Vector2(measured_screen if measured_screen.x>0 else DisplayServer.screen_get_size())
	if not desktop and screen.x > 0 and screen.y > 0 and safe.size.x > 0:
		var scale_screen := size/screen
		safe_margin = Vector4(maxf(24,safe.position.x*scale_screen.x),maxf(22,safe.position.y*scale_screen.y),
			maxf(24,(screen.x-safe.end.x)*scale_screen.x),maxf(24,(screen.y-safe.end.y)*scale_screen.y))
	var right := size.x - safe_margin.z
	var bottom := size.y - safe_margin.w
	joy_home = Vector2(safe_margin.x+88,bottom-91)
	buttons = {
		&"attack": [Vector2(right-72,bottom-72),59.0],
		&"heavy": [Vector2(right-277,bottom-115),35.0],
		&"claws": [Vector2(right-188,bottom-64),40.0],
		&"jump": [Vector2(right-72,bottom-194),42.0],
		&"run": [Vector2(right-180,bottom-162),36.0],
		&"rage": [Vector2(right-274,bottom-216),36.0],
		&"focus_ability": [Vector2(right-171,bottom-244),36.0],
	}
	if is_driving:
		buttons = {&"vehicle": [Vector2(right-72,bottom-179),42.0],
			&"vehicle_brake": [Vector2(right-72,bottom-72),56.0]}
		if civilian_horn:
			buttons[&"horn"] = [Vector2(right-187,bottom-81),40.0]
	elif can_board:
		buttons[&"vehicle"] = [Vector2(right-72,bottom-295),40.0]
	at = {
		&"admin": Rect2(Vector2(right-178,safe_margin.y),Vector2(105,41)),
		&"pause": Rect2(Vector2(right-61,safe_margin.y),Vector2(61,41)),
	}
	menu.position = Vector2(right-378,safe_margin.y+55)
	if ai_menu!=null:
		var panel_width := maxf(ai_menu.custom_minimum_size.x,ai_menu.size.x)
		ai_menu.position = Vector2(right-panel_width,safe_margin.y+55)
	pause_menu.position = size*0.5-pause_menu.size*0.5
	queue_redraw()

func update_display_geometry(safe: Rect2i, screen: Vector2i, new_orientation: int) -> void:
	# A 180° flip keeps the dimensions, so resized alone misses a moved notch.
	if desktop or screen.x<=0 or screen.y<=0 or safe.size.x<=0:
		return
	if safe==measured_safe and screen==measured_screen and new_orientation==measured_orientation:
		return
	var started := measured_screen.x>0
	measured_safe=safe
	measured_screen=screen
	measured_orientation=new_orientation
	if started:
		release_all()
		input.discard_transient()
		header_mouse = &""
	layout()
	safe_area_changed.emit()

func set_vehicle_ui(label: String, driving: bool, available: bool) -> void:
	if driving!=is_driving or available!=can_board:
		is_driving = driving
		can_board = available
		layout()
	if label!=vehicle_label:
		vehicle_label = label
		queue_redraw()

func refresh(count: int, weapon_state: int, draw_fps: bool, anim_view: bool, clip: StringName, speed: float, remaining: float = 100.0, four_legs := false) -> void:
	if not desktop and OS.has_feature("mobile") and Time.get_ticks_msec()>=next_display_sample:
		next_display_sample = Time.get_ticks_msec()+150
		update_display_geometry(DisplayServer.get_display_safe_area(),DisplayServer.screen_get_size(),DisplayServer.screen_get_orientation())
	var run_icon := input.running()
	var next_fps := int(Engine.get_frames_per_second()) if draw_fps else 0
	var changed := count != enemy_count or weapon_state != state or draw_fps != fps or anim_view != animations or run_icon != running_icon
	changed = changed or next_fps != visible_fps or health!=remaining or quadruped!=four_legs
	quadruped = four_legs
	health = remaining
	if anim_view:
		changed = changed or clip != current or not is_equal_approx(snappedf(speed,.01),snappedf(actual_speed,.01))
	if count != enemy_count or status.text.is_empty():
		status.text = "%02d bersagli nella sandbox" % count
	enemy_count = count
	state = weapon_state
	fps = draw_fps
	animations = anim_view
	running_icon = run_icon
	visible_fps = next_fps
	current = clip
	actual_speed = speed
	if changed:
		queue_redraw()

func set_mission_brief(value: PackedStringArray) -> void:
	if value==mission_brief:
		return
	mission_brief=value
	queue_redraw()

func set_mission_grapple(value: Vector2) -> void:
	if value!=mission_grapple:
		mission_grapple=value
		queue_redraw()

func mission_card() -> Rect2:
	return Rect2(safe_margin.x+12,safe_margin.y+119,minf(318.0,size.x*.46),59)

func mission_button() -> Rect2:
	var card := mission_card()
	return Rect2(card.position+Vector2(0,card.size.y+5),Vector2(minf(card.size.x,192.0),48))

func set_wave_status(value: String) -> void:
	if wave_status!=value:
		wave_status = value
		queue_redraw()

func set_abilities(charge: Vector2, hint: String) -> void:
	if charge != ability_charge or hint != ability_hint:
		ability_charge = charge
		ability_hint = hint
		queue_redraw()

func restore_options() -> void:
	for key in ["infinite","recovery","physical"]:
		(toggles[key] as CheckButton).set_pressed_no_signal(key!="infinite")

func show_panels(admin: bool, paused: bool) -> void:
	var was_modal := show_admin or in_pause
	var modal := admin or paused
	if show_admin!=admin or in_pause!=paused:
		release_all()
		header_mouse = &""
	if was_modal!=modal:
		# Let Godot route the real touch press and release to the focused popup
		# window as well as to ordinary panel buttons.
		release_emulation = not modal and not prior_touch_emulation and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		Input.emulate_mouse_from_touch = modal or prior_touch_emulation or release_emulation
	show_admin = admin
	in_pause = paused
	if not admin:
		ai_menu_open = false
	menu.visible = admin and not ai_menu_open
	if ai_menu!=null:
		if ai_menu.visible and not (admin and ai_menu_open):
			ai_menu.close_popups()
		ai_menu.visible = admin and ai_menu_open
	pause_menu.visible = paused
	if paused:
		pause_menu.position = size*0.5-pause_menu.size*0.5
	queue_redraw()

func release_all() -> void:
	origins.clear()
	input.vehicle_brake = false
	input.cancel_attack()
	joy_id = -1
	look_id = -1
	joy = Vector2.ZERO
	input.stick = Vector2.ZERO
	queue_redraw()
	if not run_toggle:
		input.touch_running = false

func _notification(what: int) -> void:
	if input and (what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_APPLICATION_PAUSED):
		release_all()
		header_mouse = &""
		finish_touch_emulation()

func finish_touch_emulation() -> void:
	if release_emulation:
		release_emulation = false
		Input.emulate_mouse_from_touch = prior_touch_emulation

func _input(event: InputEvent) -> void:
	if input == null or not is_visible_in_tree():
		return
	var modal := show_admin or in_pause
	if release_emulation and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		finish_touch_emulation()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE:
		if event.pressed:
			header_mouse = header_at(event.position) if modal or event.device!=InputEvent.DEVICE_ID_EMULATION else &""
			if header_mouse!=&"":
				get_viewport().set_input_as_handled()
		elif header_mouse!=&"":
			if header_at(event.position)==header_mouse:
				command.emit(header_mouse)
			header_mouse = &""
			get_viewport().set_input_as_handled()
	if modal:
		return
	if event is InputEventScreenTouch:
		var id: int = event.index
		queue_redraw()
		if event.canceled or not event.pressed:
			var action: StringName = origins.get(id,&"")
			var was_running := action == &"run"
			origins.erase(id)
			if action==&"vehicle_brake":
				input.vehicle_brake = &"vehicle_brake" in origins.values()
			if was_running and not run_toggle:
				input.touch_running = &"run" in origins.values()
			if id == joy_id:
				joy_id = -1
				joy = Vector2.ZERO
				input.stick = Vector2.ZERO
				get_viewport().set_input_as_handled()
			if id == look_id:
				look_id = -1
				get_viewport().set_input_as_handled()
			return
		var header := header_at(event.position)
		if header!=&"":
			command.emit(header)
			get_viewport().set_input_as_handled()
			return
		if event.position.distance_to(joy_home) < 103.0 and joy_id == -1:
			joy_id = id
			update_joy(event.position)
		else:
			var action := button_at(event.position)
			if action != &"":
				origins[id] = action
				if action == &"vehicle_brake":
					input.vehicle_brake = true
				elif action == &"run":
					input.touch_running = not input.touch_running if run_toggle else true
				else:
					input.push(action)
			elif event.position.x > size.x*.39 and look_id == -1:
				look_id = id
		get_viewport().set_input_as_handled()
	if event is InputEventScreenDrag:
		if event.index == joy_id:
			update_joy(event.position)
		elif event.index == look_id:
			input.looking += event.relative * 1.65
		else:
			return
		get_viewport().set_input_as_handled()

func header_at(pos: Vector2) -> StringName:
	if not desktop and not show_admin and not in_pause and mission_brief.size()==3 and not mission_brief[2].is_empty() and mission_button().has_point(pos):
		return &"mission"
	for key in at:
		if key == &"admin" and not can_admin:
			continue
		if (at[key] as Rect2).has_point(pos):
			return key
	return &""

func button_at(pos: Vector2) -> StringName:
	for key in buttons:
		var spot: Array = buttons[key]
		if pos.distance_to(spot[0]) <= spot[1]+5.0:
			return key
	return &""

func update_joy(pos: Vector2) -> void:
	var drift := (pos-joy_home).limit_length(61)
	joy = drift
	queue_redraw()
	var magnitude := drift.length()/61.0
	input.stick = drift.normalized()*maxf(0,(magnitude-.13)/.87)

func _draw() -> void:
	if input == null:
		return
	var font := get_theme_default_font()
	var anchor := Vector2(safe_margin.x,safe_margin.y)
	draw_rect(Rect2(anchor,Vector2(3,43)),ACCENT)
	if not wave_status.is_empty():
		draw_string(font,anchor+Vector2(13,69),wave_status,HORIZONTAL_ALIGNMENT_LEFT,-1,14,ACCENT)
	draw_string(font,anchor+Vector2(13,17),map_heading,HORIZONTAL_ALIGNMENT_LEFT,-1,18,INK)
	if vehicle_label.is_empty():
		var weapon: String = ["PUGNI", "ESTRAZIONE", "ARTIGLI", "RETRAZIONE"][state]
		draw_string(font,anchor+Vector2(13,39),"%02d BERSAGLI   ·   %s" % [enemy_count,weapon],HORIZONTAL_ALIGNMENT_LEFT,-1,13,
			ACCENT if state != ClawRig.State.RETRACTED else INK)
	else:
		draw_string(font,anchor+Vector2(13,39),vehicle_label,HORIZONTAL_ALIGNMENT_LEFT,-1,15,ACCENT)
	for key in at:
		if key == &"admin" and not can_admin:
			continue
		var rect: Rect2 = at[key]
		var background := header_active if key == &"admin" and show_admin else header_idle
		background.draw(get_canvas_item(),rect)
		var center := rect.get_center()
		if key == &"admin":
			center_text(font,"ADMIN",center+Vector2(0,5),16,INK)
		elif in_pause:
			draw_colored_polygon(PackedVector2Array([center+Vector2(-5,-7),center+Vector2(-5,7),center+Vector2(7,0)]),INK)
		else:
			draw_line(center+Vector2(-3,-6),center+Vector2(-3,6),INK,2.1,true)
			draw_line(center+Vector2(3,-6),center+Vector2(3,6),INK,2.1,true)

	if health<100.0:
		draw_rect(Rect2(anchor+Vector2(13,49),Vector2(174,5)),Color("#233440"))
		draw_rect(Rect2(anchor+Vector2(13,49),Vector2(174*health/100.0,5)),Color("#e79a77"))
	if fps or animations:
		var line := 73.0 if wave_status.is_empty() else 92.0
		if fps:
			draw_string(font,anchor+Vector2(13,line),"%d FPS  ·  60 Hz fisica" % visible_fps,HORIZONTAL_ALIGNMENT_LEFT,-1,15,ACCENT)
			line += 23.0
		if animations:
			draw_string(font,anchor+Vector2(13,line),"%s  ·  %.2f m/s" % ["locomotion" if current == &"" else current,actual_speed],
				HORIZONTAL_ALIGNMENT_LEFT,-1,15,ACCENT)
	if show_admin or in_pause:
		return
	if mission_brief.size()==3 and not mission_brief[0].is_empty():
		var card := mission_card()
		header_idle.draw(get_canvas_item(),card)
		draw_string(font,card.position+Vector2(12,21),mission_brief[0],HORIZONTAL_ALIGNMENT_LEFT,card.size.x-24,16,ACCENT)
		draw_string(font,card.position+Vector2(12,45),mission_brief[1],HORIZONTAL_ALIGNMENT_LEFT,card.size.x-24,15,INK)
		if not mission_brief[2].is_empty():
			var rect := mission_button()
			header_active.draw(get_canvas_item(),rect)
			if mission_grapple.x>=0.0:
				var lane:=Rect2(rect.position+Vector2(10.0,rect.size.y-10.0),Vector2(rect.size.x-20.0,4.0))
				draw_rect(lane,Color("#263440"))
				draw_rect(Rect2(lane.position,Vector2(lane.size.x*mission_grapple.x,4.0)),ACCENT)
				draw_rect(Rect2(rect.position-Vector2(0.0,2.0),Vector2(rect.size.x*mission_grapple.y,2.0)),Color("#ffd58c"))
			center_text(font,("[G]  " if desktop else "")+mission_brief[2],rect.get_center()+Vector2(0,3 if mission_grapple.x>=0.0 else 5),16,INK)
	var bars := Vector2(size.x * 0.5 - 102.0, safe_margin.y)
	draw_ability_bar(font, bars, "RAGE  [R]" if desktop else "RAGE", ability_charge.x, RAGE_COLOR)
	draw_ability_bar(font, bars + Vector2(108.0,0), "FOCUS  [F]" if desktop else "FOCUS", ability_charge.y, FOCUS_COLOR)
	if not ability_hint.is_empty():
		center_text(font,ability_hint,bars+Vector2(102,58),14,INK)
	draw_touch_controls(font)
	if desktop:
		var hint := "WASD   ·   SPAZIO FRENO   ·   E SCENDI   ·   ESC" if is_driving else "WASD   ·   SHIFT   ·   SPAZIO   ·   CLICK   ·   Q   ·   F1   ·   ESC"
		if is_driving and civilian_horn:
			hint += "   ·   H CLACSON"
		center_text(font,hint,Vector2(size.x*.5,size.y-safe_margin.w),12,INK)

func draw_touch_controls(font: Font, interaction_label := "") -> void:
	draw_circle(joy_home,72,Color(.04,.07,.10,.53),true,-1,true)
	draw_arc(joy_home,72,0,TAU,64,Color(.83,.90,.96,.53),1.5,true)
	draw_arc(joy_home,55,0,TAU,64,Color(.83,.90,.96,.23),1,true)
	draw_circle(joy_home+joy,25,Color(.85,.91,.96,.53 if joy_id >= 0 else .30),true,-1,true)
	draw_arc(joy_home+joy,25,0,TAU,36,Color(.95,.97,1,.65),1.4,true)
	for key in buttons:
		var spot: Array = buttons[key]
		var point: Vector2 = spot[0]
		var radius: float = spot[1]
		var on: bool = key in origins.values() or (key == &"run" and running_icon) or (key == &"claws" and state != ClawRig.State.RETRACTED)
		draw_circle(point,radius,Color(.27,.20,.12,.92) if on else TOUCH_PLATE,true,-1,true)
		draw_arc(point,radius,0,TAU,64,ACCENT if on else Color(.82,.90,.96,.67),1.8,true)
		if key == &"rage" or key == &"focus_ability":
			var is_rage: bool = key == &"rage"
			var charge := clampf(ability_charge.x if is_rage else ability_charge.y,0.0,1.0)
			var tint := RAGE_COLOR if is_rage else FOCUS_COLOR
			draw_arc(point,radius-4.0,-PI*.5,PI*1.5,64,CHARGE_TRACK,3.0,true)
			if charge > 0.0:
				draw_arc(point,radius-4.0,-PI*.5,-PI*.5+TAU*charge,maxi(3,ceili(64*charge)),tint,3.0,true)
			draw_ability_icon(point-Vector2(0,9),is_rage,tint)
			center_text(font,"RAGE" if is_rage else "FOCUS",point+Vector2(0,15),13,INK)
			continue
		draw_icon(point-Vector2(0,11 if key == &"heavy" else 8),key,on)
		var label: String = {&"attack":"ATTACCO",&"heavy":"PESANTE",&"claws":"ARTIGLI",&"jump":"SALTO",&"run":("SPRINT" if quadruped else "CORSA"),
			&"vehicle":("SCENDI" if is_driving else "SALI") if interaction_label.is_empty() else interaction_label,
			&"vehicle_brake":"FRENO",&"horn":"CLACSON"}[key]
		var caption_baseline := 24 if key == &"attack" else (16 if key == &"heavy" else (18 if key == &"run" else 20))
		var caption_size := 15 if key == &"attack" else (12 if key == &"heavy" else 13)
		center_text(font,label,point+Vector2(0,caption_baseline),caption_size,INK)

func draw_ability_icon(point: Vector2, is_rage: bool, tint: Color) -> void:
	if is_rage:
		var bolt := PackedVector2Array([Vector2(-1,-10),Vector2(-8,1),Vector2(-1,1),
			Vector2(-3,10),Vector2(8,-2),Vector2(1,-2),Vector2(4,-10)])
		for i in bolt.size():
			bolt[i] += point
		draw_colored_polygon(bolt,tint)
	else:
		draw_arc(point,7,0,TAU,32,tint,1.8,true)
		draw_circle(point,2.3,tint,true,-1,true)
		for direction: Vector2 in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
			draw_line(point+direction*8.0,point+direction*11.0,tint,1.8,true)

func draw_ability_bar(font: Font, point: Vector2, title: String, charge: float, color: Color) -> void:
	draw_rect(Rect2(point,Vector2(96,34)),GLASS)
	center_text(font,title,point+Vector2(48,17),12,INK)
	draw_rect(Rect2(point+Vector2(8,24),Vector2(80,4)),Color("#233440"))
	draw_rect(Rect2(point+Vector2(8,24),Vector2(80*charge,4)),color)

func center_text(font: Font, value: String, p: Vector2, height: int, tint: Color) -> void:
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,height).x
	draw_string(font,p-Vector2(width*.5,0),value,HORIZONTAL_ALIGNMENT_LEFT,-1,height,tint)

func draw_icon(pos: Vector2, key: StringName, on: bool) -> void:
	var color := ACCENT if on else INK
	if key==&"horn":
		draw_polyline(PackedVector2Array([pos+Vector2(-12,-4),pos+Vector2(-7,-4),pos+Vector2(2,-9),pos+Vector2(2,9),pos+Vector2(-7,4),pos+Vector2(-12,4),pos+Vector2(-12,-4)]),color,2.0,true)
		for i in [7,11]:
			draw_arc(pos+Vector2(1,0),i,-.65,.65,13,color,1.8,true)
	elif key==&"vehicle_brake":
		draw_rect(Rect2(pos-Vector2(10,9),Vector2(20,18)),color,false,2)
		draw_line(pos-Vector2(7,0),pos+Vector2(7,0),color,2,true)
	elif key==&"vehicle":
		draw_rect(Rect2(pos-Vector2(11,10),Vector2(15,21)),color,false,2)
		draw_line(pos+Vector2(-1,0),pos+Vector2(13,0),color,2,true)
		draw_polyline(PackedVector2Array([pos+Vector2(8,-5),pos+Vector2(13,0),pos+Vector2(8,5)]),color,2,true)
	elif key==&"heavy":
		draw_icon(pos-Vector2(0,5),&"attack",on)
		draw_line(pos+Vector2(-12,14),pos+Vector2(12,14),color,2.4,true)
	elif key == &"claws" or (key == &"attack" and state == ClawRig.State.EXTENDED):
		for i in [-1,1]:
			var p := pos + Vector2(i*5,0)
			draw_polyline(PackedVector2Array([p+Vector2(-7,12),p+Vector2(-1,2),p+Vector2(7,-12)]),color,2.4,true)
	elif key == &"attack":
		draw_polyline(PackedVector2Array([pos+Vector2(-16,0),pos+Vector2(-16,-10),pos+Vector2(14,-10),
			pos+Vector2(17,-4),pos+Vector2(14,8),pos+Vector2(7,14),pos+Vector2(-8,14),pos+Vector2(-16,0)]),color,2.5,true)
		for i in [-1,0,1]:
			draw_line(pos+Vector2(i*7,-10),pos+Vector2(i*7,-1),color,1.9,true)
	elif key == &"jump":
		draw_line(pos+Vector2(0,-12),pos+Vector2(0,12),color,2.6,true)
		draw_polyline(PackedVector2Array([pos+Vector2(-9,-2),pos+Vector2(0,-12),pos+Vector2(9,-2)]),color,2.6,true)
	else:
		for i in [-6,3]:
			draw_polyline(PackedVector2Array([pos+Vector2(i-4,-9),pos+Vector2(i+3,0),pos+Vector2(i-4,9)]),color,2.6,true)

static func style_box(bg: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	style.content_margin_left = 14
	style.content_margin_right = 14
	return style

func build_panels() -> void:
	menu = PanelContainer.new()
	menu.custom_minimum_size.x = 378
	menu.add_theme_stylebox_override(&"panel",style_box(Color("#142432"),Color("#536977"),16))
	add_child(menu)
	var content := VBoxContainer.new()
	development_content = content
	content.add_theme_constant_override(&"separation",7)
	menu.add_child(content)
	heading = label("Pannello di sviluppo",22)
	content.add_child(heading)
	status = label("",13,MUTED)
	content.add_child(status)
	row(content,[["+1","spawn:1"],["+5","spawn:5"],["+10","spawn:10"],["+20","spawn:20"]])
	row(content,[["Rimuovi tutti","remove"],["Cura bersagli","restore"]])
	row(content,[["Reset giocatore","recenter"],["Reset sandbox","reset"]])
	row(content,[["Avvia / riavvia ondate","waves_start"],["Ferma ondate","waves_stop"]])
	row(content,[["Laboratorio combattimento","lab"],["IA e fazioni","ai_menu"]])
	content.add_child(label("FISICA E PRESTAZIONI",12,ACCENT))
	row(content,[["0,25×","quarter"],["0,5×","half"],["1×","normal"]])
	var columns := HBoxContainer.new()
	content.add_child(columns)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	columns.add_child(left)
	columns.add_child(right)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for spec in [["Salute infinita","infinite",false],["Recupero ragdoll","recovery",true],["Reazioni fisiche","physical",true],["Limite 30 FPS","power",false]]:
		toggle(left,spec)
	for spec in [["FPS","fps",false],["Hitbox","hitboxes",false],["Collider","colliders",false],
			["Animazioni","animation",false],["Traiettorie","trajectories",false]]:
		toggle(right,spec)
	menu.hide()
	pause_menu = PanelContainer.new()
	pause_menu.custom_minimum_size = Vector2(335,121)
	pause_menu.add_theme_stylebox_override(&"panel",style_box(Color("#142432"),Color("#536977"),16))
	add_child(pause_menu)
	var box := VBoxContainer.new()
	pause_menu.add_child(box)
	subheading = label("Sandbox in pausa",24)
	subheading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(subheading)
	row(box,[["Riprendi","pause"]])
	if not alternate_map_title.is_empty():
		row(box,[[alternate_map_title,"change_map"]])
	if not island_switch_title.is_empty():
		row(box,[[island_switch_title,"switch_island"]])
	if offer_prologue:
		row(box,[["Gioca il prologo","play_prologue"]])
	pause_menu.hide()

func add_market_shortcut(in_pause_menu := false) -> void:
	var panel := pause_menu.get_child(0) as VBoxContainer if in_pause_menu else development_content
	row(panel,[["Rapina · Mercato del Ponte","practice_market"]])
	panel.move_child(panel.get_child(-1),2)

func add_weather_controls() -> void:
	row(development_content,[["Prova meteo","weather_preview"],["Meteo automatico","weather_auto"]])

func set_weather_readout(title: String, forecast_text: String) -> void:
	if not is_instance_valid(weather_readout):
		var panel := pause_menu.get_child(0) as VBoxContainer
		weather_readout=label(title,15,ACCENT)
		weather_forecast=label(forecast_text,12,MUTED)
		for item in [weather_readout,weather_forecast]:
			item.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			panel.add_child(item)
			panel.move_child(item,1 if item==weather_readout else 2)
	if weather_readout.text!=title:
		weather_readout.text=title
	if weather_forecast.text!=forecast_text:
		weather_forecast.text=forecast_text
	if in_pause:
		pause_menu.position=size*.5-pause_menu.size*.5

func label(value: String, height: int, color := INK) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override(&"font_size",height)
	item.add_theme_color_override(&"font_color",color)
	return item

func row(panel: VBoxContainer, entries: Array) -> void:
	var group := HBoxContainer.new()
	panel.add_child(group)
	for spec in entries:
		var button := Button.new()
		button.text = spec[0]
		button.custom_minimum_size.y = 44
		button.add_theme_font_size_override(&"font_size",14)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_stylebox_override(&"normal",style_box(Color("#223842"),Color("#435862"),7))
		button.add_theme_stylebox_override(&"hover",style_box(Color("#344c58"),Color("#678493"),7))
		button.add_theme_stylebox_override(&"pressed",style_box(Color("#58472e"),ACCENT,7))
		button.pressed.connect(func(): command.emit(spec[1]))
		group.add_child(button)

func toggle(panel: VBoxContainer, spec: Array) -> void:
	var button := CheckButton.new()
	button.text = spec[0]
	button.button_pressed = spec[2]
	button.add_theme_font_size_override(&"font_size",13)
	button.custom_minimum_size.y = 34
	button.toggled.connect(func(_value: bool): command.emit(spec[1]))
	panel.add_child(button)
	toggles[spec[1]] = button
