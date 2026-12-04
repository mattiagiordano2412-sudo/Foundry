class_name ImpactFeedback
extends Node3D

const HIT := preload("res://assets/audio/fist.wav")
const CUT := preload("res://assets/audio/claw.wav")
const DROP := preload("res://assets/audio/fall.wav")
const STEP := preload("res://assets/audio/step.wav")
const METAL := preload("res://assets/audio/toggle.wav")
const PULSE := preload("res://assets/audio/pulse.wav")
const FIST_SWING := preload("res://assets/audio/swing_fist.wav")
const CLAW_SWING := preload("res://assets/audio/swing_claw.wav")
const HEAVY_HIT := preload("res://assets/audio/heavy_contact.wav")
const DEFEAT_HIT := preload("res://assets/audio/defeat_contact.wav")
const PARTICLE_CAPACITY := 24
const VOICES_PER_POOL := 6
enum CombatVoice { SWING, ACCENT, CONTACT }
var combat_voice_index := 0
var combat_voice_priority := PackedInt32Array()
var last_haptic_frame := -1
var chips: Array[MeshInstance3D] = []
var fragments: Array[Dictionary] = []
var arcs: Array[Dictionary] = []
var trail := ImmediateMesh.new()
var camera: OrbitCamera
var tuning: SandboxTuning
var voices: Array[AudioStreamPlayer3D] = []
var voice_index := 0
var sparks: Array[MeshInstance3D] = []
var spark_index := 0

func setup(view: OrbitCamera, settings: SandboxTuning) -> void:
	camera = view
	tuning = settings
	combat_voice_priority.resize(VOICES_PER_POOL)
	for i in VOICES_PER_POOL*2:
		var sound := AudioStreamPlayer3D.new()
		sound.max_distance = 16
		add_child(sound)
		voices.append(sound)
	for i in 8:
		var prop := MeshInstance3D.new()
		var orb := SphereMesh.new()
		orb.radius = .043
		orb.height = .086
		orb.radial_segments = 8
		orb.rings = 4
		prop.mesh = orb
		prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prop.hide()
		add_child(prop)
		sparks.append(prop)

	var chip_mesh := BoxMesh.new()
	chip_mesh.size = Vector3.ONE
	for i in PARTICLE_CAPACITY:
		var chip := MeshInstance3D.new()
		chip.mesh = chip_mesh
		chip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tint := StandardMaterial3D.new()
		tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		chip.material_override = tint
		chip.hide()
		add_child(chip)
		chips.append(chip)
	var ribbon := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	ribbon.mesh = trail
	ribbon.material_override = material
	ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ribbon)
	set_process(false)

func play(stream: AudioStream, point: Vector3, level: float, combat_sound := false, pitch := 1.0, priority: int = CombatVoice.SWING) -> void:
	if not tuning.sound:
		return
	var voice: AudioStreamPlayer3D
	if combat_sound:
		if tuning.hit_audio_gain<=0:
			return
		var slot := combat_slot(priority)
		if slot<0:
			return
		voice = voices[VOICES_PER_POOL+slot]
		combat_voice_priority[slot] = priority
		combat_voice_index = (slot+1)%VOICES_PER_POOL
		level += linear_to_db(tuning.hit_audio_gain)
	else:
		voice = voices[voice_index]
		voice_index = (voice_index+1)%VOICES_PER_POOL
	voice.stream = stream
	voice.global_position = point
	voice.volume_db = level
	voice.pitch_scale = pitch*randf_range(.92,1.08)
	voice.play()

func combat_slot(priority: int) -> int:
	var replacement := -1
	var lowest := priority
	for i in VOICES_PER_POOL:
		var slot := (combat_voice_index+i)%VOICES_PER_POOL
		if not voices[VOICES_PER_POOL+slot].playing:
			return slot
		if combat_voice_priority[slot]<lowest:
			lowest = combat_voice_priority[slot]
			replacement = slot
	return replacement

func attack_swing(sharp: bool, heavy: bool) -> void:
	play(CLAW_SWING if sharp else FIST_SWING,camera.target.global_position+Vector3.UP,
		-13.0 if heavy else -17.0,true,.82 if heavy else 1.0)

func confirmed_hit(point: Vector3, direction: Vector3, intensity: float, sharp: bool, defeated: bool, guarded: bool) -> void:
	var heavy := intensity>=.75 and not guarded
	play(METAL if guarded else (CUT if sharp else HIT),point,lerpf(-12,-7,intensity),true,lerpf(1.05,.89,intensity),CombatVoice.CONTACT)
	if heavy:
		play(HEAVY_HIT,point,-10,true,1.0,CombatVoice.ACCENT)
	if defeated:
		play(DEFEAT_HIT,point,-9,true,1.0,CombatVoice.ACCENT)
	var strength := lerpf(.33,1.0,intensity)*(.46 if guarded else 1.0)
	camera.kick(direction,tuning.impact_shake*strength,tuning.heavy_fov_pulse if heavy else 0.0)
	if tuning.haptics and OS.has_feature("mobile") and heavy and last_haptic_frame!=Engine.get_physics_frames():
		last_haptic_frame = Engine.get_physics_frames()
		Input.vibrate_handheld(28,.40)
	if tuning.effects:
		burst(point,direction,strength,sharp or guarded,defeated)

func burst(point: Vector3, direction: Vector3, strength: float, metallic: bool, defeated: bool) -> void:
	var count := roundi(tuning.impact_particles*lerpf(.5,1.0,strength))
	var capacity := 4 if tuning.low_power else PARTICLE_CAPACITY
	var tint := Color("#ffd299") if metallic else Color("#ced9e2")
	if defeated:
		tint = tint.lerp(Color("#fff0c8"),.43)
	for i in mini(count,capacity):
		while fragments.size()>=capacity:
			fragments.pop_front()
		var spread := Vector3(randf_range(-1,1),randf_range(-.42,.85),randf_range(-1,1))
		var drift := (spread+direction*.60).normalized()*randf_range(.8,2.1)
		fragments.append({"point":point,"velocity":drift,"age":0.0,"life":randf_range(.08,.14)+strength*.03,
			"color":tint,"size":lerpf(.019,.032,strength),"stretch":2.5 if metallic else 1.15})
	if not fragments.is_empty():
		draw_fragments(0.0)
		set_process(true)

func blade_arc(a: Vector3,b: Vector3,c: Vector3,d: Vector3) -> void:
	var capacity := 4 if tuning.low_power else 24
	while arcs.size()>=capacity:
		arcs.pop_front()
	arcs.append({"points":PackedVector3Array([a,b,c,a,c,d]),"age":0.0})
	set_process(true)

func _process(delta: float) -> void:
	draw_fragments(delta)
	draw_trail(delta)
	if fragments.is_empty() and arcs.is_empty():
		set_process(false)

func draw_fragments(delta: float) -> void:
	for i in range(fragments.size()-1,-1,-1):
		fragments[i].age += delta
		if fragments[i].age>=fragments[i].life:
			fragments.remove_at(i)
	for i in fragments.size():
		var fragment := fragments[i]
		var age: float = fragment.age
		var speed: Vector3 = fragment.velocity
		var radius: float = fragment.size*(1.0-smoothstep(.12,1.0,age/float(fragment.life)))
		var pose := Basis(Quaternion(Vector3.UP,speed.normalized())).scaled_local(Vector3(radius,radius*float(fragment.stretch),radius))
		var point: Vector3 = fragment.point+speed*age+Vector3.DOWN*age*age*3.0
		var chip := chips[i]
		chip.transform = Transform3D(pose,to_local(point))
		chip.material_override.albedo_color = fragment.color
		chip.show()
	for i in range(fragments.size(),chips.size()):
		chips[i].hide()

func draw_trail(delta: float) -> void:
	if trail.get_surface_count()>0:
		trail.clear_surfaces()
	for i in range(arcs.size()-1,-1,-1):
		arcs[i].age += delta
		if arcs[i].age>=tuning.claw_trail_time:
			arcs.remove_at(i)
	if arcs.is_empty():
		return
	trail.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for arc in arcs:
		var fade := 1.0-float(arc.age)/tuning.claw_trail_time
		for i in 6:
			trail.surface_set_color(Color(.70,.87,1.0,fade*(.39 if i in [1,2,4] else .06)))
			trail.surface_add_vertex(to_local(arc.points[i]))
	trail.surface_end()

func step(point: Vector3, load: float) -> void:
	play(STEP,point,lerpf(-30.0,-21.0,load))

func landing(point: Vector3, speed: float) -> void:
	play(DROP,point,lerpf(-27.0,-18.0,smoothstep(2.0,7.0,speed)))

func fall(point: Vector3) -> void:
	play(DROP,point,-15)

func weapon(point: Vector3) -> void:
	play(METAL,point,-21)

func wall(point: Vector3, sharp: bool) -> void:
	play(METAL if sharp else DROP,point,-18)
	if sharp:
		flash(point,Color("#ffd38b"))

func flash(point: Vector3, color: Color) -> void:
	if not tuning.effects:
		return
	var spark := sparks[spark_index]
	spark_index = (spark_index+1)%sparks.size()
	var prior: Tween = spark.get_meta(&"fade") if spark.has_meta(&"fade") else null
	if prior:
		prior.kill()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	spark.material_override = mat
	spark.global_position = point
	spark.scale = Vector3.ONE
	spark.show()
	var tween := spark.create_tween()
	spark.set_meta(&"fade",tween)
	tween.tween_property(spark,"scale",Vector3.ZERO,0.13).set_ease(Tween.EASE_OUT)
	tween.tween_callback(spark.hide)

func npc_contact(point: Vector3, strength: float) -> void:
	play(HIT,point,-17.0 if strength>3.5 else -21.0)
	if strength>3.5:
		flash(point,Color("#d1ecff"))

func pulse(origin: Vector3, end: Vector3, contact: bool) -> void:
	play(PULSE,origin,-13)
	flash(origin,Color("#ffc477"))
	if contact:
		flash(end,Color("#8ef4ec"))
	if not tuning.effects or origin.distance_squared_to(end)<.005:
		return
	var beam := MeshInstance3D.new()
	var ribbon := BoxMesh.new()
	ribbon.size = Vector3(.021,.021,origin.distance_to(end))
	beam.mesh = ribbon
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("#84e7ee")
	beam.material_override = glow
	add_child(beam)
	beam.global_position = (origin+end)*.5
	var direction := (end-origin).normalized()
	var up := Vector3.UP if absf(direction.y)<.96 else Vector3.RIGHT
	beam.global_basis = Basis.looking_at(direction,up)
	var fade := beam.create_tween()
	fade.tween_property(beam,"scale",Vector3(.1,.1,1),.065)
	fade.tween_callback(beam.queue_free)
