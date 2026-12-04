extends SceneTree

func _initialize() -> void:
	call_deferred(&"run")

func run() -> void:
	var feedback := ImpactFeedback.new()
	root.add_child(feedback)
	var camera := OrbitCamera.new()
	var settings := SandboxTuning.new()
	settings.sound = true
	settings.hit_audio_gain = 1.0
	feedback.setup(camera,settings)
	for i in 3:
		feedback.play(ImpactFeedback.HIT,Vector3.ZERO,-9,true,1.0,ImpactFeedback.CombatVoice.CONTACT)
		feedback.play(ImpactFeedback.HEAVY_HIT,Vector3.ZERO,-10,true,1.0,ImpactFeedback.CombatVoice.ACCENT)
		feedback.play(ImpactFeedback.DEFEAT_HIT,Vector3.ZERO,-9,true,1.0,ImpactFeedback.CombatVoice.ACCENT)
	var occupied := 0
	var primary := 0
	for i in range(ImpactFeedback.VOICES_PER_POOL,feedback.voices.size()):
		occupied += int(feedback.voices[i].playing)
		primary += int(feedback.voices[i].stream==ImpactFeedback.HIT)
	var passed := primary==3 and occupied==ImpactFeedback.VOICES_PER_POOL
	print("%s combat voices preserve all three contact sounds (%d primary, %d used)" % ["PASS" if passed else "FAIL",primary,occupied])
	camera.free()
	quit(0 if passed else 1)
