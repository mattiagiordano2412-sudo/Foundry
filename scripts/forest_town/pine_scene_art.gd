extends Node3D
## A small, measurable art benchmark in the existing Pine Lake scene:
## grounded rock forms, separate planes of foliage, and real water landing
## in the same lake. It uses no cutscene or screen-space reference image.
const Falls := preload("res://assets/environment/art_pine/cascade.gdshader")
const ROCK_0 := Color("#625f79")
const ROCK_1 := Color("#8b849a")
const ROCK_2 := Color("#b7a89d")
const ROCK_3 := Color("#d2bca5")
const GRASS_0 := Color("#537b39")
const GRASS_1 := Color("#83a64a")
const GRASS_2 := Color("#b4c767")
const WOOD_0 := Color("#573b36")
const WOOD_1 := Color("#a07556")
var rock_material:StandardMaterial3D
var landscape_material:StandardMaterial3D
var geometry:SurfaceTool
var rock_face_count:=0
static var cached_trees:Dictionary={}

static func install(town:Node3D,small:bool) -> void:
	var work:=new()
	work.name="PineLakeArt"
	town.add_child(work)
	work.compose(town,small)

static func foliage(town:Node3D,key:String,point:Vector3,yaw:float,stretch:Vector3) -> void:
	var kind:=0 if key=="pine_a" else (1 if key=="pine_b" else 2)
	if not cached_trees.has(kind):
		var tool:=new()
		tool.geometry=SurfaceTool.new()
		tool.geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.crown(Vector3.ZERO,5.75,1.67+float(kind)*.13,kind*7)
		tool.geometry.set_material(tool.create_mat())
		cached_trees[kind]=tool.geometry.commit()
		tool.free()
	var mesh:ArrayMesh=cached_trees[kind]
	var safe_bounds:Vector3=town.model_mesh(key).get_aabb().size*stretch
	var bounds:Vector3=mesh.get_aabb().size
	var art_key:="painted_pine_%d" % kind
	town.catalog[art_key]=mesh
	var resized:=Vector3(safe_bounds.x/maxf(bounds.x,.01),safe_bounds.y/maxf(bounds.y,.01),safe_bounds.z/maxf(bounds.z,.01))
	town.batch(art_key,point,yaw,resized)

func create_mat() -> StandardMaterial3D:
	var finish:=StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo=true
	finish.roughness=.91
	finish.cull_mode=BaseMaterial3D.CULL_DISABLED
	return finish

func compose(town:Node3D,small:bool) -> void:
	rock_material=create_mat()
	rock_material.albedo_texture=preload("res://assets/environment/art_pine/pine-cliff.jpg")
	landscape_material=create_mat()
	geometry=SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Chunkier foreground base holds an inclined upper shelf. Every stone
	# has a foot buried below grade, and the tallest tops retreat from water.
	var faces: Array = [
		[Vector3(49.5,-.35,5.1),Vector3(7.7,7.3,5.6),.32,0],
		[Vector3(47.8,-.4,8.0),Vector3(9.1,10.6,6.6),.12,1],
		[Vector3(47.7,-.36,12.25),Vector3(8.35,9.7,7.0),-.27,2],
		[Vector3(49.55,-.42,14.05),Vector3(6.76,6.6,3.8),.19,3],
		[Vector3(50.7,-.40,6.5),Vector3(5.2,5.7,4.7),.20,4],
		[Vector3(51.5,-.45,12.21),Vector3(4.9,6.8,4.55),-.29,5],
		[Vector3(51.4,-.17,8.05),Vector3(5.35,5.4,3.36),-.11,6],
		[Vector3(52.55,-.35,12.90),Vector3(3.43,3.55,3.1),.18,7],
		[Vector3(52.38,-.22,7.08),Vector3(3.75,2.78,2.6),.52,8],
		[Vector3(49.4,-.48,1.10),Vector3(6.8,6.1,3.0),-.15,9],
		[Vector3(43.1,-.38,4.80),Vector3(6.1,5.75,5.2),.48,10],
		[Vector3(42.4,-.42,9.50),Vector3(7.2,7.15,5.2),-.19,11],
		[Vector3(43.9,-.35,13.50),Vector3(6.2,6.1,5.3),.09,12],
	]
	for it in faces:
		rugged_rock(it[0],it[1],it[2],it[3])
	# Small stone shoulders go in front of the large cliffs instead of
	# leaving only a hard wall against the lake. Keep the existing path
	# and the collision footprint clear.
	for row in [
		[Vector3(40.9,-.08,5.75),Vector3(1.09,.38,.84),.29],
		[Vector3(41.8,-.11,6.37),Vector3(1.30,.52,.79),.48],
		[Vector3(42.08,-.13,15.77),Vector3(.91,.42,.71),.37],
		[Vector3(40.94,-.10,16.40),Vector3(1.06,.40,.65),.74],
		[Vector3(43.19,-.10,17.41),Vector3(.99,.50,.53),.14],
		[Vector3(41.14,-.10,20.72),Vector3(.76,.38,.81),.27],
	]:
		rugged_rock(row[0],row[1],row[2],rock_face_count+17)
	flush_geo(rock_material,"Cut stone, warm faces and cold recesses")
	geometry=SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tree in [
		[Vector3(45.75,9.86,7.85),7.4,1.97], [Vector3(48.95,9.99,7.45),5.63,1.55],
		[Vector3(45.92,9.02,12.4),6.55,1.70], [Vector3(49.15,8.85,12.43),5.85,1.65],
		[Vector3(42.75,6.51,9.31),7.4,2.07], [Vector3(43.3,5.09,3.67),7.0,1.82],
		[Vector3(49.32,5.40,2.15),5.01,1.63],
		[Vector3(39.2,-.01,13.2),8.65,2.13], [Vector3(40.9,-.01,18.3),7.88,2.06],
		[Vector3(79.4,-.012,19.65),8.15,2.15], [Vector3(78.7,-.01,8.3),6.40,1.92],
	]:
		crown(tree[0],tree[1],tree[2],rock_face_count)
		rock_face_count+=1
	for i in (27 if small else 43):
		var theta:=i*2.399
		var grow:=Vector3(47.2+cos(theta)*sqrt(i+1)*.29,9.85,8.1+sin(theta)*sqrt(i+1)*.43)
		leaf_bundle(grow,.27+float(i%5)*.069,i+7)
	for i in 12:
		var theta:=i*2.399
		var grow:=Vector3(48.0+cos(theta)*sqrt(i+1)*.34,9.08,12.1+sin(theta)*sqrt(i+1)*.39)
		leaf_bundle(grow,.20+float(i%4)*.078,i+7)
	for i in 12:
		var grow:=Vector3(52.25+float(i%4)*.24,.099,5.7+(i/4)*.66)
		leaf_bundle(grow,.33+float(i%4)*.058,50+i)
	for row in [
		[Vector3(40.3,.019,5.35),1.04],[Vector3(40.0,.019,7.35),1.02],
		[Vector3(40.85,.019,16.5),1.23],[Vector3(42.70,.019,17.75),1.36],
		[Vector3(39.35,.025,19.5),1.12],[Vector3(41.2,.019,22.3),1.05],
	]:
		var origin:Vector3=row[0]
		for i in 5:
			var a:=float(i)*2.399
			var foot:=origin+Vector3(cos(a)*.58*sqrt(float(i)),0.,sin(a)*.39*sqrt(float(i)))
			leaf_bundle(foot,float(row[1])*(.26+float(i%3)*.10),i+31)
	flush_geo(landscape_material,"Layered crowns and ledge planting")
	make_cascade()
	# Keep the deck and paths outside this footprint. No new invisible
	# barrier around the lake: the new physical stone is local to the rock.
	for it in [[Vector3(47.35,3.4,8.3),Vector3(8.25,7.3,8.0)],
			[Vector3(51.05,1.5,10.8),Vector3(3.9,3.4,5.1)]]:
		town.collision_box("Cascade rock foot",it[0],it[1])
	set_meta("pine_scene_faces",faces.size())
	set_meta("cascade_contact",Vector3(55.2,.04,10.35))

func put(a:Vector3,b:Vector3,c:Vector3,tone:Color,uvs:=[]) -> void:
	var normal:Vector3=(c-a).cross(b-a).normalized()
	for i in 3:
		var p:Vector3=[a,b,c][i]
		geometry.set_color(tone)
		geometry.set_normal(normal)
		geometry.set_uv(uvs[i] if not uvs.is_empty() else Vector2(p.x+p.z*.61,p.y+p.z*.27)*.18)
		geometry.add_vertex(p)

func strip(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tone:Color) -> void:
	put(a,b,c,tone)
	put(a,c,d,tone)

func flush_geo(material:Material,title:String) -> void:
	var m:=MeshInstance3D.new()
	m.name=title
	m.mesh=geometry.commit()
	m.material_override=material
	add_child(m)

func rounded_ring(size:Vector3,level:float,skew:float,salt:int) -> PackedVector3Array:
	var ring:=PackedVector3Array()
	for i in 9:
		var angle:=TAU*float(i)/9.
		var irregular:=1.+.118*sin(float(i)*2.71+salt*1.89+level*3.0)
		var x:=cos(angle)*size.x*.5*irregular
		var z:=sin(angle)*size.z*.5*irregular
		ring.append(Vector3(x+skew,level*size.y+.21*cos(angle*2.0+salt*.4),z))
	return ring

func rugged_rock(base:Vector3,size:Vector3,spin:float,salt:int) -> void:
	var shape:=Transform3D(Basis(Vector3.UP,spin),base)
	var bands:Array[PackedVector3Array]=[
		rounded_ring(size*.95,.0,0.,salt),rounded_ring(size,.16,-.02,salt),
		rounded_ring(Vector3(size.x*.91,size.y,size.z*.93),.79,-.26,salt),
		rounded_ring(Vector3(size.x*.76,size.y,size.z*.79),1.0,-.46,salt),
	]
	var stone:Color=[ROCK_0,ROCK_1,ROCK_2,ROCK_3][salt%4]
	for j in 3:
		for i in 9:
			var k:=(i+1)%9
			var precise:=stone.lightened(.025*float(posmod(i*13+salt,6))).darkened(.13 if j==0 else .015)
			strip(shape*bands[j][i],shape*bands[j][k],shape*bands[j+1][k],shape*bands[j+1][i],precise)
	var top:=shape*Vector3(-.48,size.y+.03,0)
	for i in 9:
		var a:=shape*bands[3][i]
		var b:=shape*bands[3][(i+1)%9]
		put(top,a,b,GRASS_0.lerp(GRASS_2,float(posmod(i*3+salt,8))*.108))
	strip(top-Vector3(size.x*.06,0,.52),top+Vector3(.34,0,.59),top+Vector3(.52,.01,.42),top+Vector3(.12,.01,-.63),GRASS_1)

func crown(base:Vector3,height:float,breadth:float,salt:int) -> void:
	var twist:=float(salt)*.83
	for ring in 3:
		for j in 8:
			var a:=TAU*float(j)/8.+twist
			var b:=TAU*float(j+1)/8.+twist
			var r0:=breadth*.124*(1.-ring*.17)
			var r1:=breadth*.124*(.85-ring*.20)
			var h0:=height*float(ring)*.24
			var h1:=height*float(ring+1)*.24
			var drift:=Vector3(.15*h0*cos(twist),0,.10*h0*sin(twist))
			strip(base+drift+Vector3(cos(a)*r0,h0,sin(a)*r0),base+drift+Vector3(cos(b)*r0,h0,sin(b)*r0),
				base+drift+Vector3(cos(b)*r1,h1,sin(b)*r1),base+drift+Vector3(cos(a)*r1,h1,sin(a)*r1),WOOD_0.lerp(WOOD_1,float(j%4)*.21))
	for tier in 5:
		var start:=.23+float(tier)*.135
		var finish:=minf(start+.395,1.0)
		var h0:=start*height
		var h1:=finish*height
		var radius:=breadth*(1.04-float(tier)*.155)
		var offset:=Vector3(.082*h0*cos(twist),0,.072*h0*sin(twist))
		var apex:=base+Vector3(.093*h1*cos(twist+.2),h1,.087*h1*sin(twist+.2))
		var hub:=base+offset+Vector3(0,h0+.08,0)
		for j in 10:
			var a:=TAU*float(j)/10.+twist+tier*.27
			var b:=TAU*float(j+1)/10.+twist+tier*.27
			var ka:=.84+.13*float((j+salt)%3)
			var kb:=.84+.13*float((j+salt+1)%3)
			var one:=base+offset+Vector3(cos(a)*radius*ka,h0+height*.035*cos(a*3.+tier),sin(a)*radius*ka)
			var two:=base+offset+Vector3(cos(b)*radius*kb,h0+height*.035*cos(b*3.+tier),sin(b)*radius*kb)
			var lip:=(one+two)*.5
			lip=hub+(lip-hub)*1.12+Vector3.UP*height*.041
			var green:=GRASS_0.lerp(GRASS_2,.18+tier*.107+float(posmod(j*23+salt,4))*.062)
			put(apex,two,lip,green.lightened(.045))
			put(apex,lip,one,green)
			put(hub,one,lip,green.darkened(.22))
			put(hub,lip,two,green.darkened(.17))

func leaf_bundle(base:Vector3,radius:float,salt:int) -> void:
	var tip:=base+Vector3(.11*radius,radius*.98,-.10*radius)
	for i in 7:
		var a:=TAU*i/7.+salt*.47
		var b:=TAU*(i+1)/7.+salt*.47
		var first:=base+Vector3(cos(a)*radius,.25*radius,sin(a)*radius)
		var last:=base+Vector3(cos(b)*radius,.25*radius,sin(b)*radius)
		put(tip,first,last,GRASS_1.lerp(GRASS_2,float(posmod(i*9+salt,7))*.073))

func water_skin(basin:bool,speed:float) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=Falls
	mat.set_shader_parameter("basin",basin)
	mat.set_shader_parameter("run_speed",speed)
	return mat

func make_cascade() -> void:
	geometry=SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile: Array[Vector3]=[
		Vector3(52.86,6.705,10.18),Vector3(53.48,6.49,10.20),Vector3(53.75,5.25,10.26),
		Vector3(54.18,3.63,10.32),Vector3(54.48,1.54,10.39),Vector3(54.98,.047,10.44),
	]
	for i in range(1,profile.size()):
		var first:=profile[i-1]
		var last:=profile[i]
		var a0:=.85+.075*float(i-1)+.09*sin(float(i)*2.1)
		var a1:=.85+.075*float(i)+.09*sin(float(i+1)*2.1)
		for j in 6:
			var left:=float(j)/6.
			var right:=float(j+1)/6.
			var w0:=float(i-1)/5.
			var w1:=float(i)/5.
			var a:=first+Vector3(sin(j*.60)*.08,0,lerpf(-a0,a0,left))
			var b:=first+Vector3(sin((j+1)*.60)*.08,0,lerpf(-a0,a0,right))
			var c:=last+Vector3(sin((j+1)*.60)*.11,0,lerpf(-a1,a1,right))
			var d:=last+Vector3(sin(j*.60)*.11,0,lerpf(-a1,a1,left))
			put(a,b,c,Color("#91e2e8"),[Vector2(left,w0),Vector2(right,w0),Vector2(right,w1)])
			put(a,c,d,Color("#91e2e8"),[Vector2(left,w0),Vector2(right,w1),Vector2(left,w1)])
	flush_geo(water_skin(false,1.15),"Pine Falls water curtain")
	geometry=SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a:=Vector3(54.20,.041,8.72)
	var b:=Vector3(57.9,.041,8.72)
	var c:=Vector3(57.9,.041,12.20)
	var d:=Vector3(54.20,.041,12.20)
	put(a,b,c,Color("#b7ece5"),[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE])
	put(a,c,d,Color("#b7ece5"),[Vector2.ZERO,Vector2.ONE,Vector2.DOWN])
	flush_geo(water_skin(true,1.0),"Cascade foam at the embouchure")
	geometry=SurfaceTool.new()
	geometry.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var theta:=i*2.399
		var r:=.45+.53*float(i%3)/2.
		var foot:=Vector3(55.16+cos(theta)*r*.58,.052,10.40+sin(theta)*r)
		var height_value:=.08+.045*float(i%5)
		var w:=.20+.045*float((i+2)%5)
		for j in 8:
			var u:=float(j)*TAU/8.
			var v:=float(j+1)*TAU/8.
			put(foot+Vector3.UP*height_value,foot+Vector3(cos(u)*w,.02,sin(u)*w),foot+Vector3(cos(v)*w,.02,sin(v)*w),
				Color("#c7e9e9").lerp(Color("#eef8ec"),float(j%4)*.20))
	var mist:=create_mat()
	mist.emission_enabled=true
	mist.emission=Color("#b2e0e1")
	mist.emission_energy_multiplier=.23
	flush_geo(mist,"Small sculpted foam on the lake surface")
