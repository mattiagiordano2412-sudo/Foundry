extends "res://scripts/graphics/district_atelier.gd"
## A public square with a continuous pedestrian spine, three quiet side
## bays, and paving that relates to the fountain rather than random decals.

const CENTRE := Vector2(-1180,-326)
const INK := Color("#405f69")
const CHALK := Color("#bcb7a3")
const SAND := Color("#ab9780")
var region: Node3D
var furnishings := PackedVector2Array()

static func attach(to: Node3D,mobile: bool) -> void:
	var work := new()
	to.add_child(work)
	work.region=to
	work.begin("CivicSquareFinish",mobile)
	work.layout_square()
	work.finish()

func h(p: Vector2, lift: float) -> Vector3:
	return region.at(p)+Vector3.UP*lift

func layout_square() -> void:
	var tessellation := SurfaceTool.new()
	tessellation.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Scale from the actual basin and stop short of the benches. Every stone
	# rides just above the existing slab and has no collision.
	for ring in 3:
		var r := 4.12+ring*.91
		for i in 64:
			var a := TAU*float(i)/64.0
			var b := TAU*float(i+1)/64.0
			var wa := Vector2.from_angle(a)
			var wb := Vector2.from_angle(b)
			var w := .19 if ring!=1 else .38
			var tone := INK if ring==0 else SAND if ring==1 else CHALK
			if ring==1 and i%8<3:
				tone=INK.lightened(.11)
			var points := [
				CENTRE+wa*r,CENTRE+wb*r,CENTRE+wb*(r+w),
				CENTRE+wa*r,CENTRE+wb*(r+w),CENTRE+wa*(r+w),
			]
			for q: Vector2 in points:
				tessellation.set_color(tone.darkened(float(i%4)*.03))
				tessellation.set_normal(Vector3.UP)
				tessellation.add_vertex(h(q,.151))
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo=true
	stone.vertex_color_is_srgb=true
	stone.cull_mode=BaseMaterial3D.CULL_DISABLED
	stone.roughness=.91
	var inlay:=MeshInstance3D.new()
	inlay.name="Fountain stone compass"
	inlay.mesh=tessellation.commit()
	inlay.material_override=stone
	inlay.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inlay,true)
	# Long paired lines help lead from the north edge to the fountain.
	for start in [-348.0,-311.0]:
		var north: bool=float(start)<-326.0
		var distance:=15 if north else 8
		for step in distance:
			var z:=float(start)+float(step)*(1.02 if north else -1.02)
			for offset in [-1.52,1.52]:
				var p:=h(Vector2(CENTRE.x+float(offset),z),.149)
				plate("Compass approach",p,Vector2(.115,.96),CHALK if step%5==0 else SAND)
	# The middle stays open, and the bench fronts face existing clear paths.
	talk_bay(Vector2(-1194,-341),.18,false)
	talk_bay(Vector2(-1170,-339),-.28,true)
	talk_bay(Vector2(-1193,-319),PI-.15,false)
	authored["Civic square side bays"]=furnishings.size()
	set_meta(&"civic_side_bays",furnishings)

func talk_bay(p: Vector2,yaw: float,notice: bool) -> void:
	var t:=Transform3D(Basis(Vector3.UP,yaw),h(p,.126))
	for i in 6:
		for j in 3:
			var local:=Vector3(-2.10+.82*i,.012,-.74+.74*j)
			plate("Public alcove",t*local,Vector2(.79,.71),CHALK.lerp(SAND,float((i+j)%3)*.26),yaw)
	var seat := t*Vector3(0,0,-.52)
	prop("street_seat",seat,Vector3(2.40,.91,.62),yaw,true,80.0)
	solid(seat+Vector3.UP*.29,Vector3(2.32,.56,.58),yaw)
	furnishings.append(p)
	for x in [-2.46,2.46]:
		var foot := t*Vector3(x,.0,-.62)
		box(foot+Vector3.UP*.26,Vector3(.80,.52,.76),INK,yaw)
		box(foot+Vector3.UP*.527,Vector3(.67,.05,.64),CHALK,yaw,false)
		prop("flowering_low",foot+Vector3.UP*.55,Vector3(.63,.39,.59),yaw+.52)
		solid(foot+Vector3.UP*.26,Vector3(.78,.52,.74),yaw)
	if notice:
		var anchor:=t*Vector3(0,0,-1.62)
		for x in [-1.05,1.05]:
			box(anchor+t.basis*Vector3(x,1.06,0),Vector3(.11,2.10,.14),DARK,yaw)
			solid(anchor+t.basis*Vector3(x,1.06,0),Vector3(.11,2.10,.14),yaw)
		box(anchor+Vector3.UP*1.52,Vector3(2.16,.94,.18),INK,yaw)
		box(anchor+Vector3.UP*2.02,Vector3(2.28,.092,.29),CHALK,yaw)
		label("PIAZZA DELLE MAREE",anchor+t.basis*Vector3(0,1.69,.105),.139,yaw,WHITE)
		label("UFFICI  /  MERCATO",anchor+t.basis*Vector3(0,1.38,.105),.119,yaw,WHITE)
