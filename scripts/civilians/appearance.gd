extends Node3D
## Six small opaque meshes share a vertex-colour material. No physics skeleton
## or extra texture allocation is needed for everyday pedestrian animation.

const SKINS := ["#f0e2d4","#d4b8a6","#b58975","#876356","#e2d5cb","#b6a4a0","#e6d3bf"]
const INK := Color("#34313b")
const EYES := Color("#fff9ee")
const PANELS := Color("#d6b17a")
static var sphere := SphereMesh.new()
static var cube := BoxMesh.new()
static var cylinder := CylinderMesh.new()
static var plain: StandardMaterial3D
static var wardrobe_cache := {}

var pieces: Array[MeshInstance3D] = []
var person: Dictionary
var frame := 1.0
var gait := 0.0

class Part:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func add_shape(mesh: PrimitiveMesh, at: Vector3, size: Vector3, tint: Color, roll := 0.0) -> void:
		var arrays := mesh.get_mesh_arrays()
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var faces: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var base := points.size()
		var spin := Basis(Vector3.BACK,roll)
		for i in vertices.size():
			points.append(at+spin*(vertices[i]*size))
			normals.append((spin*(directions[i]/size)).normalized())
			colors.append(tint)
		for index in faces:
			indices.append(base+index)

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var art := ArrayMesh.new()
		art.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return art

static func initialize_palette() -> void:
	if plain:
		return
	sphere.radial_segments = 12
	sphere.rings = 5
	cylinder.radial_segments = 10
	cylinder.rings = 0
	plain = StandardMaterial3D.new()
	plain.vertex_color_use_as_albedo = true
	plain.vertex_color_is_srgb = true
	plain.roughness = .79

func fit(identity: Dictionary) -> void:
	initialize_palette()
	person = identity
	frame = .83+float(person.frame)*.041
	var id: int = person.id
	if not wardrobe_cache.has(id):
		if wardrobe_cache.size()>=48:
			wardrobe_cache.erase(wardrobe_cache.keys()[0])
		wardrobe_cache[id] = sew(person,frame)
	var art: Array = wardrobe_cache[id]
	var mounts := [Vector3(0,.84,0),Vector3(0,1.365,0),
		Vector3(-.263*frame,1.075,0),Vector3(.263*frame,1.075,0),
		Vector3(-.126*frame,.54,0),Vector3(.126*frame,.54,0)]
	for i in art.size():
		var model := MeshInstance3D.new()
		model.mesh = art[i]
		model.material_override = plain
		model.position = mounts[i]
		add_child(model)
		pieces.append(model)
	scale = Vector3.ONE*(float(person.height)/1.65)

static func sew(data: Dictionary, build: float) -> Array:
	var id: int = data.id
	var skin := Color(SKINS[(id*3+id/8)%SKINS.size()])
	var cloth: Color = data.fabric
	var style: int = data.wardrobe
	var side_cut: int = data.cut
	var trousers := Color("#434d59").lerp(cloth,.23+float(side_cut)*.08)
	var shoe := Color("#4c4143").lerp(cloth,.23)
	var body := Part.new()
	var jacket_width: float = (.453+[.0,.078,.026,-.036][side_cut])*build
	var hem: float = [.55,.64,.54,.42,.74,.58,.55,.57,.45,.67][style]
	body.add_shape(sphere,Vector3(0,.015,0),Vector3(jacket_width,hem,.336),cloth)
	body.add_shape(sphere,Vector3(0,.294,0),Vector3(.226,.193,.193),skin)
	var outer_layer := style in [0,4,9] and side_cut in [1,2]
	body.add_shape(sphere,Vector3(0,-.224,-.005),Vector3((.475 if outer_layer else .396)*build,.314 if outer_layer else .24,.35 if outer_layer else .307),cloth if outer_layer else trousers)
	tailor(body,style,side_cut,cloth,trousers,build)
	accessory(body,int(data.prop),cloth,build)
	var head := Part.new()
	var width: float = [.468,.425,.501,.463,.46,.484,.443,.471,.442,.456][data.face]
	head.add_shape(sphere,Vector3.ZERO,Vector3(width,.477,.428),skin)
	draw_face(head,int(data.face),width)
	style_hair(head,int(data.hair),data.hair_color,width)
	var all := [body.mesh(),head.mesh()]
	for side in [-1,1]:
		var arm := Part.new()
		var short_sleeves := style in [3,8] or (style==1 and side_cut==3)
		var sleeve_length := .22 if short_sleeves else .39+float(side_cut)*.023
		var sleeve_y := -.095 if short_sleeves else -.17
		arm.add_shape(sphere,Vector3(.026*side,sleeve_y,0),Vector3(.164*build,sleeve_length,.185),cloth)
		if short_sleeves:
			arm.add_shape(sphere,Vector3(.035*side,-.225,0),Vector3(.123*build,.224,.141),skin)
		arm.add_shape(sphere,Vector3(.033*side,-.34,0),Vector3(.148,.160,.154),skin if style!=7 else trousers.darkened(.13))
		if style in [2,4,6,7]:
			arm.add_shape(sphere,Vector3(.031*side,-.285,.004),Vector3(.156,.109,.177),cloth.darkened(.24))
		all.append(arm.mesh())
	for side in [-1,1]:
		var leg := Part.new()
		var shorts := style==8 or (style in [3,5] and side_cut in [0,3])
		var leg_width: float = .204*build+[.0,.019,.01,-.015][side_cut]
		if shorts:
			leg.add_shape(sphere,Vector3(0,-.14,.005),Vector3(leg_width,.357,.227),trousers)
			leg.add_shape(sphere,Vector3(0,-.343,.007),Vector3(.129*build,.208,.143),skin)
			leg.add_shape(sphere,Vector3(0,-.425,.012),Vector3(.148*build,.113,.171),EYES.darkened(.13))
		else:
			leg.add_shape(sphere,Vector3(0,-.21,.002),Vector3(leg_width,.53,.227),trousers)
		if style==7:
			leg.add_shape(cube,Vector3(0,-.285,.092),Vector3(.136,.117,.075),trousers.lightened(.20))
		leg.add_shape(sphere,Vector3(0,-.465,.058),Vector3(.199*build,.145,.284),shoe)
		leg.add_shape(sphere,Vector3(0,-.499,.065),Vector3(.19*build,.068,.282),shoe.lightened(.20))
		all.append(leg.mesh())
	return all

static func tailor(body: Part, style: int, cut: int, cloth: Color,trousers: Color,build: float) -> void:
	var chest := cloth.lightened(.25)
	match style:
		1: # Cross-back apron over the working blouse.
			body.add_shape(cube,Vector3(0,-.025,.143),Vector3(.285,.422,.075),trousers)
			body.add_shape(cube,Vector3(0,-.13,.186),Vector3(.179,.094,.035),cloth.lightened(.10))
			for side in [-1,1]:
				body.add_shape(cube,Vector3(side*.088,.199,.139),Vector3(.045,.162,.051),trousers,side*.18)
		2,5: # Travelling jacket and a structured, visible pack.
			body.add_shape(sphere,Vector3(0,.015,-.224),Vector3(.349*build,.435,.249),chest)
			body.add_shape(sphere,Vector3(0,.124,-.313),Vector3(.294,.232,.124),trousers)
			for side in [-1,1]:
				body.add_shape(cube,Vector3(.131*side,.093,.149),Vector3(.06,.308,.038),chest)
		3: # Training singlet, bib and leg stripe.
			body.add_shape(sphere,Vector3(0,.059,.13),Vector3(.328,.416,.144),chest)
			body.add_shape(cube,Vector3(0,.035,.194),Vector3(.085+.019*cut,.11,.022),EYES)
			body.add_shape(cube,Vector3(0,-.166,.152),Vector3(.331,.036,.025),EYES)
		6: # Visible working vest with bands and a raised radio pouch.
			body.add_shape(sphere,Vector3(0,.018,.112),Vector3(.419*build,.433,.183),PANELS)
			for y in [-.112,.105]:
				body.add_shape(cube,Vector3(0,y,.19),Vector3(.338,.042,.034),trousers)
			body.add_shape(cube,Vector3(-.105,.158,.196),Vector3(.071,.109,.045),INK)
		7: # Heavy work overalls, belt and external pockets.
			body.add_shape(cube,Vector3(0,-.154,.127),Vector3(.398*build,.065,.103),INK)
			for side in [-1,1]:
				body.add_shape(cube,Vector3(side*.092,.033,.16),Vector3(.101,.123,.065),chest)
		8: # Short coastal shirt and a broad draped collar.
			for side in [-1,1]:
				body.add_shape(sphere,Vector3(side*.078,.199,.122),Vector3(.158,.088,.112),EYES,-side*.27)
			body.add_shape(cube,Vector3(.105,.068,.157),Vector3(.08,.071,.033),chest)
		4: # Cardigan with a longer, closed hem and welt pockets.
			body.add_shape(sphere,Vector3(0,.098,.132),Vector3(.247,.335,.123),trousers)
			for side in [-1,1]:
				body.add_shape(cube,Vector3(side*.118,-.116,.162),Vector3(.095,.064,.043),chest,.26*side)
		9: # A scarf over a broad knit collar and an offset overshirt pocket.
			body.add_shape(sphere,Vector3(0,.225,.041),Vector3(.33,.125,.344),trousers)
			body.add_shape(cube,Vector3(-.083,.113,.163),Vector3(.079,.216,.038),trousers,.19)
			body.add_shape(cube,Vector3(.113,.023,.165),Vector3(.123,.091,.032),chest)
		0: # Structured jacket with contrasting lapels.
			for side in [-1,1]:
				body.add_shape(cube,Vector3(side*.058,.151,.146),Vector3(.067,.181,.052),chest,side*.29)
			body.add_shape(cube,Vector3(0,-.063,.166),Vector3(.027,.289,.035),trousers)
			body.add_shape(cube,Vector3(.118,-.098,.154),Vector3(.127,.072,.054),chest,cut*.11-.15)

static func accessory(part: Part, key: int, tone: Color, build: float) -> void:
	var tinted := tone.darkened(.28)
	match key:
		0: part.add_shape(cube,Vector3(.254*build,-.28,.101),Vector3(.183,.236,.13),PANELS,-.11)
		1: part.add_shape(sphere,Vector3(-.224*build,-.15,.121),Vector3(.193,.216,.142),tinted)
		2: part.add_shape(cube,Vector3(.111,-.024,.197),Vector3(.10,.145,.029),PANELS,.08)
		3: part.add_shape(cube,Vector3(.158,-.148,.183),Vector3(.158,.22,.07),EYES,-.10)
		4: part.add_shape(cylinder,Vector3(.243,-.13,.086),Vector3(.103,.202,.103),PANELS)
		5: part.add_shape(cube,Vector3(0,.05,.183),Vector3(.169,.117,.072),INK)
		6: part.add_shape(sphere,Vector3(0,.237,.026),Vector3(.304,.085,.276),tinted)
		7: part.add_shape(cube,Vector3(-.136,-.146,.146),Vector3(.151,.128,.10),PANELS)
		8: part.add_shape(sphere,Vector3(-.228,-.10,-.09),Vector3(.166,.25,.14),chest_tint(tone))
		9: part.add_shape(cube,Vector3(.029,-.021,.17),Vector3(.038,.332,.041),PANELS,.57)
		10: part.add_shape(sphere,Vector3(.251,-.20,.067),Vector3(.19,.178,.184),PANELS)

static func chest_tint(tone: Color) -> Color:
	return tone.lerp(Color("#947759"),.50)

static func draw_face(head: Part, key: int, width: float) -> void:
	for side in [-1,1]:
		var lift := .020+float(key%3)*.008
		var roll: float = side*([.22,.04,.32,-.06,.12][key%5])
		var span := .102+float(key%3)*.016
		var height := .046+float((key+2)%4)*.009
		var center := Vector3(side*width*.23,lift,.184)
		head.add_shape(sphere,center,Vector3(span,height,.072),INK,roll)
		head.add_shape(sphere,center+Vector3(0,.003,.026),Vector3(span*.74,height*.67,.032),EYES,roll)
		if key in [3,7]:
			head.add_shape(cube,Vector3(side*.107,.089,.187),Vector3(.108,.025,.052),INK,roll*.22)
		if key in [2,8]:
			head.add_shape(sphere,center+Vector3(0,.002,.023),Vector3(span*1.14,height*1.35,.043),INK.lightened(.11),roll)
			head.add_shape(sphere,center+Vector3(0,.002,.042),Vector3(span*.91,height*.96,.029),Color("#a6c4c0"),roll)
	if key in [2,8]:
		head.add_shape(cube,Vector3(0,.032,.223),Vector3(.098,.014,.025),INK.lightened(.11))
	if key in [1,6]:
		head.add_shape(sphere,Vector3(0,-.122,.155),Vector3(.220,.130,.139),INK.lightened(.34 if key==6 else .10))
	var mouth := .014+float(key%4)*.006
	for side in [-1,1]:
		head.add_shape(sphere,Vector3(side*.011,-.073,.203),Vector3(mouth,.015,.029),INK,side*(.21 if key%2==0 else -.27))

static func style_hair(head: Part, key: int, tone: Color, width: float) -> void:
	if key==0:
		return
	if key in [10,11,12,13]:
		head.add_shape(sphere,Vector3(0,.155,-.008),Vector3(width*1.07,.229,.459),tone)
		match key:
			10: head.add_shape(sphere,Vector3(0,.113,.191),Vector3(width*.89,.052,.245),tone.darkened(.12))
			11: head.add_shape(cylinder,Vector3(0,.125,0),Vector3(.311,.064,.276),tone.darkened(.28))
			12: head.add_shape(sphere,Vector3(0,.231,0),Vector3(.144,.131,.147),tone.lightened(.22))
			13: head.add_shape(cylinder,Vector3(0,.104,0),Vector3(.342,.041,.32),tone.lightened(.26))
		return
	head.add_shape(sphere,Vector3(0,.132,-.052),Vector3(width*1.012,.253,.401),tone)
	match key:
		1,2: # asymmetrical fringe
			head.add_shape(sphere,Vector3(-.079,.122,.103),Vector3(.304,.133,.252),tone,.25 if key==1 else -.25)
		3,4: # layered bob or shoulder-length sides
			for side in [-1,1]:
				head.add_shape(sphere,Vector3(side*.155,-.038,-.023),Vector3(.18,.34+.143*float(key==4),.334),tone,side*.13)
		5,6: # high or low bun
			head.add_shape(sphere,Vector3(.058,.258 if key==5 else .035,-.146),Vector3(.192,.212,.211),tone.darkened(.13))
		7,8: # short coiled or loose curls
			for i in 6:
				var turn := TAU*i/6.0
				head.add_shape(sphere,Vector3(cos(turn)*.156,.175+(i%2)*.064,sin(turn)*.112),Vector3.ONE*(.188 if key==7 else .211),tone)
		9:
			head.add_shape(sphere,Vector3(-.168,-.142,-.134),Vector3(.147,.399,.197),tone,.29)

func pose(delta: float, pace: float, gesture: int, look: float, signed_side: float) -> void:
	if pieces.is_empty():
		return
	gait += delta*(3.0+4.0*pace)/float(person.stride)*.52
	var step := sin(gait)*clampf(pace*.58,0.0,.71)
	var blend := clampf(delta*11.0,0.0,1.0)
	var signal_wave := sin(gait*.64+float(person.id))*.20
	var left := -.75 if gesture in [1,3,4,5] else (-1.09 if gesture==6 else 0.0)
	var right := -.94 if gesture in [2,5,6,8] else 0.0
	if gesture==7:
		right = -1.32+signal_wave*.7
		left = -.53
	if gesture==9:
		left = -.65
		right = -.67
	pieces[0].rotation.z = lerpf(pieces[0].rotation.z,step*.065+signed_side*.085,blend)
	pieces[1].rotation.y = lerpf(pieces[1].rotation.y,look,blend)
	pieces[1].rotation.x = lerpf(pieces[1].rotation.x,.15 if gesture in [1,2,3] else -.04,blend)
	pieces[2].rotation.x = lerpf(pieces[2].rotation.x,step+left,blend)
	pieces[3].rotation.x = lerpf(pieces[3].rotation.x,-step+right,blend)
	pieces[4].rotation.x = lerpf(pieces[4].rotation.x,-step,blend)
	pieces[5].rotation.x = lerpf(pieces[5].rotation.x,step,blend)

func shadows(enabled: bool) -> void:
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part in pieces:
		part.cast_shadow = mode
