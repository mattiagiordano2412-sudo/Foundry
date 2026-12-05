extends SceneTree

const GameInput := preload("res://scripts/input/game_input.gd")
const HUD := preload("res://scripts/input/mobile_hud.gd")
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool, label: String) -> void:
	print(("PASS " if value else "FAIL "),label)
	failures+=int(not value)

func run() -> void:
	root.size=Vector2i(1280,720)
	root.content_scale_size=Vector2i(1280,720)
	var input := GameInput.new()
	root.add_child(input)
	input.desktop=false
	var hud:=HUD.new()
	root.add_child(hud)
	hud.setup(input,false,true,null,1)
	await process_frame
	expect(int(ProjectSettings.get_setting("display/window/handheld/orientation"))==DisplayServer.SCREEN_SENSOR_LANDSCAPE,
		"the project rotates on the sensor without allowing portrait mode")
	var screen:=Vector2i(1280,720)
	hud.update_display_geometry(Rect2i(65,0,1215,690),screen,DisplayServer.SCREEN_LANDSCAPE)
	var left_joy:=hud.joy_home.x
	var left_attack: float=hud.buttons[&"attack"][0].x
	expect(hud.safe_margin.x==65.0 and hud.safe_margin.z==24.0,"left notch pushes the joystick inward")
	input.stick=Vector2(0,-.8)
	input.vehicle_brake=true
	input.looking=Vector2(17,12)
	input.push(&"jump")
	input.attack_button(3,true)
	hud.origins[3]=&"attack"
	hud.joy_id=7
	hud.look_id=8
	hud.update_display_geometry(Rect2i(0,0,1215,690),screen,DisplayServer.SCREEN_REVERSE_LANDSCAPE)
	expect(hud.size.x==1280.0 and hud.safe_margin.x==24.0 and hud.safe_margin.z==65.0,
		"notch moves from left to right without changing the display size")
	expect(hud.joy_home.x<left_joy and hud.buttons[&"attack"][0].x<left_attack,
		"new touch zones move away from the correct edge")
	expect(input.stick.is_zero_approx() and not input.vehicle_brake and input.looking.is_zero_approx()
		and input.pending.is_empty() and input.attack_pointers.is_empty() and hud.joy_id==-1 and hud.look_id==-1,
		"spinning the display discards old joystick, brake, held attack and look input")
	input.attack_button(4,true)
	input.attack_button(4,false)
	expect(input.consume_attack(.09,.2)==1,"touch input works immediately from the other side")
	print("LANDSCAPE_TEST %d failures" % failures)
	quit(failures)
