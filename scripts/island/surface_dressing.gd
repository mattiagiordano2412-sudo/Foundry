extends Node3D
## Deterministic near-field batches. Records are built from real path and plaza
## surfaces, then only the current few 72m sectors get a render mesh.

enum DetailTheme { CIVIC, SHOPS, PORT, MARINA, SUBURB, WOODS, ROCK, BEACH, HOOD, PINE, RURAL, CANAL }
const Layout := preload("res://scripts/island/outskirts_layout.gd")
const ES := 72.0
const STATION_LAND := Rect2(974,-373,122,130)
const TINTS := [
	[Color("#726c67"),Color("#c1b6a4"),Color("#9c8060")],
	[Color("#625f5a"),Color("#baac9c"),Color("#797044")],
	[Color("#4a4b4a"),Color("#a59477"),Color("#936339")],
	[Color("#637372"),Color("#b2b8a7"),Color("#ba9d61")],
	[Color("#6d665c"),Color("#b0a18a"),Color("#8b764a")],
	[Color("#4b4a34"),Color("#8c855a"),Color("#9b7845")],
	[Color("#5f625e"),Color("#95958a"),Color("#747657")],
	[Color("#897a60"),Color("#c1b998"),Color("#a5936b")],
	[Color("#4b4a46"),Color("#91877e"),Color("#966749")],
	[Color("#6a654a"),Color("#b19564"),Color("#966f43")],
	[Color("#6e6946"),Color("#9b8a67"),Color("#8e8247")],
	[Color("#5a685f"),Color("#919d8a"),Color("#7e8057")]
]
const PAPER := [Color("#acaca0"),Color("#998566"),Color("#998d70"),Color("#b1a59a"),Color("#9c937d")]

var atlas: Dictionary = {}
var no_scatter: Dictionary = {}
var rendered: Dictionary = {}
var desired: Array[Vector2i] = []
var queue: Array[Vector2i] = []
var terrain: Node3D
var actor: Node3D
var mobile := true
var current := Vector2i(99999,99999)
var material: StandardMaterial3D
var tick := 0.0
var records := 0
var theme_counts: Dictionary = {}

func mount(island: Node3D, listener: Node3D, low: bool) -> void:
	name = "NearFieldSurfaceDetail"
	terrain = island
	actor = listener
	mobile = low
	process_mode = Node.PROCESS_MODE_PAUSABLE
	material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = .96
	material.disable_receive_shadows = false
	for lot: Rect2 in terrain.reserved_lots:
		var padded:=lot.grow(.20)
		var a:=cell(padded.position)
		var b:=cell(padded.end)
		for z in range(a.y,b.y+1):
			for x in range(a.x,b.x+1):
				var sector:=Vector2i(x,z)
				if not no_scatter.has(sector):
					no_scatter[sector]=[]
				no_scatter[sector].append(padded)
	refresh(cell(planar(actor.global_position)))
	set_process(true)

func planar(v: Vector3) -> Vector2:
	return Vector2(v.x,v.z)

func cell(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x/ES),floori(p.y/ES))

func theme(p: Vector2, height: float) -> int:
	if Layout.PARCEL.has_point(p):
		return DetailTheme.HOOD if p.y<136.0 and p.x<150.0 else DetailTheme.PINE
	if height>54.0:
		return DetailTheme.ROCK
	if p.x< -1390.0 and p.y< -600.0:
		return DetailTheme.PORT
	if p.x< -1058.0 and p.y<110.0:
		return DetailTheme.CIVIC
	if p.x< -565.0 and p.y<275.0:
		return DetailTheme.SHOPS
	if p.x>620.0 and p.y>520.0:
		return DetailTheme.MARINA
	if p.y< -850.0 and p.x<475.0 or height<.85:
		return DetailTheme.BEACH
	if p.x>840.0 and p.y<230.0:
		return DetailTheme.WOODS
	if p.y>225.0 and p.x> -375.0 and p.x<135.0:
		return DetailTheme.CANAL
	if p.x>360.0 and p.y<40.0:
		return DetailTheme.RURAL
	if p.x< -760.0 or p.x>650.0:
		return DetailTheme.SUBURB
	return DetailTheme.RURAL

# a,b are the entry width; c,d the following width. Height and tangent are
# taken from the tessellation used to draw the path, not another road spline.
func record_quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,mode: int, forced := -1) -> void:
	var start := (a+b)*.5
	var stop := (c+d)*.5
	var v := planar(stop-start)
	var length := v.length()
	if length<.22:
		return
	var angle := atan2(v.y,v.x)
	var q := planar(start)
	var seed_value: int=absi(floori(q.x*51.+q.y*127.)^floori(q.x*17.-q.y*77.))
	var amount := clampi(ceili(length/4.5),1,12)
	for i in amount:
		if length<1.6 and posmod(seed_value+i*17,4)!=0:
			continue
		var t := (float(i)+(.24 if (seed_value+i)%2==0 else .69))/amount
		var edge := a.lerp(c,t) if (seed_value+i)%2==0 else b.lerp(d,t)
		var other := b.lerp(d,t) if (seed_value+i)%2==0 else a.lerp(c,t)
		var center := edge.lerp(other,.045 if mode==2 else (.17+.09*float(posmod(seed_value+i,3))))
		var kind: int=forced if forced>=0 else theme(planar(center),center.y)
		add_sample(center,angle,kind,mode,seed_value+i*1327)

func add_sample(origin: Vector3, yaw: float, key: int, mode: int, seed_value: int) -> void:
	var sector := cell(planar(origin))
	if not atlas.has(sector):
		atlas[sector]=[]
	var list: Array=atlas[sector]
	if list.size()>=390:
		return
	list.append([origin,yaw,key,mode,seed_value])
	records+=1
	theme_counts[key]=int(theme_counts.get(key,0))+1

func refresh(center: Vector2i) -> void:
	current=center
	desired.clear()
	queue.clear()
	var radius := 1 if mobile else 2
	for z in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			if not mobile and x*x+z*z>5:
				continue
			desired.append(center+Vector2i(x,z))
	desired.sort_custom(func(a: Vector2i,b: Vector2i) -> bool: return (a-center).length_squared()<(b-center).length_squared())
	for prev in rendered.keys():
		if prev not in desired:
			rendered[prev].queue_free()
			rendered.erase(prev)
	for wanted in desired:
		if not rendered.has(wanted):
			queue.append(wanted)

func _process(delta: float) -> void:
	if not is_instance_valid(actor):
		return
	tick+=delta
	if tick>=.24:
		tick=0.0
		var here := cell(planar(actor.global_position))
		if here!=current:
			refresh(here)
	if not queue.is_empty():
		var next: Vector2i=queue.pop_front()
		build_sector(next)

func build_sector(index: Vector2i) -> void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	var n := 0
	for sample in atlas.get(index,[]):
		var p: Vector3=sample[0]
		var key: int=sample[2]
		var mode: int=sample[3]
		rng.seed=sample[4]
		var tilt: float=sample[1]
		var facing:=Vector3(cos(tilt),0,sin(tilt))
		var lot: Vector2=planar(p)
		if mode!=2 and key!=DetailTheme.HOOD and key!=DetailTheme.PINE and terrain.is_road_lane(lot,.04):
			continue
		stamp(st,p+Vector3.UP*.021,facing,key,mode,rng)
		n+=1
	rng.seed=131127+index.x*137827+index.y*89363
	var base:=Vector2(index)*ES
	var scatter:=9 if mobile else 11
	for z in scatter:
		for x in scatter:
			var p:=base+(Vector2(x,z)+Vector2(rng.randf(),rng.randf()))*(ES/scatter)
			if not terrain.REGION_BOUNDS.has_point(p) or STATION_LAND.has_point(p) or Layout.PARCEL.has_point(p):
				continue
			var ground: Vector3=terrain.at(p)
			if ground.y<.22 or ground.y>235.0 or terrain.is_road_lane(p,1.9):
				continue
			if scatter_is_reserved(p,index):
				continue
			var floor_grade := absf(terrain.ground(p+Vector2(1.0,0))-ground.y)+absf(terrain.ground(p+Vector2(0,1.0))-ground.y)
			if floor_grade>1.3:
				continue
			var angle:=rng.randf()*TAU
			stamp(st,ground+Vector3.UP*.009,Vector3(cos(angle),0,sin(angle)),theme(p,ground.y),3,rng)
			n+=1
	var batch:=MeshInstance3D.new()
	batch.name="SurfaceSector_%s_%s" % [index.x,index.y]
	if n>0:
		batch.mesh=st.commit()
		batch.material_override=material
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	rendered[index]=batch

func scatter_is_reserved(p: Vector2,index: Vector2i) -> bool:
	for lot: Rect2 in no_scatter.get(index,[]):
		if lot.has_point(p):
			return true
	for car: Vector2 in terrain.road_keep_clear:
		if p.distance_squared_to(car)<81.0:
			return true
	return false

func stamp(st: SurfaceTool,p: Vector3,dir: Vector3,key: int,mode: int,rng: RandomNumberGenerator) -> void:
	var palette: Array=TINTS[key]
	var side := Vector3(-dir.z,0,dir.x)
	var selection:=rng.randi_range(0,9)
	if mode==3 or mode==0 or key in [DetailTheme.WOODS,DetailTheme.PINE,DetailTheme.BEACH,DetailTheme.ROCK]:
		natural(st,p,dir,side,key,palette,rng,mode)
		return
	if mode==2:
		# Road repairs and grit stay flush so they cannot touch tyres.
		if selection<3:
			plate(st,p,dir,side,rng.randf_range(.27,.58),rng.randf_range(.10,.24),Color("#49474a").lerp(palette[0],.25))
			thin(st,p,dir,side,.37,.017,Color("#3a383a"))
		else:
			grit(st,p,dir,side,palette,rng,5)
		return
	match key:
		DetailTheme.PORT:
			if selection<4:
				drain(st,p,dir,side,palette,false)
			elif selection<6:
				plate(st,p,dir,side,.44,.16,palette[0])
				for i in 3:
					plate(st,p+dir*(float(i)-1.0)*.20+Vector3.UP*.002,dir,side,.038,.15,Color("#b18a4d"))
			else:
				grit(st,p,dir,side,palette,rng,6)
		DetailTheme.CIVIC:
			if selection<3:
				drain(st,p,dir,side,palette,true)
			elif selection<7:
				paver(st,p,dir,side,palette,rng)
			else:
				loose_leaves(st,p,dir,side,palette,rng,6)
		DetailTheme.HOOD:
			if selection<3:
				crack(st,p,dir,side,palette,rng)
			elif selection<6:
				paver(st,p,dir,side,palette,rng)
			elif selection<8:
				drain(st,p,dir,side,palette,false)
			else:
				var scrap: Color=PAPER[rng.randi_range(0,PAPER.size()-1)]
				plate(st,p,dir,side,.071,.047,scrap,.021)
				grit(st,p+dir*.15,dir,side,palette,rng,5)
		DetailTheme.MARINA,DetailTheme.CANAL:
			if selection<4:
				drain(st,p,dir,side,palette,true)
			elif selection<7:
				plate(st,p,dir,side,.15,.13,palette[0])
				plate(st,p+Vector3.UP*.004,dir,side,.115,.098,Color("#9c9b82"))
				thin(st,p+Vector3.UP*.008,dir,side,.104,.007,palette[0])
			else:
				grit(st,p,dir,side,palette,rng,7)
		_:
			if selection<3:
				drain(st,p,dir,side,palette,false)
			elif selection<5:
				crack(st,p,dir,side,palette,rng)
			elif selection<8:
				loose_leaves(st,p,dir,side,palette,rng,7)
			else:
				grit(st,p,dir,side,palette,rng,6)

func natural(st: SurfaceTool,p: Vector3,dir: Vector3,side: Vector3,key: int,palette: Array,rng: RandomNumberGenerator,mode: int) -> void:
	if key==DetailTheme.BEACH:
		grit(st,p,dir,side,palette,rng,6)
	elif key==DetailTheme.ROCK:
		grit(st,p,dir,side,palette,rng,9,.61)
	else:
		loose_leaves(st,p,dir,side,palette,rng,8 if key in [DetailTheme.WOODS,DetailTheme.PINE] else 5)
		grit(st,p,dir,side,palette,rng,4)
		var width:=.32 if mode==0 else 1.15
		for i in (4 if mode==0 else 9):
			var q:=p+dir*rng.randf_range(-width,width)+side*rng.randf_range(-width,width)
			if mode==3:
				q.y=terrain.ground(planar(q))+.009
			var blade:=rng.randf_range(.06,.25)
			var color: Color=pallet_leaf(key,rng)
			tri(st,[q-side*blade*.10,q+side*blade*.10,q+Vector3.UP*blade+dir*blade*.46],color)

func pallet_leaf(key: int,rng: RandomNumberGenerator) -> Color:
	return Color("#546439").lerp(Color("#b1a264") if key in [DetailTheme.PINE,DetailTheme.WOODS,DetailTheme.RURAL] else Color("#8e9459"),rng.randf())

func drain(st: SurfaceTool,p: Vector3,dir: Vector3,side: Vector3,palette: Array,round_grate: bool) -> void:
	if round_grate:
		for i in 9:
			var a:=Vector2.from_angle(i*TAU/9.)*.20
			var b:=Vector2.from_angle((i+1)*TAU/9.)*.20
			tri(st,[p,p+dir*a.x+side*a.y,p+dir*b.x+side*b.y],palette[0])
		plate(st,p+Vector3.UP*.003,dir,side,.110,.097,palette[1].darkened(.23))
	else:
		plate(st,p,dir,side,.24,.14,palette[0].darkened(.20))
		plate(st,p+Vector3.UP*.002,dir,side,.216,.12,palette[0].lightened(.15))
	for i in (5 if round_grate else 8):
		var gap:=float(i)-(2.0 if round_grate else 3.5)
		plate(st,p+dir*gap*.046+Vector3.UP*.006,dir,side,.012,.081,palette[0].darkened(.36))

func paver(st: SurfaceTool,p: Vector3,dir: Vector3,side: Vector3,palette: Array,rng: RandomNumberGenerator) -> void:
	var span:=rng.randf_range(.23,.39)
	plate(st,p,dir,side,span,.17,palette[0])
	plate(st,p+Vector3.UP*.004,dir,side,span-.018,.153,palette[1].darkened(rng.randf_range(.07,.22)))
	thin(st,p-side*.111+Vector3.UP*.006,dir,side,span*.74,.009,palette[1].lightened(.12))

func crack(st: SurfaceTool,p: Vector3,dir: Vector3,side: Vector3,palette: Array,rng: RandomNumberGenerator) -> void:
	var a:=p-dir*.22
	for i in 4:
		var b:=p+dir*(float(i)*.138-.084)+side*rng.randf_range(-.086,.086)
		var d: Vector3=(b-a).normalized()
		thin(st,(a+b)*.5,d,Vector3(-d.z,0,d.x),a.distance_to(b)*.51,.012,palette[0].darkened(.16))
		a=b

func grit(st: SurfaceTool,p: Vector3,dir: Vector3,side: Vector3,palette: Array,rng: RandomNumberGenerator,count: int,bulk := .28) -> void:
	for i in count:
		var q:=p+dir*rng.randf_range(-.59,.59)+side*rng.randf_range(-.28,.28)
		var w:=rng.randf_range(.018,.15)*bulk*2.7
		var color: Color=palette[i%3]
		tri(st,[q-dir*w,q+side*w,q+dir*w+Vector3.UP*w*.35],color.darkened(.21))
		tri(st,[q-dir*w,q+dir*w+Vector3.UP*w*.35,q-side*w],color)

func loose_leaves(st: SurfaceTool,p: Vector3,dir: Vector3,side: Vector3,palette: Array,rng: RandomNumberGenerator,count: int) -> void:
	for i in count:
		var q:=p+dir*rng.randf_range(-.59,.59)+side*rng.randf_range(-.27,.27)+Vector3.UP*.004
		var taper:=rng.randf_range(.026,.070)
		var tilt:=rng.randf_range(-PI,PI)
		var d:=dir.rotated(Vector3.UP,tilt)
		var w:=side.rotated(Vector3.UP,tilt)*taper*.45
		var center:=q+Vector3.UP*.011
		var color: Color=palette[2].lerp(palette[1],rng.randf_range(.02,.48))
		tri(st,[q-d*taper,q-w,center],color.darkened(.15))
		tri(st,[q-w,q+d*taper,center],color)
		tri(st,[q+d*taper,q+w,center],color.lightened(.13))
		tri(st,[q+w,q-d*taper,center],color)

func thin(st: SurfaceTool,p: Vector3,d: Vector3,s: Vector3,l: float,w: float,ink: Color) -> void:
	plate(st,p,d,s,l,w,ink)

func plate(st: SurfaceTool,p: Vector3,d: Vector3,s: Vector3,l: float,w: float,ink: Color,bend := .0) -> void:
	var a:=p-d*l-s*w
	var b:=p-d*l+s*w
	var c:=p+d*l+s*w+Vector3.UP*bend
	var e:=p+d*l-s*w
	tri(st,[a,b,c],ink)
	tri(st,[a,c,e],ink)

func tri(st: SurfaceTool,vertices: Array,ink: Color) -> void:
	for v in vertices:
		st.set_color(ink)
		st.set_normal(Vector3.UP)
		st.add_vertex(v)
