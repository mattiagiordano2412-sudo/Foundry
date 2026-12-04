extends SceneTree

func _initialize() -> void:
	call_deferred(&"run")

func run() -> void:
	var target := Node3D.new()
	root.add_child(target)
	target.position = Vector3(0,0,1.08)
	var wall := StaticBody3D.new()
	root.add_child(wall)
	wall.position = Vector3(0,1.15,0)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(5,3,1.5)
	collision.shape = shape
	wall.add_child(collision)
	var view := OrbitCamera.new()
	root.add_child(view)
	view.setup(target,SandboxInput.new(),SandboxTuning.new())
	for sample_frame in 4:
		await physics_frame
	var clear_cast := view.actual_distance
	# Simulate a smoothed origin left inside a wall by a step or checkpoint.
	view.position = Vector3(0,1.15,0)
	view.actual_distance = view.distance
	await physics_frame
	await physics_frame
	var caught := view.actual_distance
	var passed := clear_cast<.7 and caught<.7
	print("%s camera recovers from a wall-overlapped origin (normal %.3f, recovered %.3f)" % ["PASS" if passed else "FAIL",clear_cast,caught])
	quit(0 if passed else 1)
