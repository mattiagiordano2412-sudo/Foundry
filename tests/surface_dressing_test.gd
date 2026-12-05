extends SceneTree

const Detail := preload("res://scripts/island/surface_dressing.gd")
const Layout := preload("res://scripts/island/outskirts_layout.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(value: bool, label_name: String) -> void:
	print(("PASS " if value else "FAIL "),label_name)
	failures+=int(not value)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s := current_scene
	s.settings.sound = false
	s.hero.set_physics_process(false)
	var d: Node3D=s.surface_detail
	var land: Node3D=s.island
	await frames(24)
	expect(d.records>1000 and d.atlas.size()>110,"covered pavement/roads use a substantial set of real route samples")
	print("SURFACE_RECORDS ",d.records,"  sectors ",d.atlas.size(),"  themes ",d.theme_counts)
	var modes: Dictionary = {}
	var widths: Dictionary = {}
	for row in d.atlas.values():
		for entry in row:
			var key: int=entry[2]
			var mode: int=entry[3]
			modes[mode]=1+int(modes.get(mode,0))
			if mode==1:
				widths[key]=1+int(widths.get(key,0))
	expect(modes.get(0,0)>40 and modes.get(1,0)>150 and modes.get(2,0)>250,"footpaths, sidewalks and street edges got independent dressing")
	expect(widths.get(Detail.DetailTheme.CIVIC,0)>10 and widths.get(Detail.DetailTheme.HOOD,0)>20 and widths.get(Detail.DetailTheme.PINE,0)>0,
		"Metropoli, Hood and Pine Creek include independently authored paved details")
	var expected: int = 9 if d.mobile else 21
	var samples := [
		[Vector2(-1178,-327),"Civico"],[Vector2(-1591,-878),"Porto"],[Vector2(1440,800),"Marina"],
		[Vector2(1240,-570),"Bosco"],[Vector2(950,-1045),"Montagna"],
		[Layout.HOOD,"Hood"],[Layout.PINE,"Pine Creek"],[Vector2(170,307),"Valle"]
	]
	for sample in samples:
		var p: Vector2=sample[0]
		s.hero.global_position=land.at(p)+Vector3.UP*.13
		await frames(34)
		var rendered: Dictionary=d.rendered
		var drawmeshes := 0
		var vertices := 0
		for model: MeshInstance3D in rendered.values():
			if model.mesh:
				drawmeshes+=1
				vertices+=model.mesh.surface_get_array_len(0)
			expect(model.get_child_count()==0,"no collisions or per-prop nodes in "+str(model.name))
		expect(d.current==d.cell(p) and drawmeshes>0 and rendered.size()<=expected and d.queue.is_empty(),
			"%s got nearby detail batches within the mobile/desktop budget" % sample[1])
		print("SURFACE_PATCH ",sample[1]," drawmeshes=",drawmeshes," vertices=",vertices)
	expect(d.theme(Vector2(-1178,-327),1.4)!=d.theme(Layout.HOOD,1.4) and d.theme(Vector2(1600,-800),150.)==Detail.DetailTheme.ROCK,
		"authored visual palettes differ between streets, Hood and mountain")
	print("SURFACE_TEST %d failures" % failures)
	unload_current_scene()
	await frames(5)
	quit(failures)
