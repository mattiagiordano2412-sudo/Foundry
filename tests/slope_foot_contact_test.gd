extends SceneTree

func _initialize() -> void:
	call_deferred(&"run")

func tick(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var arena: Node = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(arena)
	arena.settings.sound = false
	arena.settings.effects = false
	var actor: SandboxHero = arena.hero
	var input: SandboxInput = arena.control
	var ramp := StaticBody3D.new()
	ramp.collision_layer = 1
	ramp.position = Vector3(0,4,-13)
	ramp.rotation.z = deg_to_rad(18)
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(8,.4,14)
	var collision := CollisionShape3D.new()
	collision.shape = floor_shape
	ramp.add_child(collision)
	arena.add_child(ramp)
	actor.reset_at(ramp.to_global(Vector3(0,.295,-4)))
	await tick(22)
	input.stick = Vector2.UP*.35
	await tick(42)
	var grounded := actor.is_on_floor() and actor.get_floor_normal().y<.99
	var supported := 0
	for i in 45:
		await tick(1)
		supported += int(actor.planted.has(true))
	actor.foot_ray.collision_mask = 0
	var false_plants := 0
	for i in 45:
		await tick(1)
		false_plants += int(actor.planted.has(true))
	var passed := grounded and actor.is_on_floor() and supported>0 and false_plants==0
	print("%s side-slope feet need heel support (%d real, %d without a ray hit)" % ["PASS" if passed else "FAIL",supported,false_plants])
	quit(0 if passed else 1)
