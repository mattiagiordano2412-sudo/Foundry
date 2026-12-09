extends SceneTree
const Progress := preload("res://scripts/story/prologue_progress.gd")
const S := Progress.Chapter
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var args := OS.get_cmdline_user_args()
	var swan := "--swan" in args
	var motel := "--motel" in args
	var key: StringName = &"swan" if swan else &"duke"
	var stage := (S.SWAN if swan else S.DUKE) if motel else S.BASE
	if FileAccess.file_exists(Progress.SAVE_PATH) or Progress.save_chapter(stage,Vector3(-1918.8,1.43,-781.97),&"" if motel else key) != OK:
		quit(1)
		return
	var world: Node = load(Progress.WORLD).instantiate()
	world.settings = world.settings.duplicate()
	world.settings.sound = false
	root.add_child(world)
	current_scene = world
	for k in 6:
		await physics_frame
	var c: Node3D = world.chapter
	if not is_instance_valid(c):
		quit(2)
		return
	if not motel:
		c.find_bases()
		if not c.bases.has(key):
			quit(3)
			return
		world.hero.reset_at(c.bases[key] + c.base_outward[key] * .6)
	for i in 20:
		await physics_frame
	var actor: Node3D = c.offer_actor if motel else c.base_actor
	if not is_instance_valid(actor) or not actor.visible or c.phase != stage or world.control.blocked:
		quit(4)
		return
	print("CAST ",key,"-",("motel" if motel else "base")," ",JSON.stringify(actor.person))
	world.queue_free()
	await process_frame
	quit(0)
