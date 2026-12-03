class_name SandboxTuning
extends Resource

@export_group("Movement")
@export var walk_speed := 2.25
@export var run_speed := 4.85
@export var biped_sprint_speed := 6.10
@export var auto_quad := true
@export var quad_speed := 10.60
@export var quad_entry_speed := 5.65
@export var quad_exit_speed := 4.55
@export var quad_confirmation := 1.30
@export var air_control := .32
@export var acceleration := 14.0
@export var braking := 18.0
@export var gravity := 19.0
@export var jump_height := 0.79
@export var coyote_time := 0.095
@export var jump_buffer := 0.14
@export var attack_buffer := 0.18
@export var attack_hold := 0.22
@export_range(0.0,1.0,.05) var aim_assist := .45
@export var touch_run_toggle := true
@export_group("Rage and Focus")
@export var rage_duration := 6.0
@export var rage_speed := 1.28
@export var rage_damage := 1.45
@export var rage_damage_taken := 0.65
@export_range(0.0,1.0,0.01) var rage_tint := 0.23
@export var focus_duration := 7.0
@export_range(0.1,1.0,0.01) var focus_time_scale := 0.70
@export var focus_radius := 14.0
@export_range(0.0,1.0,0.01) var focus_desaturation := 0.88
@export var ability_recharge := 12.0
@export_group("Camera")
@export var camera_distance := 4.15
@export var camera_fov := 53.0
@export_group("Feedback")
@export var impact_pause := 0.052
@export var impact_shake := 0.021
@export var effects := true
@export var haptics := false
@export var sound := true
@export_group("Sandbox")
@export var max_enemies := 36
@export var low_power := false
@export var enable_admin := true
