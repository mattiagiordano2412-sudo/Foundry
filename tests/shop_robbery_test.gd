extends SceneTree
# Run: godot --headless --path . --script tests/shop_robbery_test.gd -- --island-mobile --empty
const Run := preload("res://scripts/missions/shop_robbery.gd")
var failures := 0
var world: Node

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "), label)
	failures+=int(not ok)

func place(point: Vector3) -> void:
	world.hero.reset_at(point+Vector3.UP*.15)
	await physics_frame
	await physics_frame

func tap() -> void:
	var event := InputEventScreenTouch.new()
	event.index=10
	event.position=world.hud.mission_button().get_center()
	event.pressed=true
	root.push_input(event,true)
	await physics_frame
	var released := event.duplicate() as InputEvent
	released.pressed=false
	root.push_input(released,true)
	await physics_frame
	await physics_frame

func key(code:=KEY_G) -> void:
	var event := InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	root.push_input(event,true)
	await physics_frame
	var released := event.duplicate() as InputEvent
	released.pressed=false
	root.push_input(released,true)
	await physics_frame
	await physics_frame

func walk(goal: Vector3, tolerance: float = .85) -> bool:
	var next := Vector2(goal.x,goal.z)
	for i in 700:
		var at: Vector3=world.hero.global_position
		var point:=Vector2(at.x,at.z)
		if point.distance_to(next)<tolerance:
			world.control.stick=Vector2.ZERO
			return true
		var dir:=point.direction_to(next)
		var steer:=Vector3(dir.x,0,dir.y).rotated(Vector3.UP,-world.camera.yaw)
		world.control.stick=-Vector2(steer.x,steer.z)
		await physics_frame
	world.control.stick=Vector2.ZERO
	print("WALK_FAILED ",world.hero.global_position," -> ",goal)
	for i in world.hero.get_slide_collision_count():
		var hit: KinematicCollision3D = world.hero.get_slide_collision(i)
		if hit.get_collider() is Node:
			print("WALK_CONTACT ",hit.get_collider().get_path()," / ",hit.get_position())
	return false


func frames(count: int) -> void:
	for i in count:
		await physics_frame


var result: Array[bool]=[]

func run() -> void:
	root.size=Vector2i(1280,720)
	root.content_scale_size=Vector2i(1280,720)
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.control.desktop=false
	world.hud.desktop=false
	await frames(5)
	var shop: Run=world.shop_robbery
	expect(is_instance_valid(shop) and shop.phase==Run.Phase.DORMANT,"story encounter is dormant on world load")
	if not is_instance_valid(shop): quit(failures); return
	shop.resolved.connect(func(lethal: bool): result.append(lethal))
	var at:=shop.world_point(&"counter")
	var entry:=shop.world_point(&"entry")
	var aisle:=shop.to_global(Vector3(.15,.16,-.71))
	if shop.preview:
		expect(world.hero.global_position.distance_to(entry)<1.0,"preview loads at the actual market entrance")
		shop.preview=false
	await place(entry)
	await key()
	expect(shop.phase==Run.Phase.DORMANT,"pressing G during ordinary free roam cannot start a story scene")
	expect(world.begin_robbery_after_van_crash(),"story hook activates encounter; player did not start a hold-up")
	expect(not world.begin_robbery_after_van_crash(),"crash callback cannot duplicate cast")
	expect(shop.clerk.current_clip==&"startle" and shop.witness.current_clip==&"duck" and shop.suspect.actor.current_clip==&"demand","all three roles have distinct motions")
	var elapsed: float=shop.elapsed
	world.handle("pause")
	await frames(12)
	expect(is_equal_approx(elapsed,shop.elapsed),"pausing freezes entire encounter")
	world.handle("pause")
	await frames(5)
	var approach := (await walk(aisle,.52)) and (await walk(at+Vector3(.0,0,.70),.42))
	expect(approach,"hero walks to the actual covered-market counter through the entrance")
	await frames(78)
	expect(shop.phase==Run.Phase.INTERVENE and shop.suspect.hurt.collision_layer==4,"approach unlocks intervention and registers target for existing combat")
	expect(not shop.press(world.hero.global_position,false,false),"interaction not possible from inside a vehicle")
	world.reset_player()
	expect(shop.phase==Run.Phase.ESCAPED and result.is_empty(),"respawn cancels without recording a victory")
	shop.preview=true
	await place(entry)
	await key()
	expect(shop.phase==Run.Phase.WITNESS,"optional standalone preview restarts without coding the previous scene")
	await place(at+Vector3(0,0,1.05))
	await frames(78)
	expect(shop.phase==Run.Phase.INTERVENE and world.hud.mission_brief[2]=="Blocca","nonlethal touch action appears")
	await tap()
	expect(shop.phase==Run.Phase.GRAPPLE and result.is_empty() and shop.suspect.actor.current_clip==&"struggle",
		"first touch only starts a struggle")
	expect(world.hud.mission_grapple.x==0.0 and world.hud.mission_grapple.y>.8,"HUD shows empty progress and remaining time")
	await frames(6)
	var held_input:=InputEventScreenTouch.new()
	held_input.index=11
	held_input.position=world.hud.mission_button().get_center()
	held_input.pressed=true
	root.push_input(held_input,true)
	await frames(36)
	expect(shop.grapple_taps==1 and result.is_empty(),"holding touch grants at most one press")
	held_input=held_input.duplicate() as InputEventScreenTouch
	held_input.pressed=false
	root.push_input(held_input,true)
	await frames(4)
	var paused_at:=shop.elapsed
	world.handle("pause")
	await frames(24)
	expect(is_equal_approx(shop.elapsed,paused_at),"pause preserves QTE timer")
	world.handle("pause")
	await frames(5)
	for i in range(1,Run.GRAPPLE_TAPS):
		await tap()
		await frames(8)
	expect(shop.phase==Run.Phase.RESOLVED and result==[false] and shop.suspect.actor.current_clip==&"surrender","rapid touch inputs complete the nonlethal outcome")
	expect(world.hud.mission_grapple.x<0.0,"QTE bar clears after completion")
	await frames(33)
	expect(shop.witness.current_clip==&"film" and is_instance_valid(shop.witness.phone) and shop.witness.phone.visible,"witness has a custom filming animation with prop")
	expect(world.minimap.objective!=shop.objective and not world.begin_robbery_after_van_crash(),"resolve clears story pin and cannot trigger twice")
	var other:=Run.new()
	world.stage.add_child(other)
	other.install(shop.global_transform,false)
	other.resolved.connect(func(lethal: bool): result.append(lethal))
	expect(other.begin_after_van_crash(),"lethal variant starts from same story hook")
	other.advance(1.50,at)
	expect(not other.can_stop(at,true,true),"contextual restraint is distinct from attacking with claws")
	expect(other.press(at,true,false) and other.phase==Run.Phase.GRAPPLE,"second encounter starts the grapple")
	expect(not other.press(at,true,false),"same-frame button spam cannot count twice")
	other.advance(Run.GRAPPLE_TIME+.1,at)
	expect(other.phase==Run.Phase.INTERVENE and result==[false] and not other.can_stop(at,true,false),"timeout releases suspect instead of resolving; immediate retry is locked")
	other.advance(.04,at)
	other.advance(.04,at)
	expect(other.suspect.running and other.suspect.actor.current_clip==&"flee","losing the QTE makes the suspect flee")
	expect(other.suspect.receive_hit(130.0,Vector3.ZERO,other.suspect.global_position,43,&"Torso",&"claw",world.hero,world.settings),"existing combat receiver accepts player claw hit")
	expect(other.phase==Run.Phase.RESOLVED and result==[false,true] and other.witness.current_clip==&"film","both variants lead to the same filming beat")
	print("SHOP_STORY_TEST failures=",failures)
	unload_current_scene()
	await frames(3)
	quit(failures)
