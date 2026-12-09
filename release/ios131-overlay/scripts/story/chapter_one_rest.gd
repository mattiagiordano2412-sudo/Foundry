extends Node3D
## Story-only staging. No changes to traversal, global camera or Focus ownership.
const State := preload("res://scripts/story/prologue_progress.gd").Chapter
const Civilian := preload("res://scripts/civilians/appearance.gd")
const Photo := preload("res://assets/prologue/joanne_memory.jpg")
const SUNSET := 18.45
const MORNING := 7.30

var story: Node3D
var world: Node3D
var site: Node3D
var passerby: Node3D
var walking := 0.0
var shot: Camera3D
var prop: Node
var hand: MeshInstance3D
var kind := &""
var elapsed := 0.0
var saved_block := false
var saved_physics := false
var saved_hud_ink := Color.WHITE
var start := Vector3.ZERO
var subject := Vector3.ZERO
var tinted := false
var door_wait := 0.0
var shot_target: Node3D
var crash_played := false

func setup(owner: Node3D, oasis: Node3D) -> void:
	story = owner
	world = owner.world
	site = oasis
	name = "ChapterOneRest"

func focus_target() -> Vector3:
	if not is_instance_valid(site):
		return Vector3.INF
	match story.phase:
		State.MOTEL: return story.motel
		State.MOTEL_ACCESS: return site.window_point()
		State.MOTEL_REST: return site.bed_point()
	return Vector3.INF

func tick(delta: float, at: Vector3, on_foot: bool, requested: bool) -> void:
	if not tinted and is_instance_valid(world.get("day_night")):
		set_hour(MORNING if story.phase == State.MOTEL_EXIT else SUNSET)
		tinted = true
	if kind != &"":
		advance_shot(delta)
		return
	if not is_instance_valid(site):
		story.objective("Trova un posto dove stare", "", Vector3.INF)
		return
	match story.phase:
		State.MOTEL:
			story.objective("Trova un posto dove stare", "Cerca un riparo nei dintorni.", Vector3.INF)
			if at.distance_to(story.motel) < 19.0:
				walk_by(delta, at, on_foot)
			elif is_instance_valid(passerby):
				clear_passerby()
		State.MOTEL_ACCESS:
			var door: Vector3 = site.door_point()
			var near_door := on_foot and at.distance_to(door) < 1.65
			door_wait = maxf(0.0, door_wait - delta)
			story.objective("Trova un accesso", "La porta è bloccata. Prova la finestra." if door_wait > 0 else
				"Controlla porte e finestre.", Vector3.INF, "Prova la porta" if near_door else "")
			if near_door and requested:
				door_wait = 5.0
				story.line("La maniglia non cede.", "", 2.0)
			if on_foot and site.in_room(at):
				story.checkpoint(State.MOTEL_REST, at)
		State.MOTEL_REST:
			var near_bed: bool = on_foot and site.in_room(at) and at.distance_to(site.bed_point()) < 1.60
			story.objective("Riparati per la notte", "Avvicinati al letto.", site.bed_point(), "Riposa" if near_bed else "")
			if requested and near_bed:
				begin_shot(&"sleep")
		State.MOTEL_EXIT:
			story.objective("Esci dal motel", "Torna fuori dalla finestra.", Vector3.INF)
			if on_foot and site.to_local(at).z > -2.29:
				story.checkpoint(State.VAN_CHASE, at)

func walk_by(delta: float, at: Vector3, on_foot: bool) -> void:
	if not is_instance_valid(passerby):
		passerby = Civilian.new()
		passerby.fit({"id": 12019, "height": 1.67, "stride": .45, "frame": 3, "cut": 1,
			"hair": 3, "hair_color": Color("#d5ab73"), "face": 6, "wardrobe": 10,
			"prop": -1, "fabric": Color("#c2c6bc"), "trouser_tone": Color("#333b47"),
			"accent": Color("#507d79")})
		add_child(passerby)
		var crown: Node3D = passerby.head_follow
		blob(crown, Vector3(0, .027, -.106), Vector3(.465, .429, .366), Color("#e0bc84"))
		walking = 0.0
	walking += delta * 1.15
	var moving_right := fposmod(walking, 10.0) < 5.0
	var x := pingpong(walking, 5.0) - 3.2
	passerby.global_position = site.to_global(Vector3(x, .12, .45))
	var direction: Vector3 = site.global_basis.x * (1.0 if moving_right else -1.0)
	passerby.look_at(passerby.global_position + direction, Vector3.UP, true)
	passerby.pose(delta, 1.15, 0, 0.0, 0.0)
	var offset := at - passerby.global_position
	if on_foot and offset.length() < 3.2 and offset.dot(direction) < -.25:
		begin_shot(&"mistake")

func begin_shot(beat: StringName) -> void:
	kind = beat
	elapsed = 0.0
	saved_block = world.control.blocked
	saved_physics = world.hero.is_physics_processing()
	saved_hud_ink = world.hud.self_modulate
	world.hud.self_modulate.a *= .28
	world.hud.release_all()
	world.control.discard_transient()
	world.control.blocked = true
	if kind != &"crash":
		world.hero.set_physics_process(false)
	story.objective("", "", Vector3.INF)
	shot = Camera3D.new()
	add_child(shot)
	shot.make_current()
	start = world.hero.global_position + Vector3.UP * 1.52
	if kind == &"mistake":
		subject = passerby.global_position
		var backing: Vector3 = passerby.global_basis.z
		start = subject - backing * 2.6 + Vector3.UP * 1.51
		shot.look_at_from_position(start, subject + Vector3.UP * 1.36)
		var picture := Sprite3D.new()
		picture.texture = Photo
		picture.pixel_size = .145 / float(Photo.get_height())
		picture.position = Vector3(-.25, -.115, -.57)
		picture.rotation.z = -.14
		picture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		picture.shaded = false
		shot.add_child(picture)
		prop = picture
		hand = blob(shot, Vector3(-.26, -.21, -.58), Vector3(.12, .22, .105), Color("#e1e4dc"))
	elif kind == &"sleep":
		subject = site.to_global(Vector3(0, 1.55, -3.2))
		start = site.to_global(Vector3(0, 2.55, 5.8))
		shot.look_at_from_position(start, subject)

func chase_shot(beat: StringName, target: Node3D) -> void:
	begin_shot(beat)
	shot_target = target
	if beat == &"reveal":
		var picture := Sprite3D.new()
		picture.texture = Photo
		picture.pixel_size = .25 / float(Photo.get_height())
		picture.position = Vector3(.14, -.13, -.64)
		picture.rotation.z = -.08
		shot.add_child(picture)
		prop = picture
		blob(shot, Vector3(.23, -.245, -.66), Vector3(.12, .17, .12), Color("#e1e4dc"))
	if beat == &"spot":
		var wash := ColorRect.new()
		wash.color = Color("#82b3de00")
		wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wash.z_index = 33
		world.hud.add_child(wash)
		wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		prop = wash
	advance_chase_shot(0.0)

func advance_chase_shot(delta: float) -> void:
	elapsed += delta
	world.control.blocked = true
	if not is_instance_valid(shot_target):
		cancel_shot()
		return
	match kind:
		&"spot":
			var focus: Vector3 = shot_target.to_global(Vector3(0, 1.62, -1.70))
			shot.fov = lerpf(63.0, 32.0, smoothstep(.16, .86, elapsed))
			shot.look_at_from_position(start, focus)
			prop.color.a = .31 * exp(-pow((elapsed - .83) * 11.0, 2)) + .25 * exp(-pow((elapsed - 1.05) * 13.0, 2))
			if elapsed >= 1.65:
				cancel_shot()
		&"crash":
			var at: Vector3 = shot_target.to_global(Vector3(-5.4, 3.15, -3.7))
			shot.look_at_from_position(at, shot_target.to_global(Vector3(.5, 1.35, 1.60)))
			if shot_target.reached_junction and not crash_played:
				crash_played = true
				elapsed = 0.0
			if crash_played and elapsed >= .92:
				cancel_shot()
		&"reveal":
			var vanishing: Vector3 = shot_target.panel.global_position
			var low := Vector3(vanishing.x, start.y+.15, vanishing.z)
			shot.look_at_from_position(start, low.lerp(vanishing, smoothstep(.28, 1.38, elapsed)))
			shot.fov = lerpf(55.0, 48.0, smoothstep(.18, 1.7, elapsed))
			if elapsed >= 3.1:
				cancel_shot()
				if story.checkpoint(State.ROBBERY, story.saved_crash_mark):
					story.line("È la stessa donna. Joanne dirige la MaxiCorp.", "", 4.8, true)

func advance_shot(delta: float) -> void:
	elapsed += delta
	if kind == &"mistake":
		var facing: Vector3 = (subject - start).slide(Vector3.UP).normalized()
		var run := smoothstep(.60, 1.9, elapsed)
		shot.fov = lerpf(69.0, 51.0, smoothstep(0.0, .6, elapsed))
		var eye := start + facing * (1.48 * run) + Vector3.UP * sin(elapsed * 24.0) * .023 * sin(run * PI)
		prop.visible = elapsed < 1.43

		hand.visible = elapsed < 2.14
		if elapsed >= 2.0:
			var turn := smoothstep(2.0, 2.52, elapsed)
			var original := atan2(facing.x, facing.z)
			passerby.rotation.y = original + PI * turn
			shot.fov = lerpf(51.0, 48.0, turn)
			eye += facing * (.10 * turn)
			if not passerby.has_meta(&"reaction"):
				decorate_reaction()
		shot.look_at_from_position(eye, subject + Vector3.UP * lerpf(1.37, 1.68, smoothstep(2.0, 2.45, elapsed)))
		var shoulder := subject + Vector3.UP * 1.12 + facing.cross(Vector3.UP) * .18 - facing * .15
		hand.position = Vector3(-.28, -.216, -.58).lerp(shot.to_local(shoulder), smoothstep(1.40, 1.89, elapsed))
		if elapsed >= 3.65:
			var at: Vector3 = world.hero.global_position
			cancel_shot()
			if story.checkpoint(State.MOTEL_ACCESS, at):
				clear_passerby()
	else:
		var fade := smoothstep(0.0, 4.7, elapsed)
		set_hour(lerpf(SUNSET, 24.0 + MORNING, fade))
		var pull: Vector3 = site.global_basis.z * (9.5 * fade) + Vector3.UP * (3.4 * fade)
		shot.fov = lerpf(49.0, 65.0, fade)
		shot.look_at_from_position(start + pull, subject)
		if elapsed >= 4.8:
			var at: Vector3 = world.hero.global_position
			cancel_shot()
			story.checkpoint(State.MOTEL_EXIT, at)

func decorate_reaction() -> void:
	passerby.set_meta(&"reaction", true)
	var root: Node3D = passerby.head_follow
	blob(root, Vector3(0, -.024, .106), Vector3(.410, .390, .367), Color("#ece3dc"))
	for point in [Vector3(-.162, -.052, .229), Vector3(.144, -.077, .243),
		Vector3(.118, -.094, .247), Vector3(-.097, -.118, .252), Vector3(.050, .029, .288)]:
		blob(root, point, Vector3(.025, .022, .021), Color("#bf8176"))
	# New eye shapes appear only on the turn and share the round NPC rig.
	for side: int in [-1, 1]:
		var y := -.006 if side == -1 else -.028
		var height := .086 if side == -1 else .051
		var angle := -.19 if side == -1 else .21
		blob(root, Vector3(.106 * side, y, .288), Vector3(.128, height, .028), Color("#46414b")).rotation.z = angle
		blob(root, Vector3(.106 * side, y + .001, .301), Vector3(.113, height - .014, .014), Color("#efe6de")).rotation.z = angle
		blob(root, Vector3(.106 * side + .019, y - .005, .312), Vector3(.021, .021, .013), Color("#403741"))
	for side: int in [-1, 1]:
		blob(root, Vector3(side * .033, -.115 + side * .005, .269),
			Vector3(.078, .015, .020), Color("#48404a")).rotation.z = side * -.14
	root.scale = Vector3(1.04, .97, 1.055)

func blob(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radial_segments = 10
	shape.rings = 5
	var ink := StandardMaterial3D.new()
	ink.albedo_color = color
	shape.material = ink
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.position = at
	mesh.scale = size
	parent.add_child(mesh)
	return mesh

func set_hour(hour: float) -> void:
	var clock: Variant = world.get("day_night")
	if is_instance_valid(clock) and clock.has_method("set_hour"):
		clock.set_hour(hour)

func cancel_shot() -> void:
	if kind == &"":
		return
	var previous := kind
	kind = &""
	crash_played = false
	shot_target = null
	if is_instance_valid(prop) and prop.get_parent() != shot:
		prop.queue_free()
	prop = null
	if is_instance_valid(shot):
		shot.queue_free()
		shot = null
	world.camera.camera.make_current()
	world.hero.set_physics_process(saved_physics)
	world.hud.self_modulate = saved_hud_ink
	world.hud.release_all()
	world.control.discard_transient()
	world.control.blocked = saved_block or world.paused or world.admin
	world.control.focus()
	if previous == &"sleep" and elapsed < 4.8:
		set_hour(SUNSET)

func clear_passerby() -> void:
	if is_instance_valid(passerby):
		passerby.hide()
		passerby.queue_free()
		passerby = null
