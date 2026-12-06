class_name SandboxInput
extends Node

var stick := Vector2.ZERO
var vehicle_brake := false
var touch_running := false
var looking := Vector2.ZERO
var pending := {}
var blocked := false
var desktop := true
var attack_pointers := {}
var attack_started := false
var attack_age := 0.0
var attack_sent := false

const ACTIONS := {KEY_SPACE: &"jump", KEY_E: &"vehicle", KEY_Q: &"claws", KEY_R: &"rage", KEY_F: &"focus_ability", KEY_H: &"horn", KEY_G: &"mission", KEY_F1: &"admin", KEY_F2: &"lab", KEY_ESCAPE: &"pause"}

func _ready() -> void:
	desktop = not OS.has_feature("mobile") and not (OS.has_feature("web") and DisplayServer.is_touchscreen_available())
	focus()

func focus() -> void:
	if desktop and DisplayServer.get_name() != "headless" and "--capture" not in OS.get_cmdline_user_args():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if blocked else Input.MOUSE_MODE_CAPTURED

func attack_button(pointer: int, pressed: bool) -> void:
	if pressed and not blocked:
		if attack_pointers.is_empty():
			attack_age = 0.0
			attack_sent = false
			attack_started = true
		attack_pointers[pointer] = true
	elif attack_pointers.erase(pointer) and attack_pointers.is_empty() and not attack_sent and not blocked:
		push(&"attack")

func consume_attack(delta: float, hold_time: float) -> int:
	if take(&"heavy"):
		pending.erase(&"attack")
		return 2
	if not attack_pointers.is_empty() and not attack_sent and not blocked:
		attack_age += delta
		if attack_age>=hold_time:
			attack_sent = true
			return 2
	return int(take(&"attack"))

func cancel_attack() -> void:
	attack_pointers.clear()
	attack_started = false
	attack_sent = false
	pending.erase(&"attack")
	pending.erase(&"heavy")

func push(action: StringName) -> void:
	pending[action] = true

func take(action: StringName) -> bool:
	return pending.erase(action)

func move_vector() -> Vector2:
	if blocked:
		return Vector2.ZERO
	var keys := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	return (stick + keys).limit_length()

func running() -> bool:
	return touch_running or Input.is_physical_key_pressed(KEY_SHIFT)

func take_look() -> Vector2:
	var result := looking
	looking = Vector2.ZERO
	return result

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var action: StringName = ACTIONS.get(event.physical_keycode, &"")
		if action == &"pause" or action == &"admin" or (action != &"" and not blocked):
			push(action)
			get_viewport().set_input_as_handled()
	if not blocked:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			looking += event.screen_relative
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_RIGHT and desktop and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			push(&"heavy")
			get_viewport().set_input_as_handled()
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and desktop and event.device!=InputEvent.DEVICE_ID_EMULATION:
			if not event.pressed and attack_pointers.has(-1) and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				attack_pointers.erase(-1)
				if attack_pointers.is_empty():
					cancel_attack()
			elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				attack_button(-1,event.pressed)
				get_viewport().set_input_as_handled()
			elif OS.has_feature("web") and event.pressed:
				focus()

func discard_transient() -> void:
	stick = Vector2.ZERO
	vehicle_brake = false
	looking = Vector2.ZERO
	pending.clear()
	cancel_attack()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_APPLICATION_PAUSED:
		# iOS may suspend between a touch press and the next physics tick.
		discard_transient()
