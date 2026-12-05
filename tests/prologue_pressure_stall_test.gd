extends SceneTree
## Supplemental story test: intentionally wait instead of using the normal
## touch replay's near-perfect continuous escape.

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label_name: String) -> void:
	print(("PASS " if ok else "FAIL "),label_name)
	failures+=int(not ok)

func run() -> void:
	change_scene_to_file("res://scenes/prologue/prologue.tscn")
	await scene_changed
	var s:=current_scene
	check(s.chase_music.stream!=null and s.chase_music.stream.loop,"the installed chase score is an original loop")
	s.begin_escape(true)
	s.fleet.enter(s.getaway)
	for i in 445:
		await physics_frame
		s.control.vehicle_brake=true
	var gap:float=s.patrols[0].global_position.distance_to(s.getaway.global_position)
	print("STALL_PRESSURE contacts=%d distance=%.2f wanted=%d" % [s.pursuit.contact_events,gap,s.pursuit.level])
	check(s.phase==s.Phase.CHASE and s.fleet.active==s.getaway,"the stopped player is still driving and can try to escape")
	check(s.pursuit.contact_events>0 and gap<5.0 and s.pursuit.level>=1,
		"idling does not erase the pursuers; a patrol reaches the vehicle and gives it a shove")
	check(s.chase_music.playing and s.chase_music.volume_db>-29.0,"adaptive chase music is audible underneath the sirens")
	print("PRESSURE_STALL_TEST %d failures" % failures)
	quit(failures)
