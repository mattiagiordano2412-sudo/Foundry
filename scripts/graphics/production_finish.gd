extends RefCounted

const MATERIAL_DETAIL := preload("res://assets/environment/detail/materials.png")
const ROUGHNESS_DETAIL := preload("res://assets/environment/detail/roughness.png")
const CLOTHING := preload("res://assets/actor_clothing.gdshader")
const REGISTRATIONS := preload("res://assets/environment/detail/registrations.png")
const FLEET := preload("res://scripts/vehicles/fleet_catalog.gd")
const HERO_JACKET := Color("#255259")
const HERO_TROUSERS := Color("#293643")
const PORCELAIN := Color("#dce2e5")

static var dressed_meshes := {}
static var clothing_materials := {}
static var finished_materials := {}
static var plate_layouts := {}
static var plate_materials := {}
static var environment_materials := {}

static func dress(visual: Node3D, style: int, tint: Color) -> void:
	for part: MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		if not part.mesh:
			continue
		var surface := part.mesh.surface_get_material(0)
		if not surface or not ("rubber" in surface.resource_name.to_lower()):
			continue
		var source := part.mesh
		if not dressed_meshes.has(source):
			dressed_meshes[source] = tailor(source)
		part.mesh = dressed_meshes[source]
		part.set_surface_override_material(0,clothing(style,tint))
	if style!=0:
		remove_legacy_face(visual)

static func remove_legacy_face(visual: Node3D) -> void:
	for part_name in ["Eye whites","Face contours"]:
		var part := visual.find_child(part_name,true,false) as MeshInstance3D
		if part:
			part.free()

static func tailor(source: ArrayMesh) -> ArrayMesh:
	# Two rest-position UV channels travel with the original bone weights.
	var arrays := source.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv := PackedVector2Array()
	var rest_depth := PackedVector2Array()
	uv.resize(positions.size())
	rest_depth.resize(positions.size())
	for i in positions.size():
		var vertex := positions[i]
		var side := absf(vertex.x)
		uv[i] = Vector2(vertex.x,vertex.y)
		rest_depth[i] = Vector2(vertex.z,0.0)
		var jacket := smoothstep(.68,.75,vertex.y)*(1.0-smoothstep(1.16,1.23,vertex.y))
		var cuff := smoothstep(.30,.39,side)*smoothstep(.70,.735,vertex.y)*(1.0-smoothstep(.753,.80,vertex.y))
		var boot := smoothstep(.028,.075,vertex.y)*(1.0-smoothstep(.115,.20,vertex.y))
		positions[i] += normals[i]*(jacket*.010+cuff*.008+boot*.017)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = rest_depth
	var mesh := ArrayMesh.new()
	mesh.resource_name = source.resource_name
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

static func clothing(style: int, tint: Color) -> ShaderMaterial:
	var key := [style,tint]
	if not clothing_materials.has(key):
		var material := ShaderMaterial.new()
		material.resource_name = "Foundry workwear"
		material.shader = CLOTHING
		material.set_shader_parameter("finish_detail",MATERIAL_DETAIL)
		material.set_shader_parameter("uniform_style",style)
		material.set_shader_parameter("round_npc_eyes",style!=0)
		match style:
			0:
				material.set_shader_parameter("jacket",HERO_JACKET)
				material.set_shader_parameter("trousers",HERO_TROUSERS)
				material.set_shader_parameter("trim",Color("#b39962"))
				material.set_shader_parameter("skin",PORCELAIN)
			1:
				material.set_shader_parameter("jacket",tint)
				material.set_shader_parameter("trousers",tint.lerp(Color("#34343c"),.75))
				material.set_shader_parameter("trim",tint.lightened(.16))
				material.set_shader_parameter("skin",tint.lerp(PORCELAIN,.66))
			2:
				material.set_shader_parameter("jacket",Color("#343d41"))
				material.set_shader_parameter("trousers",Color("#303940"))
				material.set_shader_parameter("trim",Color("#687158"))
				material.set_shader_parameter("skin",PORCELAIN)
		clothing_materials[key] = material
	return clothing_materials[key]

static func finish_vehicle(part: MeshInstance3D, index: int, source: StandardMaterial3D) -> void:
	var material: StandardMaterial3D = finished_materials.get(source)
	if not material:
		material = source.duplicate()
		var label := source.resource_name.to_lower()
		if "enamel" in label or label.begins_with("painted"):
			material.roughness = clampf(source.roughness*.76,.29,.69)
			material.metallic = .16
			material.metallic_specular = .45
			material.clearcoat_enabled = true
			material.clearcoat = .23
			material.clearcoat_roughness = .33
		elif "windscreen" in label or "glass" in label:
			material.roughness = .28
			material.metallic_specular = .56
		elif "rubber" in label or label=="tread" or "flar" in label:
			roughen(material,BaseMaterial3D.TEXTURE_CHANNEL_GREEN,.94)
		elif "fabric" in label or "upholstery" in label or "saddle" in label:
			roughen(material,BaseMaterial3D.TEXTURE_CHANNEL_RED,.88)
		elif "alloy" in label or "polished" in label:
			roughen(material,BaseMaterial3D.TEXTURE_CHANNEL_BLUE,.60)
			material.metallic = .48
		elif "lamp" in label or "lens" in label or "indicator" in label or "reflector" in label:
			material.roughness = .29
			material.metallic_specular = .62
		else:
			finished_materials[source] = source
			return
		finished_materials[source] = material
	if material!=source:
		part.set_surface_override_material(index,material)

static func register_vehicle(visual: Node3D, model: PackedScene, key: String, span: Vector3) -> void:
	if not plate_layouts.has(model):
		plate_layouts[model] = plate_locations(visual,span)
	var index := 15 if model.resource_path.ends_with("task_force_4x4.glb") else 0
	if index!=15:
		for i in FLEET.ENTRIES.size():
			if FLEET.ENTRIES[i][0]==key:
				index = i
				break
	for layout: Array in plate_layouts[model]:
		var panel := QuadMesh.new()
		panel.size = layout[1]
		var plate := MeshInstance3D.new()
		plate.mesh = panel
		plate.material_override = plate_material(index)
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plate.visibility_range_end = 42.0
		plate.position = layout[0]
		plate.rotation.y = 0.0 if plate.position.z>0 else PI
		visual.add_child(plate)

static func plate_locations(visual: Node3D, span: Vector3) -> Array:
	var sides: Array = []
	for side in [-1,1]:
		var min_corner := Vector2(INF,INF)
		var max_corner := Vector2(-INF,-INF)
		var outside := 0.0
		for part: MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
			var pose := part.transform
			var ancestor := part.get_parent() as Node3D
			while ancestor!=visual:
				pose = ancestor.transform*pose
				ancestor = ancestor.get_parent() as Node3D
			for i in part.mesh.get_surface_count():
				var source := part.get_active_material(i)
				if not source or not "sidewalls and plates" in source.resource_name.to_lower():
					continue
				for vertex: Vector3 in part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					var point := pose*vertex
					if absf(point.x)<.22 and point.z*side>span.z*.39:
						min_corner = min_corner.min(Vector2(point.x,point.y))
						max_corner = max_corner.max(Vector2(point.x,point.y))
						outside = maxf(outside,point.z*side)
		var dimensions := max_corner-min_corner
		if dimensions.is_finite() and dimensions.x>.15 and dimensions.y>.04 and dimensions.y<.14:
			var center := (min_corner+max_corner)*.5
			sides.append([Vector3(center.x,center.y,(outside+.003)*side),dimensions*Vector2(.94,.88)])
	return sides

static func plate_material(index: int) -> StandardMaterial3D:
	if not plate_materials.has(index):
		var image := AtlasTexture.new()
		image.atlas = REGISTRATIONS
		image.region = Rect2((index%4)*224,floori(index/4.0)*64,224,64)
		image.filter_clip = true
		var material := StandardMaterial3D.new()
		material.albedo_texture = image
		material.roughness = .66
		plate_materials[index] = material
	return plate_materials[index]

static func finish_armor(mesh: MeshInstance3D) -> void:
	for i in mesh.mesh.get_surface_count():
		var source := mesh.get_active_material(i) as StandardMaterial3D
		if not source or "visor" in source.resource_name.to_lower():
			continue
		var material: StandardMaterial3D = finished_materials.get(source)
		if not material:
			material = source.duplicate()
			var color := source.albedo_color
			var fabric := "webbing" in source.resource_name.to_lower() or "glove" in source.resource_name.to_lower()
			roughen(material,BaseMaterial3D.TEXTURE_CHANNEL_RED if fabric else BaseMaterial3D.TEXTURE_CHANNEL_ALPHA,.91 if fabric else .78)
			if not fabric:
				material.albedo_color = color.lightened(.055)
			finished_materials[source] = material
		mesh.set_surface_override_material(i,material)

static func roughen(material: StandardMaterial3D, channel: BaseMaterial3D.TextureChannel, amount: float) -> void:
	material.roughness = amount
	material.roughness_texture = ROUGHNESS_DETAIL
	material.roughness_texture_channel = channel

static func environment_finish(source: StandardMaterial3D) -> StandardMaterial3D:
	if environment_materials.has(source):
		return environment_materials[source]
	var label := source.resource_name.to_lower()
	var material := source.duplicate() as StandardMaterial3D
	if label.begins_with("window ") or label=="glass" or label=="glass reflection":
		material.roughness = .28
		material.metallic_specular = .56
	elif "metal" in label or "iron" in label or "enamel" in label or label=="hubcap":
		roughen(material,BaseMaterial3D.TEXTURE_CHANNEL_BLUE,.76)
		material.metallic_specular = .43
	elif "asphalt" in label or "concrete" in label or "brick" in label or "stone" in label or "bitumen" in label:
		roughen(material,BaseMaterial3D.TEXTURE_CHANNEL_ALPHA,.97)
		material.metallic_specular = .24
	elif "cedar" in label or "walnut" in label or "bark" in label or "wood" in label or "pine" in label:
		roughen(material,BaseMaterial3D.TEXTURE_CHANNEL_RED,.94)
	else:
		material = source
	environment_materials[source] = material
	return material
