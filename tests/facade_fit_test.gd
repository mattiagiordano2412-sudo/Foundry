extends SceneTree

var fails := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	fails+=int(not ok)

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var city: Node3D=current_scene.island
	await process_frame
	var volumes: Array=city.facade_records
	expect(volumes.size()>1600,"audit every emitted facade volume, not just hero buildings")
	var checks:=0
	var old_partial:=0
	var unsafe:=0
	var openings:={}
	var wall_tints:={}
	var site_glass:={}
	for e in volumes:
		var outer: PackedVector2Array=city.profile(e.shape)
		var material: ShaderMaterial=e.material
		var token:=int(material.get_shader_parameter("opening"))
		var tone: Color=material.get_shader_parameter("wall")
		var glass: Color=material.get_shader_parameter("glass")
		wall_tints[tone.to_html()]=true
		site_glass[glass.to_html()]=true
		openings[token]=int(openings.get(token,0))+1
		for i in outer.size():
			var edge: Vector2=(outer[i]-outer[(i+1)%outer.size()])*Vector2(e.size.x,e.size.z)
			var extent:=Vector2(edge.length(),e.size.y)
			var parts: Dictionary=city.facade_cell_budget(extent,e.opening,e.style,e.structure)
			var pad: Vector2=parts.pad
			var pitch: Vector2=parts.pitch
			var n: Vector2i=parts.count
			if extent.x<1.46 or extent.y<1.82:
				continue # The shader leaves narrow and shallow strips solid.
			var region_min:=pad+pitch*Vector2(.025,.037)
			var region_max:=pad+pitch*(Vector2(n)-Vector2(.025,.037))
			checks+=1
			if region_min.x<.19 or region_min.y<.24 or extent.x-region_max.x<.19 or extent.y-region_max.y<.24:
				unsafe+=1
			var remainder:=fposmod(extent.y/3.28,1.)
			var end_x:=fposmod(extent.x/lerpf(2.40,3.55,e.style/4.),1.)
			if remainder>.18 and remainder<.837 or end_x>.15 and end_x<.85:
				old_partial+=1
	expect(unsafe==0 and checks>6000,"no incomplete cells at any audited eligible wall edge")
	expect(openings.size()>=7 and wall_tints.size()>=28 and site_glass.size()>=25,
		"actual instanced facades use multiple opening shapes, masonry colors and glazing colors")
	var varied:=0
	var close_pairs:=0
	var seen:={}
	for e in city.architecture_sites:
		var p: Vector3=e.position
		var cell:=Vector2i(floori(p.x/44.),floori(p.z/44.))
		for j in [-1,0,1]:
			for i in [-1,0,1]:
				for near in seen.get(cell+Vector2i(i,j),[]):
					var other: Vector3=near.position
					if p.distance_squared_to(other)<42.0*42.0:
						close_pairs+=1
						varied+=int(e.family!=near.family or e.pigment!=near.pigment)
		if not seen.has(cell):
			seen[cell]=[]
		seen[cell].append(e)
	expect(close_pairs>800 and float(varied)/close_pairs>.88,"compare adjacent buildings rather than counting isolated examples")
	print("FACADE_AUDIT faces=",checks," prior_periodic_intersections=",old_partial," unsafe=",unsafe,
		" opening_types=",openings.size()," walls=",wall_tints.size()," glasses=",site_glass.size(),
		" nearby_pairs=",close_pairs," varied=",varied," failures=",fails)
	unload_current_scene()
	await process_frame
	quit(fails)
