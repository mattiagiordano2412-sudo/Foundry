extends SceneTree

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool,msg: String) -> void:
	print(("PASS " if ok else "FAIL "),msg)
	failures+=int(not ok)

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s := current_scene
	var land: Node3D=s.island
	await physics_frame
	await physics_frame
	var water: Array=land.regional_lakes
	expect(water.size()==2,"both regional lakes emit terrain-clipped water")
	for lake: Dictionary in water:
		var altitude: float=lake.altitude
		var mesh: Mesh=lake.mesh.mesh
		var coords: PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var moisture: PackedVector2Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
		var vertex_error:=0.0
		var underwater_area:=0.0
		var shoreline:=0
		for i in coords.size():
			var p:=coords[i]
			var probe:=Vector2(p.x,p.z)
			var floor_y: float=land.ground(probe)
			vertex_error=maxf(vertex_error,absf(altitude-floor_y-moisture[i].x))
			shoreline+=int(moisture[i].x<.004)
			if i%3==2:
				underwater_area+=(coords[i-1]-p).cross(coords[i-2]-p).length()*.5
		expect(shoreline>70 and vertex_error<.010 and underwater_area>7000.0,
			"depth follows the physical shoreline: area %.1f m²; %.4f error; %d shoreline verts" % [underwater_area,vertex_error,shoreline])
	var coast_stops: Array=land.beach_route_stops
	var beach_over_road:=0
	for p: Vector2 in coast_stops:
		beach_over_road+=int(land.is_road_lane(p,.30))
	expect(coast_stops.size()>=8 and beach_over_road==0,"beach paths reach dry sand, not the carriageway: %d" % coast_stops.size())
	var art_deco:=0
	var terrace_homes:=0
	var coast_sites := 0
	var points: Array[Vector3]=[]
	for e: Dictionary in land.inventory:
		match str(e.name):
			"Fronte Art déco su quattro lati": art_deco+=1
			"Casa terrazzata della collina": terrace_homes+=1
			"Docce e appoggio del Lido": coast_sites+=1
		if e.kind in [&"edificio",&"arredo",&"struttura",&"paesaggio"]:
			points.append(e.position)
	expect(art_deco>=5 and terrace_homes>=30 and coast_sites>=2,
		"changes apply across legacy and modern building stock: art déco blocks %d, hillside homes %d, beach nodes %d" % [art_deco,terrace_homes,coast_sites])
	var ordinary: Array=land.ordinary_sites
	var wards := {}
	var blocked := 0
	for site: Dictionary in ordinary:
		wards[site.ward]=int(wards.get(site.ward,0))+1
		blocked+=int(land.is_road_lane(site.position,1.30) or land.is_road_lane(site.curb,.21))
	expect(ordinary.size()>=50 and wards.size()>=7 and blocked==0,"ordinary street pockets across multiple wards leave travel lane and sidewalk clear: %s" % str(wards))
	var queries:=0
	var dead:=0
	var findings:=[]
	var street_index:=-1
	for site: Dictionary in land.street_groups:
		street_index+=1
		var route: PackedVector2Array=site.path
		for i in range(3,route.size()-3,9):
			var a:=route[i]
			var heading:=route[i-2].direction_to(route[i+2])
			var nearest_a:=INF
			var nearest_b:=INF
			queries+=2
			for recorded: Vector3 in points:
				var p:=Vector2(recorded.x,recorded.z)
				if absf(p.x-a.x)>35 or absf(p.y-a.y)>35:
					continue
				var offset:=(p-a)
				var stretch := absf(offset.dot(heading))
				var side:=offset.dot(heading.orthogonal())
				if stretch>15 or absf(side)<3:
					continue
				if side>0:
					nearest_a=minf(nearest_a,absf(side))
				else:
					nearest_b=minf(nearest_b,absf(side))
			for side in [0,1]:
				var margin:=nearest_a if side==0 else nearest_b
				if margin<26:
					continue
				dead+=1
				findings.append({"point":[a.x,a.y],"side":side,"direction":[heading.x,heading.y],"ward":site.district,"street":street_index})
	expect(queries>150,"survey samples beyond landmarks: %s sides sampled, %s void candidates for manual reviews" % [queries,dead])
	var f:=FileAccess.open("user://foundry-frontage-candidates.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(findings))
	f.close()
	print("STREET_FINISH_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
