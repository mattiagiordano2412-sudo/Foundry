extends SceneTree
# Exercise real touch events with no mouse emulation.
const Choices := preload("res://scripts/story/chapter_one_choices.gd")
var failures := 0
var selection: Array[StringName] = []
var canceled := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func center(button: Button) -> Vector2:
	return button.get_global_transform_with_canvas() * (button.size*.5)

func touch(index: int, point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = down
	root.push_input(event,true)
	await process_frame

func run() -> void:
	ProjectSettings.set_setting("input_devices/pointing/emulate_mouse_from_touch",false)
	root.size=Vector2i(1280,720)
	root.content_scale_size=Vector2i(1280,720)
	var overlay := Choices.new()
	root.add_child(overlay)
	overlay.selected.connect(func(key: StringName): selection.append(key))
	overlay.dismissed.connect(func(): canceled += 1)
	overlay.present()
	await process_frame
	await process_frame
	var swan := center(overlay.button_swan)
	var duke := center(overlay.button_duke)
	var cancel := center(overlay.cancel_button)
	await touch(0,swan,true)
	expect(selection.is_empty(),"touch down alone does not choose a faction")
	await touch(0,Vector2(3,3),false)
	expect(selection.is_empty(),"dragging off a button cancels the choice")
	await touch(1,swan,true)
	await touch(1,swan,false)
	expect(selection == [&"swan"],"native touch selects the Swan branch exactly once")
	await touch(2,duke,true)
	await touch(2,duke,false)
	expect(selection == [&"swan",&"duke"],"native touch selects the Duke branch exactly once")
	await touch(3,cancel,true)
	await touch(3,cancel,false)
	expect(canceled == 1 and selection.size()==2,"native touch dismisses without confirming a faction")
	overlay.hide()
	await touch(4,swan,true)
	await touch(4,swan,false)
	expect(selection.size()==2,"hidden choice cannot consume a stale touch")
	overlay.queue_free()
	await process_frame
	quit(failures)
