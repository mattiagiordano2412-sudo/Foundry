extends "res://scripts/island/street_art_night.gd"
## The actual Gallerìa del Mercato forecourt and three reserved buildings.
## Covers the previously featureless aprons within the existing bounds.
const COURT62 := [
	Vector2(-1226.0,-269.5),Vector2(-1218,-271),Vector2(-1209,-270),Vector2(-1207,-263),
	Vector2(-1176,-265),Vector2(-1174,-250),Vector2(-1208,-246),Vector2(-1217,-250),
	Vector2(-1221.2,-250.5)
]
const STONE62 := Color("#c7b89e")
const OCHRE62 := Color("#a58665")
const JADE62 := Color("#63817a")
const GRAPHITE62 := Color("#505960")
const BLOOM62 := Color("#895f4e")
const TILE_SHADER62 := preload("res://assets/island_author_tiles.gdshader")
const TILE_ATLAS62 := preload("res://assets/environment/detail/street_tiles61.png")
var seats:=0

static func install(region:Node3D,mobile:bool)->void:
	var art:=new()
	region.add_child(art)
	art.land=region
	art.begin("MarketCourtArt",mobile)
	art.setup_mats()
	art.inlay62()
	art.civic_fronts62()
	art.shelter62()
	art.finish()
	art.set_meta("market_mounts_62",art.facade_mounts)
	art.set_meta("market_seats_62",art.seats)

func shade_course62(p:Vector2,ix:int,iz:int)->Color:
	var tone:=STONE62.lerp(OCHRE62,float(posmod(ix*9+iz*17,11))*.029)
	var west:=p-Vector2(-1217.8,-256.7)
	var east:=p-Vector2(-1186.2,-255.6)
	var local:=west if west.length()<east.length() else east
	var r:=local.length()
	# Deliberate Deco sunburst motif at the two slow points, linked by a
	# thin path band. Pattern is material only and survives all weather.
	if r<.92:return JADE62.darkened(.20)
	if r<6.0:
		var period:=fposmod(local.angle()+PI,PI/6.)/(PI/6.)
		if r>5.38:return JADE62.lightened(.12) if r<5.68 else OCHRE62
		if period<.15 or period>.84:return OCHRE62
		if period<.52:return STONE62.darkened(.088)
		return STONE62.lightened(.11)
	var axis:=absf(p.y-(-256.55+.027*(p.x+1199.0)))
	if absf(axis-3.1)<.45:return JADE62
	if absf(axis-2.45)<.25:return BLOOM62
	return tone

func exact_grade62(p:Vector2)->Vector3:
	var h:Vector3=land.at(p)
	h.y+=.204
	return h

func inlay62()->void:
	var stone:=batch_stream()
	var outline:=PackedVector2Array(COURT62)
	var step:=.67
	var cells_kept:=0
	var probes:=PackedVector3Array()
	for ix in range(floori(-1226./step),ceili(-1174./step)):
		for iz in range(floori(-271./step),ceili(-246./step)):
			var q:=Vector2(ix,iz)*step
			var square:=PackedVector2Array([q,q+Vector2(step,0.),q+Vector2.ONE*step,q+Vector2(0.,step)])
			for part:PackedVector2Array in Geometry2D.intersect_polygons(outline,square):
				var mid:=Vector2.ZERO
				var legal:=true
				for p in part:
					mid+=p/float(part.size())
					if land.is_road_lane(p,.12) or land.ground(p)<.12:legal=false
				if not legal or land.is_road_lane(mid,.15):continue
				var index:=Geometry2D.triangulate_polygon(part)
				var tint:=shade_course62(mid,ix,iz)
				for k in range(0,index.size(),3):
					var aa:=exact_grade62(part[index[k]])
					var bb:=exact_grade62(part[index[k+1]])
					var cc:=exact_grade62(part[index[k+2]])
					if (cc-aa).cross(bb-aa).y<0.:
						var temp:=bb
						bb=cc
						cc=temp
					var normal:Vector3=(cc-aa).cross(bb-aa).normalized()
					for p in [aa,bb,cc]:
						stone.set_uv(Vector2(p.x,p.z)*.46)
						stone.set_normal(normal)
						stone.set_color(tint)
						stone.add_vertex(p)
				if not index.is_empty():
					cells_kept+=1
					if cells_kept%27==0:probes.append(exact_grade62(mid))
	if cells_kept>0:
		var mat:=ShaderMaterial.new()
		mat.shader=TILE_SHADER62
		mat.set_shader_parameter("finish_detail",TILE61)
		mat.set_shader_parameter("finish_atlas",TILE_ATLAS62)
		mat.set_shader_parameter("finish_library",FINISH_LIBRARY)
		mat.set_shader_parameter("surface_language",2)
		mat.set_shader_parameter("slab_pitch",Vector2(1.03,.68))
		node_mesh(stone,"Piazza del Mercato superfice in pietra a raggi",mat)
		set_meta("market_inlay_cells_62",cells_kept)
		set_meta("market_inlay_probe_62",probes)

func civic_fronts62()->void:
	for row in [
		[Vector2(-1206,-267.5),-.14,Vector2(12.,9.),0],
		[Vector2(-1192,-267),-.12,Vector2(14.,9.5),1],
		[Vector2(-1178,-267),.14,Vector2(12.,10.),2]
	]:
		var origin:=align(row[0],float(row[1]))
		var dims:Vector2=row[2]
		var profile:int=row[3]
		var front:=face(origin,0,dims.y*.5+.047,0.)
		var flank:=face(origin,-dims.x*.5-.045,0,-PI*.5)
		var enamel:Color=[Color("#5e7768"),Color("#7f5652"),Color("#4c6a73")][profile]
		var plaster:Color=[Color("#c8b78f"),Color("#bb9b83"),Color("#b7bdaf")][profile]
		# Distinct middle and end motifs, with Shop Row bays left intact.
		for u in [-.46,-.145,.145,.46]:
			face_pilaster(front,float(u)*dims.x,3.8,plaster)
			if absf(float(u))>.4:veranda_lamp(front,float(u)*dims.x,2.38)
		mount(front,Vector3(0,3.72,.15),Vector3(dims.x*.954,.165,.33),plaster)
		mount(front,Vector3(0,3.89,.173),Vector3(dims.x*.95,.115,.36),enamel)
		mount(flank,Vector3(0,3.63,.148),Vector3(dims.y*.954,.155,.29),plaster)
		mount(flank,Vector3(0,.27,.112),Vector3(dims.y*.95,.41,.19),plaster.darkened(.24))
		for p in [-.42,.42]:
			face_pilaster(flank,float(p)*dims.y,3.75,plaster)
		for j in 2:
			var x:=dims.y*(-.248+.496*float(j))
			var c32:=enamel.lightened(float(j)*.16)
			mount(flank,Vector3(x,1.56,.092),Vector3(dims.y*.405,2.44,.15),c32.darkened(.43))
			mount(flank,Vector3(x,.45,.181),Vector3(dims.y*.414,.515,.26),c32)
			mount(flank,Vector3(x,2.89,.181),Vector3(dims.y*.416,.22,.29),plaster.darkened(.25))
			mount(flank,Vector3(x,1.73,.19),Vector3(dims.y*.33,1.54,.12),Color("#415250"))
			if profile==2:
				mount(flank,Vector3(x,1.71,.268),Vector3(.09,1.87,.09),plaster)
			else:
				for side in [-1,1]:
					mount(flank,Vector3(x+float(side)*dims.y*.063,1.71,.264),Vector3(.079,1.93,.115),plaster)
			mount(flank,Vector3(x,2.54,.274),Vector3(dims.y*.361,.088,.138),plaster)
			veranda_lamp(flank,x,3.17)
		if profile==0:
			for n in 7:
				var p:float=-dims.y*.39+float(n)*dims.y*.13
				mount(flank,Vector3(p,3.95,.130),Vector3(.17,.33,.23),plaster.lightened(.17))
		elif profile==1:
			mount(flank,Vector3(0,4.0,.141),Vector3(dims.y*.89,.21,.23),OCHRE62)
		else:
			mount(flank,Vector3(0,4.0,.161),Vector3(dims.y*.87,.18,.27),JADE62)

func shelter62()->void:
	# Keep shelter's prior passage width and post collision. Inner beamwork
	# is high above NPC and hero heads, and uses the existing roof shape.
	var t:=align(Vector2(-1193,-253),-.10)
	for side in [-1,1]:
		var z:=float(side)*1.78
		mount(t,Vector3(0,2.97,z),Vector3(20.24,.15,.23),Color("#714938"))
		for i in 9:
			var x:=-9.2+float(i)*2.30
			mount(t,Vector3(x,3.08,z),Vector3(.13,.21,.38),STONE62.darkened(.17))
			if i%2==0:
				mount(t,Vector3(x,2.87,z),Vector3(.28,.11,.25),GRAPHITE62)
				barrel(t*Vector3(x,2.766,z),Vector3(.16,.109,.16),Color("#deaf69"),false)
	for q in [Vector2(-1208.85,-248.48),Vector2(-1176.57,-249.97)]:
		if not item_p(q,1.22):continue
		bounded_bed(q,Vector2(1.17,3.10),.28)
		seats+=1
