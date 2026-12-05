extends SceneTree

class ExhaustedWorld extends EnemyWorld:
	func ragdoll_budget() -> bool:
		return false

var failures := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func check(passed: bool, label: String) -> void:
	print(("PASS " if passed else "FAIL ")+label)
	failures += int(not passed)

func head_height(actor: SandboxDummy) -> float:
	var rig := actor.graph.skeleton
	return rig.to_global(rig.get_bone_global_pose(rig.find_bone(&"Head")).origin).y-actor.global_position.y

func run() -> void:
	var legacy := "--expect-upright" in OS.get_cmdline_user_args()
	var arena: Node = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	arena.initial_training = 0
	root.add_child(arena)
	arena.settings.sound = false
	arena.settings.effects = false
	arena.intelligence.enabled = false
	arena.spawner.clear()
	arena.spawner.spawn(1)
	var enemy: SandboxDummy = arena.spawner.enemies[0]
	enemy.global_position = Vector3(3,.035,-17)
	var world := ExhaustedWorld.new()
	world.hero = arena.hero
	world.enabled = false
	arena.add_child(world)
	enemy.world = world
	await frames(24)
	var standing := head_height(enemy)
	enemy.start_fall()
	await frames(82)
	var held := head_height(enemy)
	check(enemy.state==SandboxDummy.State.HIT_REACTION and not enemy.ragdoll.running,"low-cost collapse is used during exhausted ragdoll budget")
	print("NPC collapse height: standing %.3f, held %.3f" % [standing,held])
	check(held>standing-.30 if legacy else held<standing-.48,"fallen NPC holds its grounded silhouette while waiting (expected old upright=%s)" % legacy)
	await frames(45)
	check(enemy.state==SandboxDummy.State.GETTING_UP and enemy.graph.current==&"npc_get_up_slow","NPC transitions into the existing get-up animation")
	await frames(115)
	check(enemy.state==SandboxDummy.State.IDLE and head_height(enemy)>standing-.30,"NPC stands and restores normal locomotion")
	quit(1 if failures else 0)
