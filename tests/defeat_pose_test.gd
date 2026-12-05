extends SceneTree

var issues := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func check(passed: bool, label: String) -> void:
	print(("PASS " if passed else "FAIL ")+label)
	issues += int(not passed)

func head_height(actor: SandboxHero) -> float:
	var rig := actor.graph.skeleton
	return rig.to_global(rig.get_bone_global_pose(rig.find_bone(&"Head")).origin).y-actor.global_position.y

func run() -> void:
	var legacy := "--expect-upright" in OS.get_cmdline_user_args()
	var arena: Node = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	arena.initial_training = 0
	root.add_child(arena)
	var hero: SandboxHero = arena.hero
	arena.settings.sound = false
	arena.settings.effects = false
	await frames(16)
	for direction: float in [-1.0,1.0]:
		var expected := &"fall_back" if direction<0.0 else &"fall_front"
		hero.rotation.y = 0
		await frames(12)
		var standing := head_height(hero)
		arena.control.push(&"heavy")
		await frames(6)
		hero.receive_hit(9999.0,Vector3(0,0,direction*2.0),hero.global_position+Vector3.UP,int(direction)+21,&"torso",&"heavy",hero)
		await frames(5)
		check(hero.health==0.0 and not hero.combat.committed(),"defeat cancels charged attack while retaining original respawn timing")
		check((hero.graph.current!=expected if legacy else hero.graph.current==expected),"correct direction for defeated pose: %s (%s)" % [str(hero.graph.current),str(expected)])
		await frames(36)
		var low := head_height(hero)
		await frames(2)
		var held := head_height(hero)
		print("Defeat head height: standing %.3f, end %.3f, held %.3f" % [standing,low,held])
		check(hero.health==0.0 and (held>standing-.32 if legacy else held<standing-.48 and absf(held-low)<.16),"body falls and does not stand up while defeated (expected old upright=%s)" % legacy)
		await frames(12)
		check(hero.health>0.0 and hero.graph.current not in [&"fall_back",&"fall_front"],"real respawn clears the defeat pose")
	quit(1 if issues else 0)
