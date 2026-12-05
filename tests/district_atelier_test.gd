extends SceneTree
const Atelier := preload("res://scripts/graphics/district_atelier.gd")
var failures := 0
var profiles := {}
var all_sources := {}

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func inspect(scene: Node, label_name: String, layer: Atelier, min_props: int, min_nodes: int) -> void:
	expect(is_instance_valid(layer),"missing layer "+label_name)
	if not layer:
		return
	var actual_props := int(layer.get_meta("atelier_props"))
	var geometry := int(layer.get_meta("atelier_pieces"))
	var sources: Array = layer.get_meta("atelier_models")
	var intended: Dictionary = layer.get_meta("atelier_landmarks")
	profiles[label_name] = intended
	expect(actual_props>=min_props and geometry>=min_nodes,"layer has too few meaningful pieces: "+label_name)
	for s in sources:
		all_sources[s] = true
	var physics := layer.get_world_3d().direct_space_state
	for recorded: Array in layer.get_meta("atelier_clearance"):
		var a: Vector3 = layer.to_global(recorded[0])
		var b: Vector3 = layer.to_global(recorded[1])
		expect(a.distance_to(b)>2.0,"short clearance check")
		var axis := b-a
		var orth := axis.cross(Vector3.UP).normalized()
		for lane in [-.42,0,.42]:
			for lift in [.47,1.14,1.61]:
				var side := orth*float(lane)+Vector3.UP*float(lift)
				var query := PhysicsRayQueryParameters3D.create(a+side,b+side,1)
				query.hit_from_inside = true
				var hit := physics.intersect_ray(query)
				expect(hit.is_empty(),"new sheltered walking clearance blocked: "+label_name+" "+str(a)+" "+str(hit.get("position")))
	var batches := 0
	for child in layer.get_children():
		batches += int(child is MultiMeshInstance3D or child is MeshInstance3D)
	if label_name=="hood":
		expect(int(intended.get("Residential entrances",0))==4,"each Hood residence needs its own entrance")
		expect(batches<=75,"painted Hood volumes should share spatial batches instead of one per color")
	print("ATELIER_BATCHES ",label_name," nodes=",batches)
	print("ATELIER_SITE ",label_name," props=",actual_props," pieces=",geometry,
		" added_shapes=",layer.get_meta("atelier_colliders")," source_variety=",sources.size(),
		" groups=",intended)

func cross_with_controls(world: Node,layer: Atelier,prefix: String) -> void:
	var checked := 0
	world.control.desktop = false
	for endpoints: Array in layer.get_meta("atelier_clearance"):
		var a: Vector3 = layer.to_global(endpoints[0])
		var b: Vector3 = layer.to_global(endpoints[1])
		world.hero.reset_at(a+Vector3.UP*.13)
		await frames(9)
		var arrived := false
		for i in maxi(420,ceili(a.distance_to(b) * 60.0 / 1.65)+90):
			var delta: Vector3 = b-world.hero.global_position
			delta.y = 0.0
			if delta.length_squared()<.22:
				arrived = true
				break
			var heading := delta.rotated(Vector3.UP,-float(world.camera.yaw))
			world.control.stick = -Vector2(heading.x,heading.z).normalized()
			await physics_frame
		world.control.stick = Vector2.ZERO
		expect(arrived,"touch walk obstructed on "+prefix+" "+str(a)+" to "+str(b)+" at "+str(world.hero.global_position))
		checked += int(arrived)
	print("ATELIER_WALK ",prefix," paths=",checked)

func verify_bridge(world: Node) -> void:
	var space: PhysicsDirectSpaceState3D = world.hero.get_world_3d().direct_space_state
	for z in [-3.35,-1.62,0.0,1.62,3.35]:
		var a := Vector3(-23.3,.76,-70.0+float(z))
		var b := Vector3(-33.5,.76,-70.0+float(z))
		var probe := PhysicsRayQueryParameters3D.create(a,b,1)
		var bump := space.intersect_ray(probe)
		expect(bump.is_empty(),"Ponte del Pino: obstacle intrudes into lane %.2f: %s" % [z,str(bump.get("position"))])
	for side in [-1,1]:
		var a := Vector3(-28.5,.72,-70.0+float(side)*3.95)
		var b := Vector3(-28.5,.72,-70.0+float(side)*5.00)
		var probe := PhysicsRayQueryParameters3D.create(a,b,1)
		var hit := space.intersect_ray(probe)
		expect(not hit.is_empty() and String(hit.collider.name)=="AtelierSolids","Ponte del Pino: timber guard should stop lateral motion")
	print("ATELIER_BRIDGE five clear drive lines, two collision-tested guards")

func verify_continuous_marina(region: Node3D,layer: Atelier) -> void:
	var paths: Array = layer.get_meta("marina_links",[])
	var measured := 0.0
	var all_paths := paths.duplicate()
	var garden: PackedVector2Array = layer.get_meta("tide_garden_link",PackedVector2Array())
	expect(garden.size()>=12,"garden has to open onto the existing waterfront path")
	if not garden.is_empty():
		all_paths.append(garden)
	for track: PackedVector2Array in all_paths:
		for i in range(1,track.size()):
			var p := track[i-1]
			var q := track[i]
			var side := (q-p).normalized().orthogonal()*.46
			measured += p.distance_to(q)
			for lateral in [-1,0,1]:
				var a := p+side*float(lateral)
				var b := q+side*float(lateral)
				var from := Vector3(a.x,region.ground(a)+.99,a.y)
				var to := Vector3(b.x,region.ground(b)+.99,b.y)
				var probe := PhysicsRayQueryParameters3D.create(from,to,1)
				probe.hit_from_inside = true
				var block := region.get_world_3d().direct_space_state.intersect_ray(probe)
				expect(block.is_empty(),"Marina link blocked at "+str(from))
	expect(all_paths.size()==4 and measured>65.0,"expected three terrace walks and a continuous garden connection")
	print("ATELIER_CONTINUOUS_MARINA paths=",all_paths.size()," total_metres=",snappedf(measured,.01))

func run() -> void:
	change_scene_to_file("res://scenes/hood/pine_creek_hood.tscn")
	await scene_changed
	var world := current_scene
	world.settings.sound = false
	await frames(19)
	inspect(world,"pine",world.town_map.get_node_or_null("PineCreek_District_Atelier"),80,150)
	inspect(world,"hood",world.town_map.district.get_node_or_null("Hood_District_Atelier"),15,145)
	expect(world.fleet.cars.size()==15 and world.day_night.installed,"fleet and sky survive Hood rework")
	verify_bridge(world)
	await cross_with_controls(world,world.town_map.get_node("PineCreek_District_Atelier"),"pine")
	await cross_with_controls(world,world.town_map.district.get_node("Hood_District_Atelier"),"hood")
	unload_current_scene()
	await frames(5)
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world = current_scene
	world.settings.sound = false
	await frames(21)
	inspect(world,"metropoli",world.island.get_node_or_null("Metropoli_District_Atelier"),32,130)
	var landmarks: Dictionary = profiles.get("metropoli",{})
	var named := 0
	for k in ["CAFFE DEL MOLO","MARINA CLUB","NOLEGGIO TAVOLE"]:
		named += int(landmarks.has(k))
	expect(landmarks.has("Giardini della Marea"),"missing coastal dry garden")
	expect(named>=2,"two new open terraces fit actual city parcels")
	expect(int(landmarks.get("Commercial Marina",0))>=2,"two different new commercial facades fit")
	expect(all_sources.size()>=26,"not enough distinct imported types used on the actual map")
	expect(world.fleet.cars.size()==15 and world.day_night.installed,"fleet and sky survive Metro rework")
	await cross_with_controls(world,world.island.get_node("Metropoli_District_Atelier"),"metropoli")
	verify_continuous_marina(world.island,world.island.get_node("Metropoli_District_Atelier"))
	print("ATELIER_SUMMARY unique_models=",all_sources.size()," landmarks=",landmarks," errors=",failures)
	unload_current_scene()
	await frames(6)
	quit(0 if failures==0 else 1)
