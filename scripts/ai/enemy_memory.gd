class_name EnemyMemory
extends RefCounted

var target: CharacterBody3D
var candidate: CharacterBody3D
var last_position := Vector3.ZERO
var last_seen := -INF
var awareness := 0.0
var recognized := 0.0
var visible := false
var heard_position := Vector3.ZERO
var heard_until := -INF
var heard_kind: StringName
var last_sound := 0
var last_attacker: CharacterBody3D
var provoked_until := -INF
var friends := 0

func remember_sight(actor: CharacterBody3D, now: float) -> void:
	target = actor
	last_position = actor.global_position
	last_seen = now
	visible = true
	awareness = minf(1.0,awareness+.45)

func remember_sound(event: Dictionary, now: float) -> void:
	heard_kind = event.kind
	heard_position = event.point
	heard_until = now+3.1
	awareness = minf(1.0,awareness+.22)

func provoke(actor: CharacterBody3D, now: float, point: Vector3) -> void:
	if actor!=null:
		last_attacker = actor
		provoked_until = now+12.0
		heard_position = point
		heard_until = now+3.5
		heard_kind = &"impact"
	awareness = maxf(awareness,.76)

func age(now: float, delta: float) -> void:
	if not visible:
		awareness = maxf(0.0,awareness-delta*.18)
	if now-last_seen>5.5 or not is_instance_valid(target) or target.get_meta(&"unavailable",false):
		target = null
		visible = false
	if now>provoked_until:
		last_attacker = null
