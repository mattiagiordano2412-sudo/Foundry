extends SceneTree
const Qte := preload("res://scripts/ui/chapter_qte.gd")
var qte: Control
var taps := 0
var results: Array[bool] = []
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures += int(not ok)

func touch(p: Vector2, down: bool, id: int = 0, canceled: bool = false) -> void:
	var e := InputEventScreenTouch.new()
	e.position = p
	e.pressed = down
	e.index = id
	e.canceled = canceled
	root.push_input(e,true)

func key(code: Key, repeats: bool = false) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.echo = repeats
	e.physical_keycode = code
	root.push_input(e,true)

func gesture(start: Vector2, end: Vector2, id: int = 0) -> void:
	touch(start,true,id)
	touch(end,false,id)

func run() -> void:
	root.size = Vector2i(640, 360)
	root.content_scale_size = root.size
	var layer := CanvasLayer.new()
	layer.layer = 20
	root.add_child(layer)
	qte = Qte.new()
	layer.add_child(qte)
	qte.action.connect(func(): taps += 1)
	qte.resolved.connect(func(outcome: bool): results.append(outcome))
	await process_frame
	expect(qte.size.is_equal_approx(Vector2(root.size)) and not qte.visible,"fills viewport and starts closed")
	var a := Vector2(260, 182)
	var right := a + Vector2(90, 8)
	qte.begin_swipe(3,3.,false)
	expect(qte.visible and qte.progress == 0.0 and qte.remaining_fraction == 1., "full-screen swipe starts clean")
	gesture(a,a+Vector2(-95,3))
	gesture(a,a+Vector2(70,80))
	gesture(a,a+Vector2(20,0))
	expect(qte.swipes == 0, "rejects left, vertical and short input")
	touch(a,true,0)
	touch(a,true,1)
	touch(right,false,1)
	touch(right,false,0)
	expect(qte.swipes == 1, "one pointer per accepted gesture")
	touch(a,true,0)
	touch(right,false,0,true)
	touch(right,false,0)
	expect(qte.swipes == 1, "cancelled pointer and stale release do not count")
	key(KEY_RIGHT,true)
	expect(qte.swipes == 1, "ignores held keyboard autorepeat")
	key(KEY_RIGHT)
	expect(qte.swipes == 2, "right key offers desktop alternative")
	touch(a,true,0)
	var time: float = qte.swipe_remaining
	qte.set_suspended(true)
	qte.advance_swipe(7.5)
	qte.set_suspended(false)
	touch(right,false,0)
	expect(qte.swipe_remaining == time and qte.swipes == 2, "pause retains time and forgets held gesture")
	gesture(a,right)
	expect(not qte.visible and qte.swipes == 3 and results == [true], "complete overlay closes, emits one success")
	gesture(a,right)
	expect(results == [true],"ignores post-success input")
	qte.begin_swipe(3,1.,true)
	qte.advance_swipe(1.05)
	expect(not qte.visible and results == [true,false], "timeout emits one failure and closes")
	qte.begin_swipe(3,1.,true)
	expect(qte.swipes == 0 and qte.progress == 0.0,"retry does not carry old credit")
	qte.show_rescue(.2,.8,true)
	expect(qte.mode == Qte.Mode.TAP_RESCUE and is_equal_approx(qte.progress,.2),"rescue shows actual encounter progress")
	gesture(a,a+Vector2(2,1))
	gesture(a,right)
	key(KEY_G)
	key(KEY_SPACE)
	key(KEY_G,true)
	expect(taps == 3,"rescue uses tap and keyboard, not drag or key hold")
	qte.close()
	key(KEY_G)
	expect(taps == 3,"closed rescue does not intercept actions")
	quit(failures)
