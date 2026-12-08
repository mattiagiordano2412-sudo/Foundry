extends CenterContainer
## A short reconstruction of the common moment before either outcome.
## The phone renders only this small set, framed from the encounter's witness.
const Actor := preload("res://scripts/missions/shop_robbery_actor.gd")
const Player := preload("res://assets/characters/player.glb")
const Cemento := preload("res://scripts/ui/cemento_theme.gd")
const LENGTH := 4.0

var screen := SubViewport.new()
var set_root := Node3D.new()
var camera := Camera3D.new()
var stamp := Label.new()
var hero: Node3D
var robber: Node3D
var eye: Vector3
var counter: Vector3
var approach: Vector3
var arrival: Vector3
var clerk_mark: Vector3
var elapsed := 0.0
var active := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 32
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var phone := PanelContainer.new()
	phone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phone.add_theme_stylebox_override("panel", Cemento.plate(Color("#131719"), Color("#495156"), 3, 10.0))
	add_child(phone)
	var picture := TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var frame := VBoxContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phone.add_child(frame)
	var display := Control.new()
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(display)
	display.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stamp.position = Vector2(12, 8)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_theme_font_size_override("font_size", 14)
	stamp.add_theme_color_override("font_color", Color("#ffb0aa"))
	stamp.add_theme_color_override("font_shadow_color", Color("#101518"))
	stamp.add_theme_constant_override("shadow_offset_y", 2)
	display.add_child(stamp)
	var label := Label.new()
	label.text = "Ricostruzione · Ripresa del testimone"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 15)
	frame.add_child(label)
	screen.size = Vector2i(336, 188)
	screen.own_world_3d = true
	screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(screen)
	screen.add_child(set_root)
	set_root.add_child(camera)
	picture.texture = screen.get_texture()
	display.custom_minimum_size = Vector2(504, 282)
	resized.connect(func():
		display.custom_minimum_size = Vector2(504, 282) * clampf(minf(size.x / 690.0, size.y / 495.0), .35, 1.0))
	hide()

func play(encounter: Node3D) -> void:
	if not is_instance_valid(encounter):
		return
	stop()
	var mark: Vector3 = encounter.world_point(&"witness")
	var shop_counter: Vector3 = encounter.world_point(&"counter")
	var door: Vector3 = encounter.world_point(&"entry")
	var inside := Basis.looking_at((shop_counter - mark).slide(Vector3.UP).normalized(), Vector3.UP)
	eye = Vector3(0, 1.46, 0)
	counter = inside.inverse() * (shop_counter - mark)
	counter.y = 0.0
	clerk_mark = inside.inverse() * (encounter.world_point(&"clerk") - mark)
	clerk_mark.y = 0.0
	var door_local := inside.inverse() * (door - mark)
	var across := signf(door_local.x) if absf(door_local.x) > .3 else 1.0
	approach = counter + Vector3(across * 3.2, 0, 2.0)
	arrival = counter + Vector3(across * .95, 0, .86)
	camera.fov = 52.0
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-48, -22, 0)
	light.light_energy = 1.1
	light.shadow_enabled = true
	set_root.add_child(light)
	var fill := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#25272b")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#c5d5dc")
	environment.ambient_light_energy = .66
	fill.environment = environment
	set_root.add_child(fill)
	dress(encounter.name == &"FuelShopRobbery")
	var actor := Actor.new()
	set_root.add_child(actor)
	actor.position = counter
	actor.configure(&"robber")
	actor.look_at(clerk_mark, Vector3.UP, true)
	actor.play_role(&"demand")
	robber = actor
	var clerk := Actor.new()
	set_root.add_child(clerk)
	clerk.position = clerk_mark
	clerk.configure(&"clerk")
	clerk.look_at(counter, Vector3.UP, true)
	clerk.play_role(&"startle")
	hero = Player.instantiate() as Node3D
	set_root.add_child(hero)
	hero.position = approach
	hero.look_at(arrival, Vector3.UP, true)
	var animation := hero.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if is_instance_valid(animation) and animation.has_animation(&"walk_cycle"):
		animation.play(&"walk_cycle")
	active = true
	set_presented(true)
	advance(0.0)

func dress(fuel: bool) -> void:
	box(Vector3(0, -.06, -2.0), Vector3(18, .12, 17), Color("#585958"))
	box(counter + Vector3(0, 1.55, -3.0), Vector3(16, 4.5, .14), Color("#687677") if fuel else Color("#87695d"))
	box(counter + Vector3(.32, .54, -.67), Vector3(3.2, 1.08, .73), Color("#345250") if fuel else Color("#84624a"))
	box(counter + Vector3(.32, 1.11, -.67), Vector3(3.35, .066, .85), Color("#cebb9d"))
	box(counter + Vector3(.66, 1.23, -.75), Vector3(.34, .24, .20), Color("#2a3033"))
	for i in 3:
		box(counter + Vector3(1.7, .45 + i * .48, -2.63), Vector3(2.8, .055, .42), Color("#454745"))
		for j in 6:
			box(counter + Vector3(.55 + j * .43, .58 + i * .48, -2.58), Vector3(.17, .22, .21),
				[Color("#caba7c"), Color("#a56d61"), Color("#789a8d")][(i+j)%3])
	var venue := Label3D.new()
	venue.text = "PINE FUEL" if fuel else "MERCATO DEL PONTE"
	venue.font = Cemento.DISPLAY
	venue.font_size = 60
	venue.pixel_size = .007
	venue.position = counter + Vector3(-.4, 2.48, -2.89)
	set_root.add_child(venue)

func box(at: Vector3, dimensions: Vector3, color: Color) -> void:
	var shape := BoxMesh.new()
	shape.size = dimensions
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = .91
	shape.material = material
	var model := MeshInstance3D.new()
	model.mesh = shape
	model.position = at
	set_root.add_child(model)

func advance(delta: float) -> void:
	if not active:
		return
	elapsed += delta
	if elapsed >= LENGTH:
		stop()
		return
	stamp.text = "●  REC   00:0%d" % int(elapsed)
	var approach_weight := smoothstep(.60, 2.35, elapsed)
	hero.position = approach.lerp(arrival, approach_weight)
	if approach_weight >= 1.0:
		var animation := hero.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if is_instance_valid(animation) and animation.has_animation(&"idle_neutral") and animation.current_animation != "idle_neutral":
			animation.play(&"idle_neutral", .14)
	var clerk_yaw := atan2(clerk_mark.x - counter.x, clerk_mark.z - counter.z)
	var hero_yaw := atan2(hero.position.x - counter.x, hero.position.z - counter.z)
	robber.rotation.y = lerp_angle(clerk_yaw, hero_yaw, smoothstep(1.14, 2.40, elapsed))
	var bump := sin(elapsed * 12.0) * exp(-elapsed * 1.6)
	var lens := eye + Vector3(sin(elapsed * 4.3) * .026, bump * .079, 0)
	camera.look_at_from_position(lens, counter + Vector3(.37 * approach_weight, 1.13, 0), Vector3.UP)
	camera.rotation.z = .028 * sin(elapsed * 6.1)

func set_presented(allowed: bool) -> void:
	visible = allowed and active
	set_root.process_mode = Node.PROCESS_MODE_INHERIT if visible else Node.PROCESS_MODE_DISABLED
	screen.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if visible else SubViewport.UPDATE_DISABLED

func stop() -> void:
	active = false
	elapsed = 0.0
	set_presented(false)
	for child in set_root.get_children():
		if child != camera:
			set_root.remove_child(child)
			child.queue_free()
