extends CenterContainer
## Four seconds from the witness, reconstructed in a small independent set.
const Actor := preload("res://scripts/missions/shop_robbery_actor.gd")
const Player := preload("res://assets/characters/player.glb")
const Finish := preload("res://scripts/graphics/production_finish.gd")
const Cemento := preload("res://scripts/ui/cemento_theme.gd")
const LENGTH := 4.0
const FRAME := Vector2i(480, 270)
const COUNTER_DEPTH := -4.58

var screen := SubViewport.new()
var set_root := Node3D.new()
var camera := Camera3D.new()
var stamp := Label.new()
var display := Control.new()
var hero: Node3D
var robber: Actor
var clerk: Actor
var hero_motion: AnimationPlayer
var hero_shadow: MeshInstance3D
var side := 1.0
var entrance: Vector3
var approach: Vector3
var arrival: Vector3
var elapsed := 0.0
var active := false
var boxes := {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 32
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var phone := PanelContainer.new()
	phone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phone.add_theme_stylebox_override("panel", Cemento.plate(Color("#14191c"), Color("#5b6568"), 8, 8.0))
	add_child(phone)
	var frame := VBoxContainer.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	phone.add_child(frame)
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(display)
	var picture := TextureRect.new()
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	display.add_child(picture)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stamp.position = Vector2(12, 9)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_theme_font_size_override("font_size", 15)
	stamp.add_theme_color_override("font_color", Color("#ffe4d9"))
	stamp.add_theme_stylebox_override("normal", Cemento.plate(Color("#161a1bdc"), Color.TRANSPARENT, 4, 6.0))
	display.add_child(stamp)
	var label := Label.new()
	label.text = "Ricostruzione"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 16)
	frame.add_child(label)
	screen.size = FRAME
	screen.own_world_3d = true
	screen.use_hdr_2d = false
	screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(screen)
	screen.add_child(set_root)
	set_root.add_child(camera)
	picture.texture = screen.get_texture()
	resized.connect(fit_frame)
	fit_frame()
	hide()

func fit_frame() -> void:
	var width := minf(724.0, minf(size.x - 42.0, size.y * 1.06))
	display.custom_minimum_size = Vector2(maxf(width, 120.0), maxf(width, 120.0) * 9.0 / 16.0)
	queue_redraw()

func _draw() -> void:
	# Keeps touch UI behind the presentation without changing any HUD state or input.
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101619b5"))

func play(encounter: Node3D) -> void:
	if not is_instance_valid(encounter):
		return
	stop()
	var witness: Vector3 = encounter.world_point(&"witness")
	var counter: Vector3 = encounter.world_point(&"counter")
	var door: Vector3 = encounter.world_point(&"entry")
	var sight := (counter - witness).slide(Vector3.UP).normalized()
	var door_side := (door - witness).dot(sight.cross(Vector3.UP))
	side = -1.0 if door_side < 0 else 1.0
	entrance = Vector3(side * 2.45, 0, -6.7)
	approach = entrance + Vector3(0, 0, .48)
	arrival = Vector3(side * .98, 0, -3.27)

	camera.fov = 58.0
	camera.current = true
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, -side * 26, 0)
	light.light_energy = .84
	set_root.add_child(light)
	var fill := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#75939e")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d0d6df")
	environment.ambient_light_energy = .65
	fill.environment = environment
	set_root.add_child(fill)
	dress(encounter.name == &"FuelShopRobbery")

	clerk = cast(&"clerk", Vector3(-side * 1.52, 0, -5.07))
	robber = cast(&"robber", Vector3(-side * .23, 0, -3.84))
	clerk.look_at(robber.position, Vector3.UP, true)
	clerk.play_role(&"startle")
	robber.look_at(clerk.position, Vector3.UP, true)
	robber.play_role(&"demand")
	hero = Player.instantiate() as Node3D
	set_root.add_child(hero)
	Finish.dress(hero, 0, Color.WHITE)
	hero_motion = hero.find_child("AnimationPlayer", true, false) as AnimationPlayer
	hero.position = approach
	hero.look_at(arrival, Vector3.UP, true)
	var shade := contact_shadow()
	shadow_at(robber.position, shade)
	shadow_at(clerk.position, shade)
	hero_shadow = shadow_at(hero.position, shade)
	if is_instance_valid(hero_motion):
		hero_motion.play(&"idle_neutral")
	active = true
	set_presented(true)
	advance(0.0)

func cast(role: StringName, at: Vector3) -> Actor:
	var actor := Actor.new()
	set_root.add_child(actor)
	actor.position = at
	actor.configure(role)
	return actor

func dress(fuel: bool) -> void:
	var cream := Color("#d2cdb4")
	var paint := Color("#29564d") if fuel else Color("#675046")
	var stripe := Color("#d8a340")
	var frame := Color("#283738")
	var glass := Color("#a3b8b4")
	box(Vector3(0, -.065, -3.4), Vector3(11, .13, 9), Color("#666b62"))
	for i in 8:
		box(Vector3(0, .004, -i - .25), Vector3(11, .007, .019), Color("#596059"))
	for i in range(-5, 6):
		box(Vector3(i, .006, -3.8), Vector3(.018, .008, 7.8), Color("#596059"))
	box(Vector3(-side * 2.25, 1.40, -6.85), Vector3(6.7, 2.80, .16), cream)
	box(Vector3(side * 4.36, 1.40, -6.85), Vector3(1.75, 2.80, .16), cream)
	box(Vector3(0, 2.65, -6.72), Vector3(11, .54, .23), paint)
	box(Vector3(0, 2.34, -6.58), Vector3(10.9, .063, .034), stripe)
	box(Vector3(0, 2.92, -3.1), Vector3(11, .13, 8), Color("#777d70"))
	for x in [-5.42, 5.42]:
		box(Vector3(x, 1.38, -3.37), Vector3(.14, 2.76, 6.85), Color("#a6aaa0"))
		box(Vector3(x, .36, -3.37), Vector3(.165, .70, 6.85), paint)
	for x in [-2.4, 1.42]:
		box(Vector3(x, 2.82, -4.4), Vector3(1.65, .05, .26), Color("#f0e5c4"))

	# Entrance and forecourt are part of the filmed set, never live map geometry.
	box(entrance + Vector3(0, .015, 0), Vector3(2.4, .04, 1.65), frame)
	for x in [-1.22, 1.22]:
		box(entrance + Vector3(x, 1.15, 0), Vector3(.11, 2.3, .15), frame)
	box(entrance + Vector3(0, 2.24, 0), Vector3(2.52, .12, .15), frame)
	box(entrance + Vector3(side * .95, 1.0, .11), Vector3(.48, .064, .12), glass)
	box(entrance + Vector3(-side * 2.25, 1.51, .093), Vector3(.43, .27, .025), paint)
	box(entrance + Vector3(-side * 2.25, 1.52, .108), Vector3(.32, .026, .016), stripe)
	box(entrance + Vector3(0, -.03, -1.36), Vector3(4, .12, 3.9), Color("#8f9690"))
	box(entrance + Vector3(0, 2.37, -1.67), Vector3(4.5, .28, 1.74), paint)
	box(entrance + Vector3(0, 2.25, -.83), Vector3(4.6, .08, .10), stripe)
	if fuel:
		var pump := entrance + Vector3(side * .73, 0, -.55)
		box(pump + Vector3.UP * .68, Vector3(.47, 1.36, .44), paint)
		box(pump + Vector3(0, 1.01, .23), Vector3(.32, .31, .035), cream)
		box(pump + Vector3(0, .66, .23), Vector3(.42, .10, .031), stripe)
		box(pump + Vector3(side * .25, .68, .01), Vector3(.065, .79, .09), frame)
	lettering("PINE FUEL" if fuel else "MERCATO DEL PONTE",
		Vector3(-side * .98, 2.62, -6.57), .0082, Color("#f2e7ca"))

	var bar := Vector3(-side * 1.19, 0, COUNTER_DEPTH)
	box(bar + Vector3.UP * .51, Vector3(2.96, 1.02, .75), paint)
	box(bar + Vector3(0, .62, .388), Vector3(2.79, .053, .02), stripe)
	box(bar + Vector3.UP * 1.035, Vector3(3.12, .085, .88), cream)
	box(bar + Vector3(-side * .72, 1.18, -.07), Vector3(.43, .22, .30), frame)
	box(bar + Vector3(-side * .72, 1.23, .088), Vector3(.30, .085, .014), glass)
	box(bar + Vector3(side * .42, 1.118, .31), Vector3(.30, .084, .19), Color("#bd8534"))

	var shelf := Vector3(-side * 2.24, 0, -6.48)
	box(shelf + Vector3.UP, Vector3(2.81, 2.02, .13), Color("#514f45"))
	var packages := [Color("#ccad59"), Color("#a45d49"), Color("#718c79"), Color("#d9ccb0")]
	for row in 3:
		var tier := shelf + Vector3(0, .50 + row * .54, .24)
		box(tier, Vector3(2.87, .08, .49), frame)
		for slot in 7:
			var height := .19 + .07 * ((slot + row) % 3)
			box(tier + Vector3(-1.11 + slot * .37, height * .5 + .042, .08),
				Vector3(.24, height, .23), packages[(slot + row * 2) % packages.size()])

	# The witness peers around this near shelf, with a sleeve braced on its edge.
	var rack := Vector3(-side * .99, 0, -1.65)
	box(rack + Vector3.UP * .71, Vector3(.44, .078, .90), frame)
	box(rack + Vector3(side * .19, .40, .17), Vector3(.07, .79, .09), frame)
	box(rack + Vector3(-side * .10, .89, -.17), Vector3(.27, .32, .24), Color("#7d6351"))
	box(rack + Vector3(-side * .10, .89, -.048), Vector3(.21, .075, .013), cream)
	witness_hand(rack)
	build_set_meshes()

func witness_hand(rack: Vector3) -> void:
	var shape := SphereMesh.new()
	shape.radial_segments = 8
	shape.rings = 4
	for i in 2:
		var tint := StandardMaterial3D.new()
		tint.albedo_color = Color("#a15840") if i == 0 else Color("#cba58f")
		var piece := MeshInstance3D.new()
		piece.mesh = shape
		piece.material_override = tint
		piece.position = rack + Vector3(side * (.12 + i * .112), .764, .22 - i * .063)
		piece.scale = Vector3(.32, .13, .18) if i == 0 else Vector3(.15, .076, .13)
		piece.rotation.y = side * .43
		set_root.add_child(piece)

func contact_shadow() -> PlaneMesh:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color("#21272879"), Color("#21272800")])
	var ink := GradientTexture2D.new()
	ink.width = 32
	ink.height = 32
	ink.fill = GradientTexture2D.FILL_RADIAL
	ink.fill_from = Vector2(.5, .5)
	ink.fill_to = Vector2(.98, .5)
	ink.gradient = grad
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = ink
	var plane := PlaneMesh.new()
	plane.size = Vector2(.81, .58)
	plane.material = material
	return plane

func shadow_at(at: Vector3, mesh: PlaneMesh) -> MeshInstance3D:
	var ink := MeshInstance3D.new()
	ink.mesh = mesh
	ink.position = at + Vector3(.06, .012, .04)
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_root.add_child(ink)
	return ink

func lettering(copy: String, at: Vector3, pixels: float, color: Color) -> void:
	var label := Label3D.new()
	label.text = copy
	label.font = Cemento.DISPLAY
	label.font_size = 66
	label.pixel_size = pixels
	label.position = at
	label.modulate = color
	label.outline_size = 0
	label.double_sided = false
	set_root.add_child(label)

func box(at: Vector3, dimensions: Vector3, color: Color) -> void:
	if not boxes.has(color):
		boxes[color] = []
	boxes[color].append(Transform3D(Basis.from_scale(dimensions), at))

func build_set_meshes() -> void:
	# One instanced draw per paint color, without scene lights that cast shadows.
	for color: Color in boxes:
		var instances: Array = boxes[color]
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = .92
		var shape := BoxMesh.new()
		shape.size = Vector3.ONE
		shape.material = material
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = shape
		batch.instance_count = instances.size()
		for i in instances.size():
			batch.set_instance_transform(i, instances[i])
		var model := MultiMeshInstance3D.new()
		model.multimesh = batch
		set_root.add_child(model)
	boxes.clear()

func advance(delta: float) -> void:
	if not active:
		return
	var before := elapsed
	elapsed += delta
	if elapsed >= LENGTH:
		stop()
		return
	stamp.text = "● REC  00:0%d" % int(elapsed)
	var approach_weight := smoothstep(.60, 2.40, elapsed)
	hero.position = approach.lerp(arrival, approach_weight)
	hero_shadow.position = hero.position + Vector3(.06, .012, .04)
	hero.visible = elapsed >= .63
	hero_shadow.visible = hero.visible
	if is_instance_valid(hero_motion):
		if before < .60 and elapsed >= .60:
			hero_motion.play(&"walk_cycle", .12, 1.37)
		if before < 2.40 and elapsed >= 2.40:
			hero_motion.play(&"unarmed_combat_idle", .16)
	if before < .80 and elapsed >= .80:
		clerk.play_role(&"handoff")
	if before < 1.70 and elapsed >= 1.70:
		robber.play_role(&"startle")
		clerk.play_role(&"startle")
	var toward_clerk := clerk.position - robber.position
	var toward_hero := hero.position - robber.position
	var walking := arrival - approach
	hero.rotation.y = lerp_angle(atan2(walking.x, walking.z), atan2(-toward_hero.x, -toward_hero.z),
		smoothstep(1.86, 2.64, elapsed))
	robber.rotation.y = lerp_angle(atan2(toward_clerk.x, toward_clerk.z), atan2(toward_hero.x, toward_hero.z),
		smoothstep(1.65, 2.33, elapsed))
	var rise := smoothstep(0.0, .65, elapsed)
	var lens := Vector3(-side * .13 * (1.0 - rise), lerpf(1.36, 1.54, rise), .05)
	lens.x += sin(elapsed * 4.3) * .019
	lens.y += sin(elapsed * 7.3) * .009
	camera.look_at_from_position(lens, Vector3(side * lerpf(.12, .39, approach_weight), 1.34, -4.46), Vector3.UP)
	camera.rotation.z = side * lerpf(-.062, -.014, rise) + .008 * sin(elapsed * 5.3)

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
