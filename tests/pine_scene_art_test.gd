extends SceneTree
const Trail:=preload("res://scripts/forest_town/east_trail.gd")
const DayNight:=preload("res://scripts/graphics/day_night.gd")
var bad:=0

func _initialize() -> void: run.call_deferred()
func expect(ok:bool,copy:String) -> void:
	print(("PASS " if ok else "FAIL "),copy)
	bad+=int(not ok)

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var world:=current_scene
	world.settings.sound=false
	world.civilians.clock_rate=0.0
	var town:Node3D=world.outskirts.town
	var asset:=town.get_node_or_null("PineLakeArt")
	expect(asset!=null and asset.get_meta("pine_scene_faces",0)>=10,"shoreline has authored rock groups in the playable world")
	if asset==null:
		quit(bad)
		return
	var contact:Vector3=asset.get_meta("cascade_contact")
	var p:=Vector2(contact.x,contact.z)
	expect(((p-Vector2(62.1,11.75))/Vector2(8.15,5.75)).length()<1.0 and contact.y>.034,
		"cascade lands inside the same lake")
	expect(world.day_night.painted_island and world.day_night.look.get_shader_parameter("painted_island"),
		"new panorama runs in the existing island scene")
	world.day_night.set_hour(14.2)
	var panorama:Texture2D=world.day_night.look.get_shader_parameter("sky_from")
	expect(panorama==DayNight.PAINTED_SKIES[DayNight.DAY],"day selects one of the painted panoramas")
	world.day_night.set_hour(21.3)
	expect(world.day_night.look.get_shader_parameter("sky_from")!=panorama,
		"the sky still changes with the simulated clock")
	var trail:PackedVector2Array=town.cornered(Trail.TRAIL)
	var start:=town.to_global(Vector3(trail[0].x,.15,trail[0].y))
	world.hero.global_position=start
	world.hero.velocity=Vector3.ZERO
	var i:=1
	var stalled:=0
	for tick in 9400:
		if i>=trail.size(): break
		var point:Vector3=world.hero.global_position
		var target:=town.to_global(Vector3(trail[i].x,0,trail[i].y))
		var delta:=Vector2(point.x,point.z).direction_to(Vector2(target.x,target.z))
		if Vector2(point.x,point.z).distance_to(Vector2(target.x,target.z))<.48:
			i+=1
			continue
		var steer:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-world.camera.yaw)
		world.control.stick=-Vector2(steer.x,steer.z)
		await physics_frame
		var move:Vector3=world.hero.global_position-point
		stalled=stalled+1 if Vector2(move.x,move.z).length()<.006 else 0
		if stalled>150:
			print("PINE_STALL ",town.to_local(world.hero.global_position)," destination ",trail[i])
			for j in world.hero.get_slide_collision_count():
				var hit:KinematicCollision3D=world.hero.get_slide_collision(j)
				print(hit.get_collider().get_path()," direction ",hit.get_normal())
			break
	expect(i>=trail.size(),"existing shore circuit remains playable with the controller")
	world.control.stick=Vector2.ZERO
	print("PINE_ART_RESULT failures=",bad)
	unload_current_scene()
	await process_frame
	quit(bad)
