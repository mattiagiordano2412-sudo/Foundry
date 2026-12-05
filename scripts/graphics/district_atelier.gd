extends Node3D
## Static architectural overlays and small instanced cells. Global gameplay
## physics and lights still belong to the owning map.
const CITY := preload("res://assets/environment/map_rework/city_district_atlas.glb")
const CHAMFER := preload("res://scripts/graphics/chamfer_batch.gd")
const FINISH_LIBRARY := preload("res://assets/environment/detail/finish_library57.png")
const PAINT_SHADER := preload("res://assets/scenery_finish.gdshader")
const PAINT_DETAIL := preload("res://assets/environment/detail/materials.png")
const NATURE := preload("res://assets/environment/map_rework/nature_district_atlas.glb")
const DARK := Color("#3d4951")
const CREAM := Color("#e0cba5")
const STONE := Color("#898c7d")
const GREEN := Color("#4c705b")
const PINE := Color("#486c63")
const WOOD := Color("#936b52")
const METAL := Color("#666c6e")
const GLASS := Color("#466773")
const SEA := Color("#397986")
const RUST := Color("#9c5844")
const STRIPE := Color("#c59b5e")
const WHITE := Color("#ebdec6")

static var atlas := {}
static var blended_paint: ShaderMaterial
static var bevel := BoxMesh.new()
static var ridges := CylinderMesh.new()
var cells := {}
var authored := {}
var thin_batches := {}
var solids: StaticBody3D
var low_power := false
var visual_items := 0
var props := 0
var new_traversable := []
var public_activities: Array[Dictionary] = []
var sources_used := {}
var casting_cache := {}
var collision_boxes := 0

static func load_atlas() -> void:
	if not atlas.is_empty():
		return
	ridges.radial_segments = 12
	ridges.rings = 0
	for library: PackedScene in [CITY,NATURE]:
		var source := library.instantiate()
		for item: MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
			if item.mesh:
				var id := String(item.name).split("__asset")[0]
				atlas[id] = item.mesh
		source.free()

func begin(tag: String, mobile: bool) -> void:
	name = tag
	low_power = mobile
	load_atlas()
	solids = StaticBody3D.new()
	solids.name = "AtelierSolids"
	add_child(solids)

static func paint_batch() -> ShaderMaterial:
	if not blended_paint:
		blended_paint = ShaderMaterial.new()
		blended_paint.shader = PAINT_SHADER
		blended_paint.set_shader_parameter("finish_detail",PAINT_DETAIL)
		blended_paint.set_shader_parameter("finish_library",FINISH_LIBRARY)
		blended_paint.set_shader_parameter("instanced_finish",true)
	return blended_paint

static func finish_index(color: Color) -> float:
	if color in [GLASS,Color("#4c6c72"),Color("#688e90"),Color("#577880"),Color("#49727d")]:
		return 5.0
	if color.g>color.r*.99 and color.g>color.b*1.24:
		return 3.0
	if color in [WOOD,Color("#8f634e"),Color("#805949"),Color("#805e45"),Color("#936b52")]:
		return 2.0
	if color==CREAM or color==STONE or color==WHITE:
		return 1.0
	if color in [METAL,DARK,Color("#466365"),Color("#424f4e"),Color("#48575b"),Color("#59777f"),Color("#69706c")]:
		return 4.0
	return 0.0

func make_cell(id: String, mesh: Mesh, point: Vector3, basis: Basis, tint: Material, shadows: bool, range_value: float, color := Color.WHITE) -> void:
	var size := 44.0 if range_value>100.0 else 21.0
	var key := "%s@%d/%d" % [id,floori(point.x/size),floori(point.z/size)]
	if not cells.has(key):
		cells[key] = {"mesh":mesh,"material":tint,"transforms":[],"colors":[],"shadows":shadows,"distance":range_value}
	cells[key].transforms.append(Transform3D(basis,point))
	if tint:
		cells[key].colors.append(color)
	visual_items += 1

func box(point: Vector3, dims: Vector3, tone: Color, yaw := 0.0, shadow := true, reach := 112.0) -> void:
	var basis := Basis(Vector3.UP,yaw).scaled_local(dims)
	var cast_here := shadow and (not low_power or minf(dims.x,minf(dims.y,dims.z))>=.103)
	var thin:=minf(dims.x,minf(dims.y,dims.z))
	var broad:=maxf(dims.x,maxf(dims.y,dims.z))
	var finish_code:=finish_index(tone)
	var soft:bool=thin>=.18 and broad<=11.80 and broad/thin<14. and reach<=125. and (thin>=.55 or finish_code in [1.0,2.0,4.0])
	var key:="SoftBlock" if soft else "Block"
	make_cell(key+"-"+str(cast_here),CHAMFER.asset() if soft else bevel,point,basis,paint_batch(),cast_here,reach,tone)

func rail(a: Vector3,b: Vector3,width: float,tone: Color) -> void:
	var direction := b-a
	if direction.length_squared()<.001:
		return
	var reference := Vector3.RIGHT if absf(direction.normalized().dot(Vector3.UP))>.97 else Vector3.UP
	var basis := Basis.looking_at(direction,reference).scaled_local(Vector3(width,width,direction.length()))
	var cast_here := not low_power or width>=.10
	make_cell("Brace-"+str(cast_here),bevel,a.lerp(b,.5),basis,paint_batch(),cast_here,117.0,tone)

func barrel(point: Vector3, dims: Vector3, tone: Color, shadow := true) -> void:
	var cast_here := shadow and (not low_power or minf(dims.x,minf(dims.y,dims.z))>=.103)
	make_cell("Barrel-"+str(cast_here),ridges,point,Basis.from_scale(dims),paint_batch(),cast_here,105.0,tone)

func prop(key: String, point: Vector3, dims: Vector3, yaw := 0.0, shadows := false, reach := 105.0) -> bool:
	if not atlas.has(key):
		return false
	var mesh: Mesh = atlas[key]
	var bounds := mesh.get_aabb()
	var stretch := Vector3(dims.x/maxf(bounds.size.x,.001),dims.y/maxf(bounds.size.y,.001),dims.z/maxf(bounds.size.z,.001))
	var basis := Basis(Vector3.UP,yaw).scaled_local(stretch)
	var foot := Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
	make_cell(key+str(shadows),mesh,point-basis*foot,basis,null,shadows,reach)
	props += 1
	sources_used[key] = true
	return true

func solid(point: Vector3, dims: Vector3, yaw := 0.0) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dims
	collider.shape = shape
	collider.position = point
	collider.rotation.y = yaw
	solids.add_child(collider)
	collision_boxes += 1

func plate(_name_value: String, center: Vector3, dims: Vector2, tone: Color, yaw := 0.0, above := .002) -> void:
	var batch_key := "Paving:%d/%d" % [floori(center.x/28),floori(center.z/28)]
	if not thin_batches.has(batch_key):
		var stream := SurfaceTool.new()
		stream.begin(Mesh.PRIMITIVE_TRIANGLES)
		thin_batches[batch_key] = stream
	var stream: SurfaceTool = thin_batches[batch_key]
	var corners := [Vector3(-dims.x*.5,above,-dims.y*.5),Vector3(dims.x*.5,above,-dims.y*.5),Vector3(dims.x*.5,above,dims.y*.5),Vector3(-dims.x*.5,above,dims.y*.5)]
	var basis := Basis(Vector3.UP,yaw)
	for i in [0,1,2,0,2,3]:
		stream.set_color(tone)
		stream.set_normal(Vector3.UP)
		stream.add_vertex(center+basis*corners[i])
	visual_items += 1

func label(copy: String,location: Vector3,size_value: float,yaw: float,tint := CREAM) -> void:
	var node := Label3D.new()
	node.text = copy
	node.position = location
	node.rotation.y = yaw
	node.font_size = 34
	node.pixel_size = size_value/31.0
	node.modulate = tint
	node.outline_size = 0
	node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.visibility_range_end = 72.0 if low_power else 135.0
	add_child(node)

func people_route(ward: int,copy: String,a: Vector3,b: Vector3,half_width: float,when: Array,roles: Array,capacity := 3) -> void:
	var start := to_global(a)
	var end := to_global(b)
	public_activities.append({"ward":ward,"name":copy,"route":PackedVector2Array([Vector2(start.x,start.z),Vector2(end.x,end.z)]),
		"width":half_width,"periods":when,"roles":roles,"capacity":capacity})

func finish() -> void:
	for key in cells:
		var record: Dictionary = cells[key]
		var geometry := MultiMesh.new()
		geometry.transform_format = MultiMesh.TRANSFORM_3D
		geometry.mesh = record.mesh
		var paint_instances: bool = not record.colors.is_empty()
		geometry.use_colors = paint_instances
		geometry.use_custom_data = paint_instances
		geometry.instance_count = record.transforms.size()
		for i in record.transforms.size():
			geometry.set_instance_transform(i,record.transforms[i])
			if paint_instances:
				var tint: Color = record.colors[i]
				geometry.set_instance_color(i,tint)
				geometry.set_instance_custom_data(i,Color(finish_index(tint)/5.0,0.0,0.0))
		var node := MultiMeshInstance3D.new()
		node.name = key.replace("/","_").replace("@","_")
		node.multimesh = geometry
		node.material_override = record.material
		node.visibility_range_end = record.distance
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if record.shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	var marks := StandardMaterial3D.new()
	marks.vertex_color_use_as_albedo = true
	marks.vertex_color_is_srgb = true
	marks.cull_mode = BaseMaterial3D.CULL_DISABLED
	marks.roughness = .92
	for key in thin_batches:
		var mesh := MeshInstance3D.new()
		mesh.name = key.replace(":","_").replace("/","_")
		mesh.mesh = thin_batches[key].commit()
		mesh.material_override = marks
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.visibility_range_end = 137.0 if low_power else 204.0
		add_child(mesh)
	set_meta("atelier_pieces",visual_items)
	set_meta("atelier_props",props)
	set_meta("atelier_models",sources_used.keys())
	set_meta("atelier_colliders",collision_boxes)
	set_meta("atelier_landmarks",authored)
	set_meta("atelier_clearance",new_traversable)
	set_meta("atelier_people",public_activities)
	cells.clear()
	thin_batches.clear()
