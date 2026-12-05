extends "res://scripts/island/marina_art_edge.gd"
## Bound runs at the actual junction, not a second set of loose path plates.
const CONCRETE := preload("res://assets/environment/art_marina/court-stone.jpg")
const STREET_SWATCHES := preload("res://assets/environment/detail/street_tiles61.png")
const AUTHOR_TILES := preload("res://assets/island_author_tiles.gdshader")
const TERRACE := [
	Vector2(1343.7,1171.8),Vector2(1348.0,1167.65),Vector2(1354.5,1165.25),
	Vector2(1368.7,1164.2),Vector2(1377.5,1165.8),Vector2(1384.7,1169.9),
	Vector2(1388.8,1174.1),Vector2(1381.3,1179.15),Vector2(1370.9,1183.55),
	Vector2(1355.9,1186.35),Vector2(1345.1,1183.3),Vector2(1341.3,1178.15)]
const MATERIAL_STONE := Color("#bcb7a5")

static func attach(region:Node3D,mobile:bool)->void:
	var v:=new()
	v.land=region
	region.add_child(v)
	v.begin("AuditGroundFix",mobile)
	v.setup_mats()
	v.patch(PackedVector2Array(TERRACE),"Terrazza delle Barche raccordo monolitico","terrace_bridge",.229,MATERIAL_STONE)
	v.patch(PackedVector2Array([
		Vector2(113.6,353.59),Vector2(133.9,353.82),Vector2(134.5,364.0),
		Vector2(133.35,385.65),Vector2(116.05,385.97),Vector2(114.1,375.6),
		Vector2(114.12,362.55),Vector2(112.6,356.3)]),
		"Valle cemento continuo tra facciata e marciapiede","valley_apron",.137,Color("#c5bba8"))
	v.patch(v.box_outline(Vector2(845.465,166.465),Vector2(18.9,19.5),-1.811118),
		"Est basamento pedonale su quattro lati","east_apron",.116,Color("#b8b2a1"))

	v.finish()

func box_outline(center:Vector2,size:Vector2,yaw:float)->PackedVector2Array:
	var pts:=PackedVector2Array()
	for q in [Vector2(-1.,-1.),Vector2(1.,-1.),Vector2.ONE,Vector2(-1.,1.)]:
		pts.append(center+(q*size*.5).rotated(-yaw))
	return pts

func grade(q:Vector2,lift:float)->Vector3:
	var t:Vector3=land.at(q)
	return t+Vector3.UP*lift

func patch(outline:PackedVector2Array,title:String,tag:String,lift:float,tone:Color)->void:
	var a:=Rect2(outline[0],Vector2.ZERO)
	for v in outline:a=a.expand(v)
	var st:=batch_stream()
	var samples:=PackedVector3Array()
	var step:=1.52
	for iz in range(floori(a.position.y/step),ceili(a.end.y/step)):
		for ix in range(floori(a.position.x/step),ceili(a.end.x/step)):
			var q:=Vector2(ix,iz)*step
			var square:=PackedVector2Array([q,q+Vector2(step,0.),q+Vector2.ONE*step,q+Vector2(0.,step)])
			for part:PackedVector2Array in Geometry2D.intersect_polygons(outline,square):
				var mid:=Vector2.ZERO
				var legal:=true
				for p in part:
					mid+=p/float(part.size())
					if land.is_road_lane(p,.055) or land.ground(p)<-.28:legal=false
				if not legal or land.is_road_lane(mid,.09):continue
				var indices:=Geometry2D.triangulate_polygon(part)
				var tint:=tone.lerp(Color("#aaa496"),float(posmod(ix*9+iz*19,7))*.042)
				if tag=="terrace_bridge":
					# One walkable plane. Warm pavers indicate the through route
					# and blue-gray stone identifies the civic terrace on both sides.
					var distance:=absf(mid.y-(1176.65+.080*(mid.x-1360.)))
					if distance>4.1:
						tint=Color("#abb3af").lerp(tint,.17)
					elif distance>3.1:
						tint=Color("#928f80").lerp(tint,.25)
					else:
						tint=Color("#cbc1aa").lerp(tint,.30)
				for k in range(0,indices.size(),3):
					var aa:=grade(part[indices[k]],lift)
					var bb:=grade(part[indices[k+1]],lift)
					var cc:=grade(part[indices[k+2]],lift)
					if (cc-aa).cross(bb-aa).y<0.:
						var temp:=bb
						bb=cc
						cc=temp
					var norm:Vector3=(cc-aa).cross(bb-aa).normalized()
					for p in [aa,bb,cc]:
						st.set_normal(norm)
						st.set_color(tint)
						st.set_uv(Vector2(p.x,p.z)*.46)
						st.add_vertex(p)
				if not indices.is_empty():samples.append(grade(mid,lift))
	if not samples.is_empty():
		var slab:=ShaderMaterial.new()
		slab.shader=AUTHOR_TILES
		slab.set_shader_parameter("finish_detail",CONCRETE)
		slab.set_shader_parameter("finish_atlas",STREET_SWATCHES)
		slab.set_shader_parameter("finish_library",FINISH_LIBRARY)
		slab.set_shader_parameter("surface_language",0 if tag=="terrace_bridge" else (1 if tag=="valley_apron" else 2))
		slab.set_shader_parameter("slab_pitch",Vector2(1.13,.77) if tag=="terrace_bridge" else Vector2(.88,.68))
		node_mesh(st,title,slab,true)
		set_meta(tag,samples)
