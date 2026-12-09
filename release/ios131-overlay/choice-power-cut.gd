extends SceneTree
# Confirm both native-touch buttons through the real campaign scene and reload.
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func frames(n: int) -> void:
	for _i: int in range(n):
		await physics_frame

func tap(point: Vector2, finger: int) -> void:
	var evt:=InputEventScreenTouch.new()
	evt.index=finger
	evt.pressed=true
	evt.position=point
	root.push_input(evt,true)
	await frames(2)
	evt=evt.duplicate()
	evt.pressed=false
	root.push_input(evt,true)
	await frames(2)

func key() -> void:
	var press:=InputEventKey.new()
	press.physical_keycode=KEY_G
	press.pressed=true
	root.push_input(press,true)
	await frames(2)
	press=press.duplicate()
	press.pressed=false
	root.push_input(press,true)
	await frames(2)

func open_world() -> Node:
	var world := (load(Progress.WORLD) as PackedScene).instantiate()
	world.settings=world.settings.duplicate()
	world.settings.sound=false
	root.add_child(world)
	current_scene=world
	await frames(7)
	world.control.desktop=false
	world.hud.desktop=false
	return world

func run() -> void:
	var mode: StringName = &"duke" if "--duke" in OS.get_cmdline_user_args() else &"swan"
	root.size=Vector2i(1280,720)
	root.content_scale_size=Vector2i(1280,720)
	if "--readback" in OS.get_cmdline_user_args():
		var w := await open_world()
		var c: Node3D = w.chapter
		var saved := Progress.read_chapter()
		expect(is_instance_valid(c) and c.phase == State.BASE and saved.faction == mode and c.faction == mode, "hard close kept the chosen faction")
		if is_instance_valid(c):
			expect(w.minimap.objective == c.pin and c.bases.has(mode) and not w.control.blocked, "readback routes to the real base without a blocked HUD")
		w.queue_free()
		await process_frame
		quit(failures)
		return
	var mark:=Vector3(-1918,1.42,-783)
	expect(not FileAccess.file_exists(Progress.SAVE_PATH), "isolated, clean campaign profile")
	expect(Progress.save_chapter(State.CHOOSE,mark,&"")==OK,"starting from persisted faction choice checkpoint")
	var world:=await open_world()
	var chapter: Node3D=world.chapter
	if not is_instance_valid(chapter):
		expect(false,"chapter restored")
		quit(failures)
		return
	expect(chapter.phase==State.CHOOSE,"live launch restored the faction selection")
	expect(world.hero.global_position.distance_to(chapter.motel)<3.4,"choice resumes in reach of the motel interaction")
	await key()
	expect(is_instance_valid(chapter.chooser) and chapter.chooser.visible and world.control.blocked,"mission input opens the actual modal")
	if not is_instance_valid(chapter.chooser) or not chapter.chooser.visible:
		quit(failures+1)
		return
	await frames(5)
	var modal: Control=chapter.chooser
	var button: Button=modal.button_duke if mode == &"duke" else modal.button_swan
	modal.selected.connect(func(key: StringName):
		var disk := Progress.read_chapter()
		print("CHOICE FRAMETIME mode=", key, " stage=", State.keys()[disk.stage], " faction=",disk.faction)
		if failures == 0 and key == mode and disk.stage == State.BASE and disk.faction == mode:
			OS.kill(OS.get_process_id())
	)
	await tap(button.get_global_transform_with_canvas()*(button.size*.5),0)
	var saved:=Progress.read_chapter()
	expect(saved.stage==State.BASE and saved.faction==mode and not modal.visible and not world.control.blocked,"live touch selects "+String(mode)+" and releases player controls")
	world.queue_free()
	await process_frame
	await frames(2)
	world=await open_world()
	chapter=world.chapter
	expect(is_instance_valid(chapter) and chapter.phase==State.BASE and chapter.faction==mode,"reopen the real island and keep the selected branch")
	if is_instance_valid(chapter):
		expect(world.minimap.objective==chapter.pin and chapter.bases.has(mode),"reopen updates the minimap to the selected base")
	world.queue_free()
	await process_frame
	print("LIVE_CHOICE "+String(mode)+" failures=",failures)
	quit(failures)
