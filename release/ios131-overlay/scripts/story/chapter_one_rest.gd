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
var prop: Node3D
var hand: MeshInstance3D
var kind := &""
var elapsed := 0.0
var saved_block := false
var saved_physics := false
var start := Vector3.ZERO
var subject := Vector3.ZERO
var tinted := false
var door_wait := 0.0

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
				story.checkpoint(State.VAN, at)

func walk_by(delta: float, at: Vector3, on_foot: bool) -> void:
	if not is_instance_valid(passerby):
		passerby = Civilian.new()
		passerby.fit({"id": 12019, "height": 1.67, "stride": .45, "frame": 3, "cut": 1,
			"hair": 3, "hair_color": Color("#d5ab73"), "face": 6, "wardrobe": 10,
			"prop": -1, "fabric": Color("#c2c6bc"), "trouser_tone": Color("#333b47"),
			"accent": Color("#507d79")})
		add_child(passerby)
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
	world.hud.release_all()
	world.control.discard_transient()
	world.control.blocked = true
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
		picture.pixel_size = .29 / float(Photo.get_height())
		picture.position = Vector3(.21, -.18, -.56)
		picture.rotation.z = -.14
		picture.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		picture.shaded = false
		shot.add_child(picture)
		prop = picture
		hand = blob(shot, Vector3(.27, -.29, -.62), Vector3(.14, .24, .12), Color("#e1e4dc"))
	else:
		subject = site.to_global(Vector3(0, 1.55, -3.2))
		start = site.to_global(Vector3(0, 2.55, 5.8))
		shot.look_at_from_position(start, subject)

func advance_shot(delta: float) -> void:
	elapsed += delta
	if kind == &"mistake":
		var facing: Vector3 = (subject - start).slide(Vector3.UP).normalized()
		var run := smoothstep(.60, 1.9, elapsed)
		shot.fov = lerpf(69.0, 51.0, smoothstep(0.0, .6, elapsed))
		var eye := start + facing * (1.48 * run) + Vector3.UP * sin(elapsed * 24.0) * .023 * sin(run * PI)
		prop.visible = elapsed < 1.43
		hand.position = Vector3(.26, -.28, -.60).lerp(Vector3(.19, -.04, -.92), smoothstep(1.37, 1.89, elapsed))
		hand.visible = elapsed < 2.14
		if elapsed >= 2.0:
			var turn := smoothstep(2.0, 2.52, elapsed)
			var original := atan2(facing.x, facing.z)
			passerby.rotation.y = original + PI * turn
			shot.fov = lerpf(51.0, 48.0, turn)
			eye += facing * (.10 * turn)
			if not passerby.has_meta(&"reaction"):
				decorate_reaction()
		shot.look_at_from_position(eye, subject + Vector3.UP * lerpf(1.37, 1.53, smoothstep(2.0, 2.45, elapsed)))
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
	for point in [Vector3(-.168, -.052, .208), Vector3(.144, -.077, .224),
		Vector3(.118, -.094, .231), Vector3(-.097, -.118, .225), Vector3(.050, .029, .240)]:
		blob(root, point, Vector3(.025, .022, .021), Color("#bf8176"))
	# New eye shapes appear only on the turn and share the round NPC rig.
	for side: int in [-1, 1]:
		var y := -.006 if side == -1 else -.028
		var height := .086 if side == -1 else .051
		var angle := -.19 if side == -1 else .21
		blob(root, Vector3(.106 * side, y, .259), Vector3(.128, height, .028), Color("#46414b")).rotation.z = angle
		blob(root, Vector3(.106 * side, y + .001, .275), Vector3(.113, height - .014, .014), Color("#efe6de")).rotation.z = angle
		blob(root, Vector3(.106 * side + .019, y - .005, .286), Vector3(.021, .021, .013), Color("#403741"))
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
	if is_instance_valid(shot):
		shot.queue_free()
		shot = null
	world.camera.camera.make_current()
	world.hero.set_physics_process(saved_physics)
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
