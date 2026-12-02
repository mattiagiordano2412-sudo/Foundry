extends SceneTree
var sandbox: Node3D
var actor: SandboxHero
var hits := 0
var missed: Array[String] = []
var only := ""

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	sandbox = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(sandbox)
	actor = sandbox.hero
	sandbox.settings.sound = false
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--attack="):
			only = argument.trim_prefix("--attack=")
	actor.combat.impact.connect(func(_a: Vector3,_b: bool,_c: bool): hits+=1)
	for clip in actor.combat.attacks:
		if not only.is_empty() and clip!=only:
			continue
		var data: Dictionary = actor.combat.attacks[clip]
		var success := []
		for x in [-.42,-.22,0,.22,.42]:
			for z in [.63,.79,1.04]:
				sandbox.spawner.clear()
				sandbox.reset_player()
				await frames(9)
				actor.claws.state = ClawRig.State.EXTENDED if data.mode=="claw" else ClawRig.State.RETRACTED
				actor.claws.wanted = data.mode=="claw"
				actor.claws.fraction = 1.0 if data.mode=="claw" else 0.0
				sandbox.spawner.spawn(1)
				var enemy: SandboxDummy = sandbox.spawner.enemies[0]
				enemy.position = actor.position+Vector3(x,0,z)
				enemy.infinite = true
				await frames(4)
				var past := hits
				if data.context=="air":
					sandbox.control.push(&"jump")
					await frames(15)
				actor.combat.begin(clip,false)
				await frames(55)
				if hits>past:
					success.append([x,z])
		print(clip," ",success.size(),"/15 ",success)
		if success.is_empty():
			missed.append(clip)
	if not missed.is_empty():
		push_error("No contact on the frontal test grid: "+str(missed))
	quit(0 if missed.is_empty() else 1)
