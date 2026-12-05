extends SceneTree
const Props := preload("res://scripts/graphics/site_props.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool,message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func frames(amount: int) -> void:
	for i in amount:
		await physics_frame

func run() -> void:
	change_scene_to_file("res://scenes/hood/pine_creek_hood.tscn")
	await scene_changed
	var scene := current_scene
	scene.settings.sound = false
	for k in [19,22,23,24]:
		await site(scene,k)
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	scene = current_scene
	scene.settings.sound = false
	for k in [1,2]:
		await site(scene,k)
	print("PROPS_TEST failures=",failures)
	unload_current_scene()
	await frames(5)
	quit(0 if failures==0 else 1)

func site(scene: Node,key: int) -> void:
	var p: Vector2 = Props.SITE[key][1]
	var terrain: Node3D = scene.civilians.terrain
	var elevation := 0.0
	if terrain.has_method("ground"):
		elevation = float(terrain.ground(p))
	scene.hero.reset_at(Vector3(p.x,elevation+.10,p.y))
	await frames(92)
	var pass_value: Props = scene.civilians.local_props
	var count: int = pass_value.installed.get(key,0)
	expect(count>=2,"Not enough fitting pieces for district %d: %s"%[key,count])
	print("PROPS_SITE zone=",key," count=",count)
	for piece in pass_value.placed:
		if piece.site!=Props.SITE[key][0]:
			continue
		var real: Vector3 = piece.position
		expect(not Props.on_road(terrain,Vector2(real.x,real.z)),"prop at live road coordinate")
		if key==23:
			expect(real.z<=-59.45,"court decoration is in the playing space")
		if key==22:
			expect(real.x<=-72.45 or real.x>=-69.75,"prop in front of shop entrance")
		expect(real.distance_to(Vector3(p.x,elevation,p.y))<8.5,"prop drifted too far from the group")
		print(piece.kind," at ",real)
