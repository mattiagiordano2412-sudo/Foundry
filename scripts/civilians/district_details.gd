extends Node3D
## Ground-level wayfinding and service markings, using the existing collision
## surface. No new obstacles, random clutter, or lane changes.
const Props := preload("res://scripts/graphics/site_props.gd")
const Sites := preload("res://scripts/civilians/neighborhoods.gd")
const Places := preload("res://scripts/civilians/catalog.gd")
# Local signage: title, secondary text, paving color, accent, local style.
const ART := {
	0:["VIA DELLE MAREE","UFFICI  /  PIAZZA","#424b53","#c4af77",0],
	1:["MERCATO COPERTO","BANCO FRESCO  /  RITIRO","#79493e","#ebc79e",1],
	2:["MARINA","PORTO  /  PASSEGGIATA","#3b6b72","#dbe0c3",2],
	3:["LIDO NORD","ACCESSO AL MARE","#527980","#e6d9a8",2],
	4:["CASCATA","SENTIERO  /  BELVEDERE","#525d47","#dad0a4",3],
	5:["AERODROMO","PIAZZALE PUBBLICO","#4d5b62","#d8be76",4],
	6:["BELVEDERE","GIRO PANORAMICO","#525d47","#dad0a4",3],
	7:["VALLE","STAZIONE  /  STUDI","#424b53","#c4af77",0],
	8:["DEPOSITO SUD","RITIRO  /  CONSEGNE","#574d48","#d6ac6c",4],
	9:["PICCOLA CITTA","BOTTEGHE  /  PIAZZA","#795c4c","#e5cbaa",1],
	10:["PORTO OCCIDENTALE","BANCHINA PUBBLICA","#3b6b72","#dbe0c3",2],
	11:["FOCE","PASSERELLA","#525d47","#dad0a4",3],
	12:["MOLO","MAGAZZINI  /  SERVIZI","#3b6b72","#dbe0c3",2],
	13:["PIAZZA","BAR  /  SERVIZI","#424b53","#c4af77",0],
	14:["BOSCO","ANELLO DEL PINO","#525d47","#dad0a4",3],
	15:["LIDO","ACCESSO AL MARE","#3b6b72","#dbe0c3",2],
	16:["PIAZZALE","AERODROMO","#4d5b62","#d8be76",4],
	17:["OFFICINE","RITIRI  /  RIPARAZIONI","#574d48","#d6ac6c",4],
	18:["VIA DELLE CASE","PASSAGGIO PUBBLICO","#795c4c","#e5cbaa",1],
	19:["PINE FUEL","MART  /  POMPE","#35504c","#e4c484",4],
	20:["BAITE DI PINE CREEK","SENTIERO  /  CENTRO","#545b46","#e0ce9f",3],
	21:["LAGO DI PINE CREEK","ANELLO DEL LAGO","#3f6861","#d7ddba",3],
	22:["BOTTEGHE HOOD","ALIMENTARI  /  RICAMBI","#785044","#f0c992",1],
	23:["CAMPO HOOD","BASKET  /  BORDO CAMPO","#404f73","#f2c583",5],
	24:["OFFICINE DEL PONTE","RITIRO  /  SERVIZI","#54473e","#e8ba6e",4],
}
var plans: Array[Dictionary] = []
var fixed := {}
var checked := {}
var profiles: Array[Dictionary] = []

func install(map_id: StringName,hood: bool) -> void:
	profiles = Places.zones(map_id,hood)
	if map_id==&"unified":
		# Shared corridors should get a single physical sign, not two.
		profiles = profiles.filter(func(d: Dictionary)->bool:return d.map!=&"compact")

func build_near(routes: RefCounted,terrain: Node3D,origin: Vector3) -> void:
	var local := Vector2(origin.x,origin.z)
	for ward in profiles:
		var key: int = ward.key
		if checked.has(key):
			continue
		var path: PackedVector2Array = ward.route
		var nearest := Geometry2D.get_closest_point_to_segment(local,path[0],path[1])
		if nearest.distance_to(local)>168.0:
			continue
		checked[key] = true
		var panel := create_site(ward,routes,terrain)
		if panel:
			add_child(panel)
			fixed[key] = panel
		# Do not finish multiple sites on the same streaming sample.
		break

func create_site(ward: Dictionary,routes: RefCounted,terrain: Node3D) -> Node3D:
	var path: PackedVector2Array = ward.route
	var axis := path[0].direction_to(path[1])
	var side := axis.orthogonal()
	var centers: Array[Vector3] = []
	# Look away from the busiest walking lane first and keep all panels outside
	# marked roads and off colliders. Draw calls are bounded and distance-culled.
	for i in [3,7,5]:
		for t in [.74,.52,.33,.13,.86]:
			var sample: Vector2 = path[0].lerp(path[1],t)
			for offset in [1.0,-1.0,.62,-.62]:
				var p: Vector2 = sample+side*(float(ward.width)*offset+.13)+axis*(float(i)*.27-1.20)
				if Props.on_road(terrain,p) or Props.on_road(terrain,p+axis*1.25) or Props.on_road(terrain,p-axis*1.25) or Props.on_road(terrain,p+side*.61) or Props.on_road(terrain,p-side*.61):
					continue
				var floor_point: Vector3 = routes.floor_at(p)
				if not floor_point.is_finite() or centers.any(func(c: Vector3) -> bool: return c.distance_to(floor_point)<4.0):
					continue
				var level := true
				for sign_value in [-1,1]:
					var end: Vector2 = p+axis*1.12*float(sign_value)
					var candidate: Vector3 = routes.floor_at(end,floor_point.y)
					if not candidate.is_finite() or absf(floor_point.y-candidate.y)>.045:
						level = false
						break
					if not routes.usable(floor_point,candidate,true):
						level = false
						break
				if level:
					centers.append(floor_point)
					break
			if centers.size()>=2:
				break
		if centers.size()>=2:
			break
	if centers.is_empty():
		return null
	var root := Node3D.new()
	root.name = "Identity_%s" % Sites.PLACES[ward.key][0]
	var data: Array = ART[ward.key]
	var first := centers[0]
	var floor_offset := .067
	var heading := atan2(side.x,side.y)
	root.position = first+Vector3.UP*floor_offset
	root.rotation.y = heading
	var plate := Color(data[2])
	var highlight := Color(data[3])
	var style: int = data[4]
	var local_items := [
		[Vector3.ZERO,Vector2(2.38,.96),plate],
		[Vector3(0,.002,-.456),Vector2(2.38,.038),highlight.darkened(.17)],
		[Vector3(0,.002,.456),Vector2(2.38,.038),highlight.darkened(.17)],
	]
	# More than a generic nameplate: wayfinding, plaza grids, deck cleats,
	# timber inlays, service hatch/slats and court stripes.
	for idx in 7:
		var x := -.97+float(idx)*.32
		match style:
			0: local_items.append([Vector3(x,.002,-.66),Vector2(.16,.18),highlight.darkened(.36)])
			1: local_items.append([Vector3(x,.002,-.67),Vector2(.24,.24),plate.lightened(.11 if idx%2 else .26)])
			2: local_items.append([Vector3(x,.002,-.67),Vector2(.066,.34),highlight.darkened(.13)])
			3: local_items.append([Vector3(x,.002,-.64),Vector2(.29,.17),plate.lightened(.19 if idx%2 else .30)])
			4: local_items.append([Vector3(x,.002,-.66),Vector2(.047,.29),highlight.darkened(.25)])
			5: local_items.append([Vector3(x,.002,-.61),Vector2(.17,.067),highlight])
	place_marks(root,local_items)
	letter(root,data[0],Vector3(0,.010,-.08),.0064,highlight)
	letter(root,data[1],Vector3(0,.010,.20),.0035,highlight.lightened(.07))
	if centers.size()>1:
		var partner := Node3D.new()
		root.add_child(partner)
		partner.position = Basis(Vector3.UP,-heading)*(centers[1]-first)
		var marker := [ [Vector3.ZERO,Vector2(.68,.47),plate] ]
		for i in 5:
			marker.append([Vector3(-.25+i*.125,.004,0),Vector2(.038,.36),highlight.darkened(.22)])
		place_marks(partner,marker)
	return root

func place_marks(parent: Node3D,items: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for record in items:
		var p: Vector3 = record[0]
		var d: Vector2 = record[1]*.5
		var corners := [
			p+Vector3(-d.x,0,-d.y),p+Vector3(d.x,0,-d.y),
			p+Vector3(d.x,0,d.y),p+Vector3(-d.x,0,d.y),
		]
		for idx in [0,1,2,0,2,3]:
			st.set_color(record[2])
			st.set_normal(Vector3.UP)
			st.add_vertex(corners[idx])
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .88
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = 62.0
	parent.add_child(mesh)

func letter(parent: Node3D,copy: String,point: Vector3,size_value: float,tint: Color) -> void:
	var sign_label := Label3D.new()
	sign_label.text = copy
	sign_label.font_size = 27
	sign_label.pixel_size = size_value
	sign_label.outline_size = 0
	sign_label.modulate = tint
	sign_label.position = point
	sign_label.rotation.x = -PI*.5
	sign_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sign_label.visibility_range_end = 42.0
	parent.add_child(sign_label)
