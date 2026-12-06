extends SceneTree

const Flight := preload("res://scripts/prologue/task_force_projectile.gd")
var scene: Node
var failures := 0
var completed := 0
var capture_path := ""

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool,message: String) -> void:
	print(("PASS " if value else "FAIL ")+message)
	failures += int(not value)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func wait_for_phase(expected: int,limit: int) -> bool:
	for i in limit:
		if scene.phase==expected:
			return true
		await physics_frame
	return false

func touch(index: int,point: Vector2,pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	Input.parse_input_event(event)

func drag(index: int,point: Vector2,relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	event.relative = relative
	event.screen_relative = relative
	Input.parse_input_event(event)

func tap(action: StringName) -> void:
	if not scene.display.buttons.has(action):
		expect(false,"touch button available for "+str(action))
		return
	var point: Vector2 = scene.display.buttons[action][0]
	touch(2,point,true)
	await frames(2)
	touch(2,point,false)

func drive_stick(axis: Vector2) -> void:
	var home: Vector2 = scene.display.joy_home
	var offset := axis*62
	drag(0,home+offset,offset)

func defeat_wave(expected: StringName,amount: int) -> void:
	var active: Array[SandboxDummy] = []
	for enemy: SandboxDummy in scene.spawner.enemies:
		if enemy.health>0.0:
			active.append(enemy)
	expect(active.size()==amount and active.all(func(agent: SandboxDummy): return agent.profile.key==expected),
		"Wave contains only %d %s" % [amount,expected])
	for enemy in active:
		enemy.receive_hit(999,Vector3(0,.15,5.4),enemy.global_position+Vector3.UP,
			scene.intelligence.next_event(),&"Chest",&"claw",scene.hero)

func verify_projectile() -> void:
	var enemy: SandboxDummy = scene.spawner.enemies[-1]
	scene.intelligence.enabled = false
	scene.intelligence.reset_events()
	var target: Vector3 = scene.hero.global_position+Vector3.UP*1.10
	var from := target-Vector3.RIGHT*2.7
	var shot := Flight.new()
	shot.launch(scene.intelligence,enemy,scene.hero,from,Vector3.RIGHT,7.0,[enemy.get_rid()],true)
	var health: float = scene.hero.health
	await frames(8)
	var slow_ok := is_instance_valid(shot) and shot.global_position.distance_to(from)>.25 and shot.global_position.distance_to(from)<.75
	expect(slow_ok and scene.hero.health==health,"Focus slows the visible projectile without applying damage at launch")
	await frames(59)
	expect(not is_instance_valid(shot) and scene.hero.health<health,"The projectile applies damage only after reaching the player")
	await frames(22)
	target = scene.hero.global_position+Vector3.UP*1.10
	from = target-Vector3.FORWARD*3.1
	var miss := Flight.new()
	miss.launch(scene.intelligence,enemy,scene.hero,from,Vector3.FORWARD,6.0,[enemy.get_rid()],true)
	health = scene.hero.health
	var home: Vector2 = scene.display.joy_home
	touch(0,home,true)
	drive_stick(Vector2.RIGHT)
	await frames(36)
	touch(0,home,false)
	await frames(39)
	expect(absf(scene.hero.global_position.x-target.x)>.45 and scene.hero.health==health,
		"The original touch stick moves the hero out of the slowed trajectory")
	scene.intelligence.enabled = true

func board() -> void:
	var point: Vector3 = scene.getaway.to_global(Vector3(-scene.getaway.span.x*.5-.72,0,.24))
	scene.hero.reset_at(scene.island.at(Vector2(point.x,point.z))+Vector3.UP*.04)
	await frames(12)
	await tap(&"vehicle")
	expect(await wait_for_phase(scene.Phase.CHASE,65),"Touch boarding plays the fleet transfer and starts the chase")
	expect(scene.fleet.active==scene.getaway and scene.camera.target==scene.getaway,
		"Existing fleet owns the getaway controls and camera")

func verify_road_escape() -> void:
	var route: PackedVector2Array = scene.escape_road
	var car: SandboxVehicle = scene.getaway
	var first: Vector3 = car.global_position
	var lead: PrologueCar = scene.patrols[0]
	var patrol_start: Vector3 = lead.global_position
	var home: Vector2 = scene.display.joy_home
	expect(scene.escape_way.gates.get_child_count()==9,"three readable Task Force van roadblocks close alternative branches")
	expect(not scene.display.buttons.has(&"vehicle"),"remaining in the car on the pursuit road is intentional")
	touch(0,home,true)
	var travelled := false
	var grounded_error := 0.0
	var road_distance:=0.
	for j in range(scene.start_car_index+1,route.size()): road_distance+=route[j].distance_to(route[j-1])
	print("CHASE_LENGTH metres=%.1f" % road_distance)
	var live_alert := 0
	var visible_posts := 0
	var saw_interceptor := false
	for i in 2350:
		await physics_frame
		if scene.phase!=scene.Phase.CHASE:
			break
		var point := Vector2(car.global_position.x,car.global_position.z)
		live_alert+=int(scene.pursuit.level>0)
		visible_posts=maxi(visible_posts,scene.visible_sentries.size())
		for patrol in scene.patrols:
			var patrol_point:Vector3=patrol.global_position
			var measured:float=scene.island.ground(Vector2(patrol_point.x,patrol_point.z))
			grounded_error=maxf(grounded_error,absf(patrol_point.y-measured))
		var chase_distance: float=scene.pursuit.measure(point)
		saw_interceptor=saw_interceptor or (scene.pursuit.cursors[1]>chase_distance+4.0 and
			scene.patrols[1].global_position.distance_to(car.global_position)<29.0 and scene.patrols[1].speed>.6)
		if i==132:
			await capture("05a_pursuit_on_the_road")
		elif i==1060:
			await capture("05b_guarded_forward_post")
		var cursor: int = scene.nearest_road(point)
		var next := mini(cursor+3,route.size()-1)
		var dodge:=Vector2.ZERO
		if scene.pursuit.crossing_clock>=.0 and scene.pursuit.crossing_clock<2.14:
			dodge=route[maxi(0,next-1)].direction_to(route[next]).orthogonal()*1.7
		var offset: Vector2 = route[next]+dodge-point
		var yaw := angle_difference(car.rotation.y,atan2(offset.x,offset.y))
		var steering := -clampf(yaw*2.35,-1.0,1.0)
		var target := lerpf(13.2,6.3,clampf(absf(steering),0,1))
		var throttle := clampf((target-car.speed)*.38,0.0,1.0)
		drive_stick(Vector2(steering,-throttle).limit_length())
		if i%150==0:
			print("Rail escape tick ",i," car=",point," wanted=",scene.pursuit.level,
				" waypoint=",route[next]," steering=",steering," speed=",car.speed," stick=",scene.control.stick,
				" patrol=",lead.global_position," grounded=",car.is_on_floor())
			if i>200 and absf(car.speed)<.35:
				for k in car.get_slide_collision_count():
					var hit := car.get_slide_collision(k)
					var body := hit.get_collider() as CollisionObject3D
					var shape := body.shape_owner_get_owner(body.shape_find_owner(hit.get_collider_shape_index())) as CollisionShape3D
					print("Contact ",hit.get_position()," ",body.get_path()," ",
						shape.global_position if shape else "")
		travelled = travelled or first.distance_to(car.global_position)>32.0
	touch(0,home,false)
	print("ESCAPE_PRESSURE wanted_frames=%d road_watch=%d relay_posts=%d ground_delta=%.3f sight_gap=%.2f interceptor=%s" %
		[live_alert,visible_posts,scene.watch_encounters,grounded_error,scene.pursuit.closest_gap,str(saw_interceptor)])
	print("CROSS_PATH count=%d lane=%.2f closest=%.2f" % [scene.pursuit.crossing_events,scene.pursuit.crossing_min_lane,scene.pursuit.crossing_closest])
	expect(scene.pursuit.crossing_events==1 and scene.pursuit.crossing_min_lane<-.50 and scene.pursuit.crossing_closest<20.,
		"the lead unit crosses fully in front while the driver can dodge")
	expect(live_alert>950 and visible_posts>=4 and scene.watch_encounters>=8,
		"pursuit stays active and the player passes staffed roadblock posts")
	print("MOVING_PRESSURE seconds=%.1f, nudges=%d" % [scene.pursuit.alongside_seconds,scene.pursuit.moving_contacts])
	expect(scene.pursuit.alongside_seconds>3.0 and scene.pursuit.moving_contacts>0,
		"a moving player has close pursuit and is pressured at speed")
	expect(grounded_error<.26 and scene.pursuit.closest_gap<10.0 and saw_interceptor,
		"grounded pursuers stay close and the shoulder unit makes a visible forward move")
	expect(travelled and patrol_start.distance_to(lead.global_position)>10.0,
		"Touch steering drives the getaway on the island roads with active patrols")
	expect(scene.phase==scene.Phase.STATION and scene.fleet.active==car and completed==0,
		"Reaching the railway stops neither the player nor the prologue by itself")
	if scene.phase!=scene.Phase.STATION:
		return
	await capture("06_arrival")
	var brake: Array = scene.display.buttons[&"vehicle_brake"]
	touch(5,brake[0],true)
	for i in 95:
		await physics_frame
		if absf(car.speed)<.22:
			break
	touch(5,brake[0],false)
	expect(absf(car.speed)<1.85 and scene.display.buttons.has(&"vehicle"),"driver brakes and can leave the car at the lit pull-in")
	await tap(&"vehicle")
	expect(await wait_for_phase(scene.Phase.PLATFORM,65) and scene.hero.visible and scene.fleet.active==null,
		"the normal dismount animation completes before the walk to the railcar")
	if scene.phase!=scene.Phase.PLATFORM:
		return
	expect(scene.train_squad.size()==2 and scene.patrols.size()==2 and scene.station_alarm,
		"the station stays hot after leaving the car; two agents actively pursue on foot")
	var initial := Vector3(scene.hero.global_position)
	var board_point: Vector3=scene.freight.boarding_position()
	touch(0,home,true)
	var yard_frames:=0
	for i in 1940:
		if scene.can_grab_train():
			break
		var goal:=board_point
		if scene.yard_waypoint<scene.yard_waypoints.size():
			goal=scene.yard_waypoints[scene.yard_waypoint].global_position
		var direction := goal-Vector3(scene.hero.global_position)
		yard_frames+=1
		if i%80==0:
			print("YARD_DEBUG tick=",i," phase=",scene.phase," p=",scene.hero.global_position," goal=",goal," hp=",scene.hero.health," mark=",scene.yard_waypoint," input=",scene.control.stick)
			for k in scene.hero.get_slide_collision_count():
				var hit=scene.hero.get_slide_collision(k)
				print("YARD_HIT ",hit.get_collider().get_path(), " ",hit.get_normal())
		if scene.phase!=scene.Phase.PLATFORM: break
		var local := direction.rotated(Vector3.UP,-float(scene.camera.yaw))
		drive_stick((-Vector2(local.x,local.z)).limit_length())
		await physics_frame
	touch(0,home,false)
	await frames(3)
	expect(scene.can_grab_train() and scene.hero.global_position.distance_to(initial)>3.0 and completed==0,
		"the player actually walks up to the wagon, not a cutscene trigger in the car")
	if not scene.can_grab_train():
		print("PLATFORM_POSITION ",scene.hero.global_position," wanted ",board_point)
		for k in scene.hero.get_slide_collision_count():
			var hit=scene.hero.get_slide_collision(k)
			print("Platform contact ",hit.get_position()," ",hit.get_collider().get_path())
		return
	print("YARD_FOOT seconds=%.1f metres=%.1f gates=%d chasers=%d" % [yard_frames/60.,scene.yard_distance,scene.yard_waypoint,scene.train_squad.size()])
	expect(scene.yard_distance>29. and yard_frames>500 and scene.yard_waypoint==3 and scene.train_squad.size()==3,
		"the walk becomes a full playable chase through the yard, followed by another pursuing agent")
	await capture("07_grab_prompt")
	await tap(&"vehicle")
	expect(await wait_for_phase(scene.Phase.BOARDING,8) and scene.cine.current and scene.rail_climb_count==1,
		"touch interaction starts a single visible hand-grab shot")
	var last_root:Vector3=scene.hero.global_position
	var max_shift:=0.
	var one_hand:=false
	var both_hands:=false
	var board_rig:Skeleton3D=scene.hero.graph.skeleton
	for i in 113:
		await physics_frame
		var body:Vector3=scene.hero.global_position
		max_shift=maxf(max_shift,body.distance_to(last_root))
		last_root=body
		var anchor:Transform3D=scene.freight.grip_transform()
		var train_axis:Vector3=scene.freight.global_basis.z
		var inwards:Vector3=scene.board_inward
		var hand_error:=PackedFloat32Array()
		for h in 2:
			var id:=board_rig.find_bone(&"Hand_L" if h==0 else &"Hand_R")
			var position:=board_rig.to_global(board_rig.get_bone_global_pose(id).origin)
			var target:=anchor.origin+train_axis*((float(h)*2.-1.)*.305)-Vector3.UP*(.03+.16*float(h))-inwards*.036
			hand_error.append(position.distance_to(target))
		if scene.phase==scene.Phase.BOARDING and hand_error[0]<.16 and hand_error[1]>.22:
			one_hand=true
		if scene.phase==scene.Phase.BOARDING and hand_error[0]<.16 and hand_error[1]<.16:
			both_hands=true
		if i==36: await capture("07b_first_hand")
		if i==82: await capture("07c_on_the_rungs")
		if scene.phase==scene.Phase.TRAIN: break
	print("BOARDING_STEP shift=%.3f stagger=%s hold=%s" % [max_shift,str(one_hand),str(both_hands)])
	expect(max_shift<.105 and one_hand and both_hands,
		"boarding catches one hand before the other, locks both grips, and avoids a position snap")
	expect(scene.phase==scene.Phase.TRAIN,"the attached freight train starts rolling")
	var departure: Vector3 = scene.hero.global_position
	var head_rig: Skeleton3D=scene.hero.graph.skeleton
	var neck_id: int=head_rig.find_bone(&"Head")
	var before_head:Quaternion=head_rig.get_bone_global_pose(neck_id).basis.get_rotation_quaternion()
	await frames(78)
	var looked_back:Quaternion=head_rig.get_bone_global_pose(neck_id).basis.get_rotation_quaternion()
	var glance_degrees:=rad_to_deg(before_head.angle_to(looked_back))
	print("TRAIN_LOOK_BACK degrees=%.1f weight=%.2f" % [glance_degrees,scene.train_look_amount])
	expect(glance_degrees>55.0 and scene.train_look_amount>.8,"the attached hero turns his head and shoulders back towards the pursuing force")
	await capture("08a_rail_look_back")
	await frames(56)
	await capture("08_rail_grip")
	var grip: Transform3D = scene.freight.grip_transform()
	var rig: Skeleton3D = scene.hero.graph.skeleton
	var pose = scene.hero.graph.pose
	var hands := 0.0
	for name_value in [&"Hand_L",&"Hand_R"]:
		var wrist := rig.to_global(rig.get_bone_global_pose(pose.joints[name_value]).origin)
		hands=maxf(hands,wrist.distance_to(grip.origin))
	print("Rail grab farthest wrist from ladder center ",hands)
	expect(hands<.63,"hands stay visibly close to the moving handholds")
	expect(scene.phase==scene.Phase.TRAIN and scene.hero.global_position.distance_to(departure)>3.,
		"the hero follows the moving freight wagon, not the station floor")
	await frames(154)
	await capture("09_train_pulls_away")
	expect(await wait_for_phase(scene.Phase.COMPLETE,215) and completed==1,
		"prologue ends exactly once after the freight train has pulled away")
	if scene.phase==scene.Phase.COMPLETE:
		expect(float(scene.freight.distance)>48.0,"the freight travels a visible distance before the end fade")

func capture(label: String) -> void:
	if capture_path.is_empty():
		return
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	var frame := root.get_texture().get_image()
	expect(frame.save_png(capture_path.path_join(label+".png"))==OK,"Render "+label)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-prologue="):
			capture_path = arg.trim_prefix("--capture-prologue=")
			DirAccess.make_dir_recursive_absolute(capture_path)
	if not capture_path.is_empty():
		# Software GL must capture selected frames, not render the whole island
		# through every physics tick of this long touch replay.
		RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1260,690)
	root.content_scale_size = Vector2i(1260,690)
	scene = load("res://scenes/prologue/prologue.tscn").instantiate()
	scene.settings.sound = false
	root.add_child(scene)
	current_scene = scene
	scene.control.desktop = false
	scene.display.desktop = false
	scene.display.layout()
	scene.prologue_completed.connect(func(): completed += 1)
	Engine.max_fps = 0
	await frames(18)
	expect(scene.phase==scene.Phase.WAKE and scene.cine.current and not scene.hero.is_physics_processing(),
		"Opening starts at ground level in the expanded island")
	if not capture_path.is_empty():
		await frames(100)
		await capture("01_wake")
	expect(await wait_for_phase(scene.Phase.RISE,220),"Eyelids open before the movement lesson")
	var home: Vector2 = scene.display.joy_home
	touch(0,home,true)
	drive_stick(Vector2.UP)
	expect(await wait_for_phase(scene.Phase.LOOK,105) and scene.camera.camera.current,
		"Touch stick starts the get-up and switches to the third-person camera once standing")
	touch(0,home,false)
	var look_zone := Vector2(843,265)
	touch(1,look_zone,true)
	drag(1,look_zone+Vector2(79,35),Vector2(79,35))
	expect(await wait_for_phase(scene.Phase.PHOTO,30) and scene.camera.camera.current,
		"The player looks around and approaches the photo in third person")
	drag(1,look_zone,Vector2(-79,-35))
	touch(1,look_zone,false)
	await frames(5)
	touch(9,home,true)
	drive_stick(Vector2.UP)
	await frames(2)
	scene.hero.global_position.y = scene.island.SEA_LEVEL-.6
	await frames(7)
	expect(scene.phase==scene.Phase.PHOTO and scene.photo_on_ground.visible and scene.camera.camera.current,
		"Falling before the first checkpoint keeps the photo lesson and gameplay camera")
	expect(scene.hero.global_position.distance_to(scene.home)<.30 and scene.display.joy_id==-1 and scene.control.stick.is_zero_approx(),
		"Early sea fall restores dry ground and clears old touch")
	touch(9,home,false)
	touch(0,home,true)
	drive_stick(Vector2.UP)
	for i in 260:
		if scene.display.photo_near:
			break
		await frames(1)
	touch(0,home,false)
	expect(scene.display.photo_near and scene.hero.global_position.distance_to(scene.photo_on_ground.global_position)<1.9,
		"The player walks to the photo with the touch stick")
	await tap(&"vehicle")
	if scene.phase!=scene.Phase.MEMORY:
		print("Pickup state ",scene.phase," stick=",scene.control.stick," touch=",scene.display.origins,
			" distance=",scene.hero.global_position.distance_to(scene.photo_on_ground.global_position),
			" control=",scene.display.buttons)
	expect(scene.phase==scene.Phase.MEMORY and scene.held_photo.visible and scene.cine.current,
		"Interaction cuts to first person for the printed portrait in hand")
	if scene.phase!=scene.Phase.MEMORY:
		quit(1)
		return
	await frames(120)
	await capture("02_portrait")
	await frames(120)
	expect(scene.phase==scene.Phase.MEMORY,"The print stays in view before the ambush")
	expect(await wait_for_phase(scene.Phase.LISTEN,90) and not scene.held_photo.visible,
		"The photo is lowered before the wide exterior beat")
	await capture("03_forest_cut")
	expect(scene.cine.cull_mask==scene.camera.camera.cull_mask,
		"The cinematic camera excludes the gameplay effects mask")
	expect(await wait_for_phase(scene.Phase.FLYBY,115),"The exterior beat leads into slow motion")
	expect(await wait_for_phase(scene.Phase.FIGHT,295) and scene.camera.camera.current,
		"The scripted near miss hands the camera back to third-person gameplay")
	await capture("04_ambush")
	var map_labels_clear := true
	for width in [116.0,116.4,118.0,126.0,151.0,181.0,204.0,226.8,232.0]:
		var chart_size := Vector2(width,width*.86)
		var labels: Array[Dictionary] = scene.minimap.layout_labels(ThemeDB.fallback_font,chart_size)
		map_labels_clear = map_labels_clear and labels.size()==scene.minimap.pins.size()
		var drawn_rects: Array[Rect2] = []
		for entry in labels:
			var rect: Rect2 = entry.rect
			map_labels_clear = map_labels_clear and Rect2(Vector2.ZERO,chart_size).encloses(rect)
			for prior in drawn_rects:
				map_labels_clear = map_labels_clear and not prior.intersects(rect)
			drawn_rects.append(rect)
	expect(map_labels_clear,"Every minimap label fits without collisions from 116 to 232 px")
	expect(scene.display.buttons.has(&"run") and scene.display.buttons.has(&"jump") and not scene.display.buttons.has(&"dodge"),
		"Combat restores the original movement buttons")
	var attack_spot: Array = scene.display.buttons[&"attack"]
	var attack_center: Vector2 = attack_spot[0]
	expect(is_equal_approx(float(attack_spot[1]),59.0)
		and scene.display.button_at(attack_center+Vector2.RIGHT*63.0)==&"attack"
		and scene.display.button_at(attack_center+Vector2.RIGHT*65.0)==&"",
		"HUD polish leaves the original outer edge of the attack touch target intact")
	expect(scene.checkpoint==scene.Checkpoint.AMBUSH and scene.fight_wave.remaining()==2
		and scene.display.objective=="Resisti all’imboscata" and scene.minimap.objective==null and not scene.car_marker.visible,
		"The ambush asks the player to fight, without a premature getaway marker")
	touch(6,home,true)
	drag(6,home+Vector2(0,-52),Vector2(0,-52))
	touch(7,look_zone,true)
	await frames(2)
	expect(scene.display.joy_id==6 and scene.display.look_id==7,"hold move and look through defeat")
	scene.hero.health = 0.0
	await frames(50)
	expect(scene.checkpoint==scene.Checkpoint.AMBUSH and scene.hero.health==100.0 and scene.fight_wave.remaining()==2,
		"Defeat restarts at the beginning of the fight")
	expect(scene.display.joy_id<0 and scene.display.look_id<0 and scene.control.stick.is_zero_approx(),
		"checkpoint clears the move and look pointers even when the combat mode stays active")
	touch(8,home,true)
	drag(8,home+Vector2(0,-52),Vector2(0,-52))
	await frames(2)
	expect(scene.display.joy_id==8 and scene.control.stick.y<-.3,"a new finger moves after retrying the same fight")
	touch(8,home,false)
	touch(6,home,false)
	touch(7,look_zone,false)
	await tap(&"rage")
	await frames(4)
	expect(scene.abilities.rage_active and scene.hero.combat.damage_multiplier>1.0,
		"an early Rage action is an actual use, before its tutorial prompt")
	scene.abilities.rage_charge = .001
	await frames(4)
	expect(not scene.abilities.rage_active,"Rage has already ended before the next wave")
	await capture("06_hud_depleted")
	await tap(&"attack")
	await frames(60)
	expect(scene.lesson==1,"The light attack lesson recognizes a real swing")
	await tap(&"heavy")
	await frames(64)
	expect(scene.lesson==2,"The heavy attack lesson recognizes a real heavy swing")
	await tap(&"claws")
	await frames(60)
	expect(scene.lesson==3,"Touch claws complete the standard wave lessons")
	await defeat_wave(&"task_standard",2)
	await frames(47)
	expect(not scene.abilities.rage_active and scene.lesson==4,
		"Rage already demonstrated is recognized without forcing the player to wait for recharge")
	await defeat_wave(&"task_mobile",2)
	await frames(47)
	await tap(&"focus_ability")
	await frames(4)
	expect(scene.abilities.focus_active and is_equal_approx(scene.intelligence.actor_time_scale,.40) and scene.lesson==5,"Touch activates the original Focus")
	if scene.spawner.enemies.is_empty() or scene.phase!=scene.Phase.FIGHT:
		quit(1)
		return
	await verify_projectile()
	await defeat_wave(&"task_heavy",1)
	expect(await wait_for_phase(scene.Phase.GET_CAR,12),"The last agent starts the escape checkpoint")
	expect(scene.checkpoint==scene.Checkpoint.ESCAPE and scene.patrols.size()==2
		and scene.display.objective=="Raggiungi l’auto" and scene.minimap.objective==scene.getaway and scene.car_marker.visible,
		"The getaway objective and both car markers appear only after combat")
	await frames(38)
	expect(scene.escape_foot_squad.size()==2 and scene.escape_foot_squad[0].brain!=null and scene.intelligence.enabled,
		"fresh visible, interactive agents join the first escape beat on foot")
	if scene.escape_foot_squad.size()>0:
		var starting:Vector3=scene.escape_foot_squad[0].global_position
		var distance:=starting.distance_to(scene.hero.global_position)
		await frames(58)
		var now:float=scene.escape_foot_squad[0].global_position.distance_to(scene.hero.global_position)
		print("FOOT_PRESSURE before=%.2f after=%.2f" % [distance,now])
		expect(now<distance-.3,"pursuit on foot actually closes on the player")
	await capture("04b_reinforcements_on_foot")
	await board()
	if scene.patrols.is_empty():
		quit(1)
		return
	# The old chase view can be close to a wall with a live impact pulse.
	scene.camera.shake = .07
	scene.camera.impact_fov = 1.4
	scene.camera.actual_distance = .16
	scene.camera.camera.fov = scene.camera.base_fov+7.0
	scene.restart_after_defeat()
	var anchor: Vector3 = scene.hero.global_position+Vector3.UP*scene.camera.target_height
	expect(scene.camera.global_position.distance_to(anchor)<.025 and scene.camera.shake==0.0 and
		scene.camera.impact_fov==0.0 and is_equal_approx(scene.camera.camera.fov,scene.camera.base_fov),
		"Escape restart cuts to the respawn instead of carrying the chase arm or shake")
	await frames(8)
	expect(scene.phase==scene.Phase.GET_CAR and scene.spawner.enemies.is_empty(),"Escape restart returns to before boarding")
	await board()
	var car: SandboxVehicle = scene.getaway
	for patrol: PrologueCar in scene.patrols:
		patrol.park_at(car.global_position+Vector3(0,0,85),0.0)
	await frames(8)
	expect(scene.pursuit.state==TaskForcePursuit.State.SEARCHING and scene.display.searching,"Losing sight starts the flashing search")
	await capture("05_escape")
	var pursuer: PrologueCar = scene.patrols[0]
	pursuer.park_at(car.global_position-car.global_basis.z*6.0,car.rotation.y)
	await frames(8)
	expect(scene.pursuit.state==TaskForcePursuit.State.SIGHTED and scene.pursuit.level==3,"Reacquisition restores active pursuit")
	scene.restart_after_defeat()
	await frames(8)
	await board()
	await verify_road_escape()
	print("Prologue checks: %d failures" % failures)
	quit(1 if failures else 0)
