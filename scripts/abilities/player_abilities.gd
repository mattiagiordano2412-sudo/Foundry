extends Node3D

const MASK_LAYER := 1 << 19
const MASK := preload("res://scripts/abilities/actor_mask.gdshader")
const SCREEN := preload("res://scripts/abilities/ability_screen.gdshader")

var rage_capacity := 1.0
var focus_capacity := 1.0
var rage_charge := 1.0
var focus_charge := 1.0
var rage_active := false
var focus_active := false
var hint := ""
var hint_time := 0.0

var tuning: SandboxTuning
var hero: SandboxHero
var world: EnemyWorld
var view: Camera3D
var mask_view := SubViewport.new()
var mask_camera := Camera3D.new()
var overlay := MeshInstance3D.new()
var screen_material := ShaderMaterial.new()
var actor_materials: Array[ShaderMaterial] = []
var enemies: Dictionary = {}
var rage_amount := 0.0
var focus_amount := 0.0
var pulse_time := 0.0
var shown_rage := false
var shown_focus := false
var heartbeat := AudioStreamPlayer.new()

func setup(player: SandboxHero, intelligence: EnemyWorld, camera: Camera3D, settings: SandboxTuning) -> void:
	hero = player
	world = intelligence
	view = camera
	tuning = settings
	view.cull_mask &= ~MASK_LAYER
	mask_view.transparent_bg = true
	mask_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(mask_view)
	mask_view.world_3d = view.get_world_3d()
	mask_camera.cull_mask = MASK_LAYER
	mask_camera.environment = Environment.new()
	mask_view.add_child(mask_camera)
	mask_camera.current = true
	for threat in [0.0, 0.5, 1.0]:
		var material := ShaderMaterial.new()
		material.shader = MASK
		material.set_shader_parameter("threat", threat)
		actor_materials.append(material)
	add_actor_mask(hero.visual)
	add_actor_mask(hero.claws)
	screen_material.shader = SCREEN
	screen_material.render_priority = 100
	screen_material.set_shader_parameter("actor_mask", mask_view.get_texture())
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	overlay.mesh = quad
	overlay.material_override = screen_material
	overlay.extra_cull_margin = 1000.0
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(overlay)
	overlay.hide()
	add_child(heartbeat)
	heartbeat.volume_db = -19.0
	heartbeat.stream = make_heartbeat()

func add_actor_mask(root: Node3D) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	for original: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if original.mesh == null:
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = original.mesh
		copy.skin = original.skin
		copy.layers = MASK_LAYER
		copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.material_override = actor_materials[0]
		original.add_child(copy)
		var skeleton := original.get_node_or_null(original.skeleton)
		if skeleton is Skeleton3D:
			copy.skeleton = copy.get_path_to(skeleton)
		meshes.append(copy)
	return meshes

func add_enemy(enemy: SandboxDummy) -> void:
	enemies[enemy] = add_actor_mask(enemy.visual)
	enemy.tree_exiting.connect(func(): enemies.erase(enemy))

func tick(delta: float, input: SandboxInput) -> void:
	var use_rage := input.take(&"rage")
	var use_focus := input.take(&"focus_ability")
	if hero.health <= 0.0:
		reset()
		return
	if use_rage and not rage_active and is_equal_approx(rage_charge, rage_capacity):
		rage_active = true
		pulse_time = 0.0
		if tuning.sound:
			heartbeat.play()
		if not shown_rage:
			shown_rage = true
			hint = "RAGE  ·  Più velocità e danni. Subisci meno danni."
			hint_time = 4.0
	if use_focus and not focus_active and is_equal_approx(focus_charge, focus_capacity):
		focus_active = true
		if not shown_focus:
			shown_focus = true
			hint = "FOCUS  ·  Giallo: ignaro. Rosso: ti ha individuato."
			hint_time = 4.0
	rage_charge = move_toward(rage_charge, 0.0 if rage_active else rage_capacity,
		delta / maxf(0.1, tuning.rage_duration if rage_active else tuning.ability_recharge))
	focus_charge = move_toward(focus_charge, 0.0 if focus_active else focus_capacity,
		delta / maxf(0.1, tuning.focus_duration if focus_active else tuning.ability_recharge))
	rage_active = rage_active and rage_charge > 0.0
	focus_active = focus_active and focus_charge > 0.0
	if rage_active:
		pulse_time += delta
		if pulse_time >= 0.82:
			pulse_time -= 0.82
			if tuning.sound:
				heartbeat.play()
	hint_time = maxf(hint_time - delta, 0.0)
	apply_modifiers()

func apply_modifiers() -> void:
	hero.movement_multiplier = tuning.rage_speed if rage_active else 1.0
	hero.damage_taken_multiplier = tuning.rage_damage_taken if rage_active else 1.0
	hero.combat.damage_multiplier = tuning.rage_damage if rage_active else 1.0
	world.actor_time_scale = clampf(tuning.focus_time_scale, 0.1, 1.0) if focus_active else 1.0

func reset() -> void:
	rage_active = false
	focus_active = false
	rage_charge = rage_capacity
	focus_charge = focus_capacity
	hint_time = 0.0
	heartbeat.stop()
	apply_modifiers()

func update_view(delta: float) -> void:
	rage_amount = move_toward(rage_amount, tuning.rage_tint if rage_active else 0.0, delta * 1.4)
	focus_amount = move_toward(focus_amount, tuning.focus_desaturation if focus_active else 0.0, delta * 4.5)
	overlay.visible = rage_amount > 0.0 or focus_amount > 0.0
	mask_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if focus_amount > 0.0 else SubViewport.UPDATE_DISABLED
	if not overlay.visible:
		return
	screen_material.set_shader_parameter("rage", rage_amount)
	screen_material.set_shader_parameter("focus", focus_amount)
	screen_material.set_shader_parameter("pulse", exp(-pulse_time * 7.0))
	if focus_amount <= 0.0:
		return
	var resolution := get_viewport().get_visible_rect().size
	var mask_scale := .45 if tuning.low_power else .75
	mask_view.size = Vector2i((resolution * mask_scale).round()).max(Vector2i(2, 2))
	mask_camera.global_transform = view.global_transform
	mask_camera.fov = view.fov
	mask_camera.near = view.near
	mask_camera.far = view.far
	screen_material.set_shader_parameter("mask_pixel", Vector2(1.7, 1.7) / Vector2(mask_view.size))
	for enemy: SandboxDummy in enemies:
		var material := actor_materials[threat_level(enemy)]
		for copy: MeshInstance3D in enemies[enemy]:
			copy.material_override = material

func threat_level(enemy: SandboxDummy) -> int:
	if enemy.brain == null or world.character_faction(enemy) == &"civilian" or enemy.get_meta(&"unavailable", false):
		return 0
	if hero.global_position.distance_squared_to(enemy.global_position) > tuning.focus_radius * tuning.focus_radius:
		return 0
	var memory := enemy.brain.memory
	if memory.last_attacker == hero or (memory.target == hero and world.opposed(enemy, hero)):
		return 2
	return 1 if world.opposed(enemy, hero) else 0

static func make_heartbeat() -> AudioStreamWAV:
	var sample_rate := 16000
	var pcm := PackedByteArray()
	pcm.resize(int(sample_rate * 0.32) * 2)
	for i in pcm.size() / 2:
		var t := float(i) / sample_rate
		var sound := sin(TAU * 57.0 * t) * (1.0 - exp(-t * 150.0)) * exp(-t * 25.0)
		if t > 0.13:
			var beat := t - 0.13
			sound += 0.47 * sin(TAU * 49.0 * beat) * (1.0 - exp(-beat * 150.0)) * exp(-beat * 30.0)
		pcm.encode_s16(i * 2, int(sound * 22000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = pcm
	return stream
