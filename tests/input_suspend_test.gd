extends SceneTree

const GameInput := preload("res://scripts/input/game_input.gd")
const MobileHUD := preload("res://scripts/input/mobile_hud.gd")
var failures := 0

func _initialize() -> void:
	call_deferred(&"run")

func require(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",label)
	else:
		print("PASS ",label)

func run() -> void:
	var controls := GameInput.new()
	root.add_child(controls)
	var hud := MobileHUD.new()
	hud.input = controls
	hud.hide()
	root.add_child(hud)
	for notification in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT,Node.NOTIFICATION_APPLICATION_PAUSED]:
		controls.stick = Vector2(0,-.8)
		controls.vehicle_brake = true
		controls.looking = Vector2(32,-19)
		controls.touch_running = true
		for action in [&"jump",&"vehicle",&"focus_ability",&"claws",&"pause"]:
			controls.push(action)
		controls.attack_button(4,true)
		hud.joy_id = 9
		hud.look_id = 10
		hud.origins[11] = &"vehicle_brake"
		controls.notification(notification)
		controls.attack_button(4,false)
		require(controls.move_vector()==Vector2.ZERO and not controls.vehicle_brake,"no held motion or brake after %d" % notification)
		require(controls.take_look()==Vector2.ZERO,"no stale camera delta after %d" % notification)
		require(controls.pending.is_empty() and controls.consume_attack(.09,.2)==0,"no queued vehicle, jump, focus or attack after %d" % notification)
		require(controls.touch_running,"intentional sprint toggle retained after %d" % notification)
		hud.notification(notification)
		require(hud.joy_id==-1 and hud.look_id==-1 and hud.origins.is_empty(),"HUD discards old touch identifiers after %d" % notification)
		controls.attack_button(5,true)
		controls.attack_button(5,false)
		controls.push(&"jump")
		require(controls.consume_attack(.09,.2)==1 and controls.take(&"jump"),"fresh controls work after %d" % notification)
	quit(failures)
