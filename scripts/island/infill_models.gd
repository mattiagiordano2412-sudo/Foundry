extends RefCounted
## Bake each source scene once into a centered mesh. Batch copies by map sector for culling.

const ROOT := "res://assets/island/infill"
const SOURCES := {
	&"night_bus_stop": "/../../night_props/bus_stop.glb",
	&"night_dumpster": "/../../night_props/dumpster.glb",
	&"night_box": "/../../night_props/box.glb",
	&"night_bench": "/../../night_props/bench.glb",
	&"night_mailbox": "/../../night_props/mailbox.glb",
	&"night_fence_piece": "/../../night_props/fence_piece.glb",
	&"night_power_box": "/../../night_props/power_box.glb",
	&"night_planter_bushes": "/../../night_props/planter_bushes.glb",
	&"corner": "/city/Building_Large_2.gltf",
	&"brick": "/city/Building_Medium_2_001.gltf",
	&"arcade": "/city/Building_Small_1.gltf",
	&"arch": "/city/Brick_Window_CurvedDouble.gltf",
	&"parked_sedan": "../../vehicles/used_sedan.glb",
	&"parked_compact": "../../vehicles/city_compact.glb",
	&"parked_pickup": "../../environment/forest_town/pickup.glb",
	&"service_door": "/city/Door_1.gltf",
	&"foundry": "/kenney/building-b.glb",
	&"workshop": "/kenney/building-g.glb",
	&"utility": "/kenney/building-l.glb",
	&"sheds": "/kenney/building-p.glb",
	&"tank": "/kenney/detail-tank-large.glb",
	&"pine": "/nature/Pine_1.gltf",
	&"spruce": "/nature/Pine_3.gltf",
	&"fir": "/nature/Pine_5.gltf",
	&"oak": "/nature/CommonTree_1.gltf",
	&"aspen": "/nature/CommonTree_4.gltf",
	&"bush": "/nature/Bush_Common.gltf",
	&"fern": "/nature/Fern_1.gltf",
	&"rock": "/nature/Rock_Medium_2.gltf",
	&"radar": "/radar.glb",
	&"forklift": "/polymolly/harbor-forklift.glb",
	&"guard": "/polymolly/guard-tower.glb",
	&"checkpoint": "/polymolly/checkpoint-booth.glb",
	&"crane": "/polymolly/sts-crane.glb",
	&"shelter": "../street_furniture/shelter.glb",
	&"kiosk": "../street_furniture/kiosk.glb",
	&"parklet": "../street_furniture/parklet.glb",
	&"utility_props": "../street_furniture/utility.glb",
	&"bicycle_rack": "../street_furniture/rack.glb",
	&"trail_board": "../street_furniture/trail_board.glb",
	&"guard_rail": "../street_furniture/rail.glb",
	&"pickup_point": "../street_furniture/pickup_point.glb",

}

var library: Dictionary = {}
var queue: Dictionary = {}

func register(key: StringName) -> void:
	if library.has(key):
		return
	var source_path: String = SOURCES[key]
	var path := (ROOT + ("/" if source_path.begins_with("..") else "") + source_path).simplify_path()
	if not ResourceLoader.exists(path, "PackedScene"):
		library[key] = {}
		return
	var source := (load(path) as PackedScene).instantiate()
	var surfaces: Dictionary = {}
	var bounds := AABB()
	var instances: Array[Node] = source.find_children("*", "MeshInstance3D", true, false)
	if source is MeshInstance3D:
		instances.append(source)
	if instances.size()==1:
		var instance := instances[0] as MeshInstance3D
		var pose := mesh_pose(instance)
		bounds = pose * instance.get_aabb()
		var mesh := instance.mesh.duplicate() as Mesh
		if mesh is ArrayMesh:
			for i in mesh.get_surface_count():
				mesh.surface_set_material(i,material_for_batch(instance.get_active_material(i)))
		store_mesh(key,mesh,bounds,pose)
		source.free()
		return
	for instance: MeshInstance3D in instances:
		if not instance.mesh:
			continue
		var pose := mesh_pose(instance)
		var extent: AABB = pose * instance.get_aabb()
		bounds = extent if not bounds.has_volume() else bounds.merge(extent)
		for i in instance.mesh.get_surface_count():
			var material := instance.get_active_material(i)
			if not surfaces.has(material):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				st.set_material(material_for_batch(material))
				surfaces[material] = st
			(surfaces[material] as SurfaceTool).append_from(instance.mesh, i, pose)
	var mesh := ArrayMesh.new()
	for st: SurfaceTool in surfaces.values():
		st.commit(mesh)
	source.free()
	store_mesh(key,mesh,bounds,Transform3D.IDENTITY)

func mesh_pose(instance: MeshInstance3D) -> Transform3D:
	var pose := Transform3D.IDENTITY
	var part: Node = instance
	while part is Node3D:
		pose = part.transform * pose
		part = part.get_parent()
	return pose

func material_for_batch(material: Material) -> Material:
	if not material is BaseMaterial3D:
		return material
	var copy := material.duplicate() as BaseMaterial3D
	copy.vertex_color_use_as_albedo = true
	return copy

func store_mesh(key: StringName,mesh: Mesh,bounds: AABB,pose: Transform3D) -> void:
	var anchor := bounds.get_center()
	anchor.y = bounds.position.y
	library[key] = {"mesh": mesh, "size": bounds.size, "anchor": anchor, "pose": pose} if bounds.has_volume() else {}

func place(key: StringName, p: Vector3, size: Vector3, yaw := 0.0, tint := Color.WHITE, shadow := true) -> bool:
	register(key)
	var source: Dictionary = library[key]
	if source.is_empty():
		return false
	var basis := Basis(Vector3.UP, yaw).scaled_local(size / source.size)
	var batch := [key, Vector2i(floori(p.x / 52.0), floori(p.z / 52.0)), shadow]
	if not queue.has(batch):
		queue[batch] = []
	queue[batch].append([Transform3D(basis, p - basis * source.anchor) * source.pose, tint])
	return true

func finish(parent: Node3D, mobile: bool) -> void:
	for batch: Array in queue:
		var copies: Array = queue[batch]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = library[batch[0]].mesh
		multi.instance_count = copies.size()
		var mesh_bounds := multi.mesh.get_aabb()
		var batch_bounds := AABB()
		for i in copies.size():
			var instance_transform: Transform3D = copies[i][0]
			multi.set_instance_transform(i, instance_transform)
			multi.set_instance_color(i, copies[i][1])
			var instance_bounds := instance_transform * mesh_bounds
			batch_bounds = instance_bounds if i == 0 else batch_bounds.merge(instance_bounds)
		# Static props never move. Keep all geometry within a conservative
		# bound and avoid asking the renderer to recalculate it.
		if batch_bounds.has_volume():
			multi.custom_aabb = batch_bounds.grow(0.10)
		var display := MultiMeshInstance3D.new()
		display.name = "%s_%s_%s" % [batch[0], batch[1].x, batch[1].y]
		display.multimesh = multi
		display.lod_bias = .56 if mobile else .80
		if mobile and batch[0] in [&"fern",&"bush",&"rock",&"arch",&"service_door"]:
			display.visibility_range_end = 112.0
			display.visibility_range_end_margin = 18.0
		if not batch[2]:
			display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(display, true)
	queue.clear()
