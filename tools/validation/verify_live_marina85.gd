extends SceneTree
# Native regression: the reflected texture must change when a real, visible
# scene object is hidden. No manually drawn lights count as live reflections.
func _initialize()->void: verify.call_deferred()

func magenta(img:Image)->int:
	var count:=0
	for x in img.get_width():
		for y in img.get_height():
			var c:=img.get_pixel(x,y)
			if c.r>.66 and c.b>.66 and c.g<.27:count+=1
	return count

func verify()->void:
	if DisplayServer.get_name()=="headless":
		quit(2)
		return
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var world:=current_scene
	world.settings.sound=false
	if world.get("weather"):world.weather.set_process(false)
	world.day_night.set_hour(21.25)
	var testcam:=Camera3D.new()
	world.stage.add_child(testcam)
	testcam.global_position=Vector3(1566.,13.,1143.)
	testcam.look_at(Vector3(1485.,.1,1107.))
	testcam.fov=58.
	testcam.make_current()
	for i in 6:await process_frame
	var effect:Node=world.stage.get_node_or_null("MarinaPlanarReflection")
	if not effect or not effect.wanted:
		print("MARINA_LIVE_TEST reflection unavailable")
		quit(1)
		return
	effect.render_from(testcam)
	RenderingServer.force_draw(true,0.)
	var rect:Vector2=effect.target.get_visible_rect().size
	var eyed:Vector3=effect.mirror.global_position
	var marker:=MeshInstance3D.new()
	var solid:=BoxMesh.new()
	solid.size=Vector3.ONE*6.
	marker.mesh=solid
	var color:=StandardMaterial3D.new()
	color.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	color.albedo_color=Color(1.,.0,1.)
	marker.material_override=color
	world.stage.add_child(marker)
	var site:=Vector3.INF
	for y:float in [.65,.78,.88,.40,.25]:
		var aim:Vector3=effect.mirror.project_ray_normal(rect*Vector2(.44,y))
		for distance:float in [70.,85.,105.,122.,145.]:
			var p:=eyed+aim*distance
			if p.y>3.9 and p.y<35. and Rect2(950.,740.,770.,590.).has_point(Vector2(p.x,p.z)):
				site=p
				break
		if site.is_finite():break
	if not site.is_finite():
		print("MARINA_LIVE_TEST no viable marker pixel")
		quit(1)
		return
	marker.global_position=site
	for j in 3:await process_frame
	effect.mark_one(marker)
	effect.render_from(testcam)
	RenderingServer.force_draw(true,0.)
	var first:Image=effect.target.get_texture().get_image()
	var active:=magenta(first)
	marker.hide()
	effect.render_from(testcam)
	await process_frame
	RenderingServer.force_draw(true,0.)
	var second:Image=effect.target.get_texture().get_image()
	var cleared:=magenta(second)
	var near_water:=Vector2.INF
	for z in range(1107,1169,4):
		var spot:=Vector2(1546.,z)
		if float(world.island.ground(spot))<effect.mirrored_plane-.5:
			near_water=spot
			break
	var close_on:=false
	var close_off:=false
	if near_water.is_finite():
		testcam.global_position=Vector3(near_water.x,effect.mirrored_plane+3.1,near_water.y-1.6)
		testcam.look_at(Vector3(near_water.x,effect.mirrored_plane,near_water.y))
		close_on=effect.focus_sea(testcam)
	testcam.global_position=Vector3(1398.,6.0,1089.)
	testcam.look_at(Vector3(1398.,1.4,1090.9))
	close_off=not effect.focus_sea(testcam)
	var passed:bool=active>=8 and cleared<=1 and effect.reflectors>20 and close_on and close_off
	print("MARINA_LIVE_TEST passed=",passed," real visible sentinel pixels ",active," → ",cleared,
		" actual instances=",effect.reflectors," close water on=",close_on," dry spot off=",close_off)
	quit(0 if passed else 1)
