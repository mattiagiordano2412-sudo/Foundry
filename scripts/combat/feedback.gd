class_name ImpactFeedback
extends Node3D

const HIT := preload("res://assets/audio/fist.wav")
const CUT := preload("res://assets/audio/claw.wav")
const DROP := preload("res://assets/audio/fall.wav")
const STEP := preload("res://assets/audio/step.wav")
const METAL := preload("res://assets/audio/toggle.wav")
const PULSE := preload("res://assets/audio/pulse.wav")
var camera: OrbitCamera
var tuning: SandboxTuning
var voices: Array[AudioStreamPlayer3D] = []
var voice_index := 0
var sparks: Array[MeshInstance3D] = []
var spark_index := 0

func setup(view: OrbitCamera, settings: SandboxTuning) -> void:
	camera = view
	tuning = settings
	for i in 6:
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

func play(stream: AudioStream, point: Vector3, level: float) -> void:
	if not tuning.sound:
		return
	var voice := voices[voice_index]
	voice_index = (voice_index+1)%voices.size()
	voice.stream = stream
	voice.global_position = point
	voice.volume_db = level
	voice.pitch_scale = randf_range(.92,1.08)
	voice.play()

func hit(point: Vector3, heavy: bool, sharp: bool) -> void:
	play(CUT if sharp else HIT,point,-11 if heavy else -15)
	camera.shake = maxf(camera.shake,tuning.impact_shake*(1.0 if heavy else .45))
	if tuning.haptics and OS.has_feature("mobile") and heavy:
		Input.vibrate_handheld(28,.40)
	flash(point, Color("#ffe4ae") if sharp else Color("#d1ecff"))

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
