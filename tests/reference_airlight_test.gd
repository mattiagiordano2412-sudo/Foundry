extends SceneTree
var failures:=0
func _initialize()->void:run.call_deferred()

func expect(ok:bool,copy:String)->void:
	print(("PASS " if ok else "FAIL "),copy)
	failures+=int(not ok)

func run()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	s.settings.sound=false
	s.civilians.clock_rate=0.
	var cycle:Node=s.day_night
	var samples:=[]
	var textures:Dictionary={}
	for h in [6.24,14.05,19.40,22.80]:
		cycle.set_hour(h)
		s.weather.preview(0,true)
		var a:Texture2D=cycle.look.get_shader_parameter("sky_from")
		textures[a.resource_path]=true
		expect(a.get_size()==Vector2(1536,768) and a.resource_path.ends_with("cumulus58.jpg"),"Reference sky panorama selected at hour %.2f" % h)
		var key:Variant=RenderingServer.global_shader_parameter_get(&"foundry_airlight_key")
		if key is Vector4:
			expect(absf(key.w-cycle.key.light_energy)<.0002,"Water key is the same directional light as the actual scene")
		else:
			expect(ProjectSettings.has_setting("shader_globals/foundry_airlight_key"),"Water key is registered in the shipping project (headless renderer does not expose a GPU value)")
		samples.append(float(cycle.key.light_energy))
	expect(textures.size()==4 and samples[1]>samples[3]*3.,"Four sky phases retain day/night energy separation")
	cycle.set_hour(16.85)
	s.weather.preview(0,true)
	var clear:float=cycle.key.light_energy
	s.weather.preview(6,true)
	var storm_tex:Texture2D=cycle.look.get_shader_parameter("storm_panorama")
	var storm_cover:float=cycle.look.get_shader_parameter("weather_amount")
	expect(storm_tex.resource_path.ends_with("storm-cumulus58.jpg") and storm_cover>.7 and cycle.key.light_energy<clear*.7,
		"Storm cloud volume, directional shading and the existing dynamic weather agree")
	var close:=0
	var far:=0
	var near_cells:=0
	for view:MultiMeshInstance3D in s.island.find_children("*","MultiMeshInstance3D",true,false):
		if not view.multimesh:continue
		if view.multimesh.mesh==s.island.palm_canopy_near:
			close+=view.multimesh.instance_count
			near_cells+=int(view.visibility_range_end>0.)
		elif view.multimesh.mesh==s.island.palm_canopy and view.visibility_range_begin>0.:
			far+=view.multimesh.instance_count
	expect(close>70 and close==far and near_cells>0,"Near folded palms paired with the original cheaper far meshes: %d / %d" % [close,far])
	expect(s.fleet.cars.size()==30,"Vehicle arrivals and parking remain intact")
	print("REFERENCE_AIRLIGHT_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
