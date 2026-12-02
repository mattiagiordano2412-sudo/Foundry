class_name SandboxTuning
extends Resource

@export_group("Movement")
@export var walk_speed := 2.25
@export var run_speed := 4.85
@export var auto_quad := true
@export var quad_speed := 5.85
@export var quad_entry_speed := 4.18
@export var quad_exit_speed := 3.42
@export var quad_confirmation := .16
@export var acceleration := 14.0
@export var braking := 18.0
@export var gravity := 19.0
@export var jump_height := 0.79
@export var coyote_time := 0.095
@export var jump_buffer := 0.14
@export var attack_buffer := 0.18
@export var attack_hold := 0.22
@export var touch_run_toggle := true
@export_group("Camera")
@export var camera_distance := 4.15
@export var camera_fov := 53.0
@export_group("Feedback")
@export var impact_pause := 0.039
@export var impact_shake := 0.021
@export var effects := true
@export var haptics := false
@export var sound := true
@export_group("Sandbox")
@export var max_enemies := 36
@export var low_power := false
@export var enable_admin := true
