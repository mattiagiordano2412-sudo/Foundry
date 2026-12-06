extends "res://scripts/island/marina_art_edge.gd"
## District margin, not scenery behind a fence. The playable section joins
## the existing ball court to ordinary homes, yards, then the regional verge.
const SPINE := [
	Vector2(-19.16,-36.4),Vector2(-22.2,-36.7),Vector2(-24.0,-35.28),
	Vector2(-29.1,-35.30),Vector2(-36.0,-35.9),Vector2(-47.5,-38.7),
	Vector2(-60.0,-42.9),Vector2(-75.7,-47.6),Vector2(-89.8,-52.7),
	Vector2(-106.3,-56.1),Vector2(-123.0,-61.2),Vector2(-143.0,-65.7),
	Vector2(-158.4,-68.1)]
const WALK_Y := [.045,.048,.062,.071,.104,.128,.16,.22,.21,.172,.12,.064,.03]
const HOUSES := [
	[Vector2(-36,-24.4),Vector2(12.,9.2),2.96,2,0,Color("#d1a878")],
	[Vector2(-53,-27.),Vector2(13.8,10.8),3.08,2,1,Color("#c79782")],
	[Vector2(-41.5,-50.0),Vector2(13.9,10.9),-.11,3,2,Color("#aeac87")],
	[Vector2(-57.4,-56.8),Vector2(12.6,9.5),-.18,2,3,Color("#c3b698")],
	[Vector2(-69.2,-32.8),Vector2(13.3,9.75),3.06,2,3,Color("#c29774")],
	[Vector2(-84,-36.9),Vector2(12.0,10.2),2.88,2,1,Color("#b09d8c")],
	[Vector2(-77.5,-65.25),Vector2(14.,10.4),-.14,2,0,Color("#bfc3aa")],
	[Vector2(-95,-70.2),Vector2(14.2,9.7),-.29,2,2,Color("#c48f7c")],
	[Vector2(-103.5,-41.8),Vector2(11.9,8.35),2.96,1,3,Color("#c3b68e")],
	[Vector2(-116.0,-76.1),Vector2(10.9,8.8),-.20,1,0,Color("#b2ad87")],
	[Vector2(-123.9,-46.8),Vector2(12.1,9.3),2.96,2,1,Color("#bc9a86")],
	[Vector2(-137.8,-53.6),Vector2(12.2,9.6),2.92,2,3,Color("#aeb6a1")],
	[Vector2(-138.5,-81.1),Vector2(14.1,9.2),-.17,3,2,Color("#bb9b83")],
	[Vector2(-153.0,-54.4),Vector2(10.4,8.7),2.92,1,0,Color("#caba97")]
]
const SEAM_PAVER := preload("res://assets/environment/art_marina/court-stone.jpg")
const S_CALM := Color("#d2bca0")
const S_TEA := Color("#547475")
const S_MOSS := Color("#8f9b68")
const S_COAL := Color("#5d6464")
const S_CLAY := Color("#a87e6b")
var host:Node3D
var ribbon:PackedVector3Array
var facade_landings:=0

static func attach(district:Node3D,region:Node3D,mobile:bool) -> void:
	var work:=new()
	work.host=district
	work.land=region
	district.add_child(work)
	work.begin("RaccordoOvestHood",mobile)
	work.setup_mats()
	work.build_seam(mobile)

func road_direction(a:Vector3,b:Vector3) -> Vector3:
	var d:=Vector2(b.x-a.x,b.z-a.z).normalized()
	return Vector3(-d.y,0,d.x)

func ground_local(q:Vector2,lift:=0.) -> Vector3:
	var world:=host.to_global(Vector3(q.x,0,q.y))
	var y:float=land.ground(Vector2(world.x,world.z))
	return host.to_local(Vector3(world.x,y+lift,world.z))

func patch(stream:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color,scale_value:=.34) -> void:
	put_quad(stream,a,b,c,d,Vector2(a.x,a.z)*scale_value,Vector2(b.x,b.z)*scale_value,
		Vector2(c.x,c.z)*scale_value,Vector2(d.x,d.z)*scale_value,tint)

func build_seam(mobile:bool) -> void:
	remove_west_barrier()
	lay_spine()
	var house_nodes:Array[Dictionary]=[]
	var approaches:Array[PackedVector3Array]=[]
	var slab_checks:Array[PackedVector3Array]=[]
	for i in HOUSES.size():
		var h:Array=HOUSES[i]
		var at:=ground_local(h[0],.07)
		var construction:=new()
		add_child(construction)
		construction.position=at
		construction.host=host
		construction.land=land
		construction.begin("CorteResidenziale_%02d" % i,mobile)
		construction.setup_mats()
		construction.glazing=construction.batch_stream()
		construction.house_shape(h[1],h[2],h[3],h[4],h[5],i)
		facade_landings+=construction.facade_landings
		construction.node_mesh(construction.glazing,"West edge windows and painted doors",construction.glass_mat)
		for key in construction.surface_batches:
			var s:Dictionary=construction.surface_batches[key]
			construction.node_mesh(s.stream,s.label,s.material)
		construction.finish()
		var frame:=Basis(Vector3.UP,float(h[2]))
		var door:=at+frame*Vector3(0,0,float(h[1].y)*.50+1.16)
		door=ground_local(Vector2(door.x,door.z),.075)
		var aim:=nearest_on_spine(door)
		var entry:=lay_yard_access(aim,door,i)
		slab_checks.append(concrete_collar(h[0],h[1],h[2],i))
		yard_front(aim,door,i)
		approaches.append(entry)
		house_nodes.append({"center":h[0],"rooms":h[3],"type":h[4],"threshold":door,"distance":aim.distance_to(door)})
		var world:=host.to_global(door)
		land.record("Corte del Campo %02d" % (i+1),&"edificio",world)
	lay_landscape(mobile)
	garden_meeting()
	land.record("RACCORDO DEL CAMPO",&"struttura",host.to_global(ribbon[15]))
	set_meta("spine",ribbon)
	set_meta("houses",house_nodes)
	set_meta("approaches",approaches)
	set_meta("concrete_collars",slab_checks)
	set_meta("lived_in_fronts_62",facade_landings)
	finish()

func remove_west_barrier() -> void:
	var count:=0
	var old:=host.get_node("Street")
	for n:Node in old.find_children("*","CollisionShape3D",true,false):
		var part:=n as CollisionShape3D
		if not part.shape is ConcavePolygonShape3D:continue
		var frame:=host.global_transform.affine_inverse()*part.global_transform
		var previous:PackedVector3Array=part.shape.get_faces()
		var kept:=PackedVector3Array()
		for i in range(0,previous.size(),3):
			var a:=frame*previous[i]
			var b:=frame*previous[i+1]
			var c:=frame*previous[i+2]
			var left_wall:=minf(a.x,minf(b.x,c.x))> -26.20 and maxf(a.x,maxf(b.x,c.x))< -25.42
			var z_range:=maxf(a.z,maxf(b.z,c.z))-minf(a.z,minf(b.z,c.z))
			var cap:=z_range<.025 and (absf(a.z+.4)<.07 or absf(a.z+116.4)<.09)
			if left_wall and (z_range>100. or cap):
				count+=1
				continue
			kept.append_array(previous.slice(i,i+3))
		if kept.size()!=previous.size():
			if kept.size()<3:
				part.disabled=true
			else:
				var mesh_shape:=ConcavePolygonShape3D.new()
				mesh_shape.backface_collision=part.shape.backface_collision
				mesh_shape.set_faces(kept)
				part.shape=mesh_shape
	if count>0:
		# The original long collider covered this already visible opening.
		# Preserve its other portions rather than turning off the district edge.
		for span:Vector2 in [Vector2(-116.4,-36.85),Vector2(-33.24,-.40)]:
			solid(Vector3(-25.8,2.30,(span.x+span.y)*.5),Vector3(.60,4.6,span.y-span.x))
	set_meta("opened_west_faces",count)
	for z in [-36.54,-33.95]:
		box(Vector3(-26.66,1.12,z),Vector3(.51,2.22,.55),S_CALM)
		box(Vector3(-26.66,2.27,z),Vector3(.64,.20,.67),S_CLAY)
		solid(Vector3(-26.66,1.10,z),Vector3(.50,2.20,.52))
	box(Vector3(-26.66,2.67,-35.22),Vector3(.56,.23,3.47),S_TEA)
	label("CORTI / SENTIERO",Vector3(-26.36,2.68,-35.22),.19,PI*.5)

func lay_spine() -> void:
	var stone:=batch_stream()
	var edging:=batch_stream()
	var nodes:=PackedVector3Array()
	var edges:Array[Vector3]=[]
	for i in SPINE.size():
		nodes.append(ground_local(SPINE[i],WALK_Y[i]))
	for i in nodes.size():
		var n:=road_direction(nodes[maxi(0,i-1)],nodes[mini(nodes.size()-1,i+1)])
		var w:=1.26 if i<=3 else (2.12 if i<9 else (1.66 if i<11 else 1.24))
		edges.append(n*w)
	for i in range(1,nodes.size()):
		var first:=nodes[i-1]
		var last:=nodes[i]
		var count:=maxi(1,ceili(first.distance_to(last)/.67))
		for j in count:
			var a:=float(j)/float(count)
			var b:=float(j+1)/float(count)
			var p:=first.lerp(last,a)
			var q:=first.lerp(last,b)
			var e0:=edges[i-1].lerp(edges[i],a)
			var e1:=edges[i-1].lerp(edges[i],b)
			ribbon.append(p)
			for k in 6:
				var ra:=2.*(float(k)/6.-.5)
				var rb:=2.*(float(k+1)/6.-.5)
				var tone:=S_CALM.lightened(float(posmod(j*23+k*11+i,7))*.038)
				if i>=9: tone=tone.lerp(Color("#ab9d79"),clampf(float(i-8)*.21,0.,.86))
				if k in [0,5]:tone=tone.lerp(S_CLAY,.53 if i<10 else .30)
				var c:=rim_point(p,e0,ra)
				var d:=rim_point(q,e1,ra)
				var e:=rim_point(q,e1,rb)
				var f:=rim_point(p,e0,rb)
				patch(stone,c,d,e,f,tone)
			if i in [4,5,6,7,8,9]:
				var c:=rim_point(p,e0,-1.)
				var d:=rim_point(q,e1,-1.)
				patch(edging,c,d,d-Vector3.UP*.12,c-Vector3.UP*.12,S_CLAY)
	ribbon.append(nodes[-1])
	node_mesh(stone,"Continuous paving across the residential transition",finish_material(SEAM_PAVER,Color("#e3dace")),true)
	node_mesh(edging,"Bonded stone verge of the wider lane",masonry)

func rim_point(mid:Vector3,edge:Vector3,t:float) -> Vector3:
	var point:=mid+edge*t
	var foot:=ground_local(Vector2(point.x,point.z),.028)
	point.y=lerpf(mid.y,foot.y,absf(t)*absf(t))
	return point

func nearest_on_spine(q:Vector3) -> Vector3:
	var best:=INF
	var found:=ribbon[0]
	for p in ribbon:
		var under:=Vector2(q.x-p.x,q.z-p.z)
		if under.length_squared()<best:
			best=under.length_squared()
			found=p
	return found

func lay_yard_access(a:Vector3,b:Vector3,index:int) -> PackedVector3Array:
	var stone:=batch_stream()
	var count:=maxi(4,ceili(a.distance_to(b)/.63))
	var lateral:=road_direction(a,b)
	var former:=a
	for i in range(1,count+1):
		var p:=a.lerp(b,float(i)/float(count))
		var hand:=lateral*lerpf(2.18,2.77,float(i)/float(count))
		var old:=lateral*lerpf(2.18,2.77,float(i-1)/float(count))
		for k in 4:
			var lo:=float(k)/4.*2.-1.
			var hi:=float(k+1)/4.*2.-1.
			patch(stone,former+old*lo,p+hand*lo,p+hand*hi,former+old*hi,
				Color("#c7c1b6") if k in [1,2] else Color("#aea9a0"))
		former=p
	node_mesh(stone,"Direct threshold link %02d" % index,finish_material(SEAM_PAVER,Color("#f0ece4")))
	return PackedVector3Array([a,a.lerp(b,.55),b])

func concrete_collar(q:Vector2,dim:Vector2,yaw:float,index:int) -> PackedVector3Array:
	# The inner ring extends inside the wall line. Both bands share the
	# same corners, leaving no grass wedges at the side or rear facade.
	var stone:=batch_stream()
	var border:=batch_stream()
	var probes:=PackedVector3Array()
	var facade:=dim*.5-Vector2(.065,.065)
	var extent:=facade+Vector2(2.48,2.62)
	var pi:=[Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]
	var tint:=Color("#cdc8bf")
	var lip:=Color("#b7ad9c")
	for i in 4:
		var j:=posmod(i+1,4)
		var a:Vector2=q+(pi[i]*facade).rotated(-yaw)
		var b:Vector2=q+(pi[j]*facade).rotated(-yaw)
		var c:Vector2=q+(pi[j]*extent).rotated(-yaw)
		var d:Vector2=q+(pi[i]*extent).rotated(-yaw)
		var strips:=ceili(a.distance_to(b)/1.58)
		for k in strips:
			var u:=float(k)/float(strips)
			var v:=float(k+1)/float(strips)
			var a0:=a.lerp(b,u)
			var b0:=a.lerp(b,v)
			var c0:=d.lerp(c,v)
			var d0:=d.lerp(c,u)
			var p0:=ground_local(a0,.057+float(index%3)*.0007)
			var p1:=ground_local(b0,.057+float(index%3)*.0007)
			var p2:=ground_local(c0,.047+float(index%3)*.0007)
			var p3:=ground_local(d0,.047+float(index%3)*.0007)
			var inset0:=p0.lerp(p1,.972)
			var inset1:=p3.lerp(p2,.972)
			# Face the top toward the sky. The grout is a second strip in
			# this same mesh, not a nearly coplanar overlay on the concrete.
			patch(stone,inset0,p0,p3,inset1,tint.darkened(float(posmod(k*7+i*19+index,5))*.019))
			patch(stone,p1,inset0,inset1,p2,lip.darkened(.11))
			patch(border,p3,p2,p2-Vector3.UP*.074,p3-Vector3.UP*.074,lip)
		var midpoint:=a.lerp(b,.50).lerp(d.lerp(c,.50),.50)
		probes.append(ground_local(midpoint,.056))
	node_mesh(stone,"Concrete apron on all four sides of block %02d" % index,
		finish_material(SEAM_PAVER,Color("#f2eee9")))
	node_mesh(border,"Downturned edging to planted ground",masonry)
	return probes

func yard_front(a:Vector3,b:Vector3,index:int) -> void:
	var direction:=Vector3(b.x-a.x,0,b.z-a.z).normalized()
	var sideways:=Vector3(-direction.z,0,direction.x)
	var yard:=batch_stream()
	var near:=b-direction*clampf(a.distance_to(b)*.54,2.7,4.2)
	var deep:=b-direction*.49
	var section_y:=maxf(b.y,.059)
	near.y=section_y
	deep.y=section_y
	for k in 6:
		var low:=(float(k)/6.-.5)*5.1
		var high:=(float(k+1)/6.-.5)*5.1
		var tone:=S_CALM.lerp(S_CLAY,.37 if k in [0,5] else .12+float(posmod(k*23+index,5))*.069)
		patch(yard,near+sideways*low,deep+sideways*low,deep+sideways*high,near+sideways*high,tone)
	node_mesh(yard,"Paved forecourt wrapping the threshold",finish_material(SEAM_PAVER,Color("#deceb0")))
	var facing:=atan2(direction.x,direction.z)
	for side in [-1,1]:
		var place:=near.lerp(deep,.47)+sideways*float(side)*2.59
		var foot:=ground_local(Vector2(place.x,place.z))
		var tall:=.62 if index%3==0 else .44
		box(foot+Vector3.UP*tall*.50,Vector3(.34,tall,near.distance_to(deep)*.82),S_CLAY,facing)
		solid(foot+Vector3.UP*tall*.50,Vector3(.33,tall,near.distance_to(deep)*.80),facing)
		box(foot+Vector3.UP*(tall+.035),Vector3(.46,.13,near.distance_to(deep)*.85),S_CALM,facing)
		if side==1:
			var seat:=foot+sideways*.55
			prop("flowering_low",seat+Vector3.UP*.15,Vector3(.79,.76,1.35),facing)

func garden_meeting() -> void:
	var root:=ground_local(Vector2(-105.4,-61.7),.12)
	var out:=batch_stream()
	var y:=root.y+.16
	var corners:=[Vector3(root.x-3.52,y,root.z-2.4),Vector3(root.x+3.45,y,root.z-2.4),
			Vector3(root.x+3.45,y,root.z+2.25),Vector3(root.x-3.52,y,root.z+2.25)]
	patch(out,corners[3],corners[2],corners[1],corners[0],S_CALM)
	var side_floor:=ground_local(Vector2(root.x,root.z+3.68),.043)
	patch(out,corners[3],corners[2],Vector3(root.x+3.45,side_floor.y,side_floor.z),
			Vector3(root.x-3.52,side_floor.y,side_floor.z),S_CALM.darkened(.07))
	node_mesh(out,"The small garden landing and its ramp",finish_material(SEAM_PAVER,Color("#eadcc1")),true)
	for step in [-1,1]:
		var p:=Vector3(root.x+float(step)*2.57,y,root.z-1.42)
		box(p+Vector3.UP*1.27,Vector3(.19,2.55,.18),S_TEA)
		solid(p+Vector3.UP*1.27,Vector3(.19,2.55,.18))
	box(Vector3(root.x,y+2.56,root.z-1.36),Vector3(5.35,.20,.27),S_TEA)
	for j in 12:
		box(Vector3(root.x+(float(j)-5.5)*.49,y+2.60,root.z-1.2),Vector3(.19,.157,2.23),S_CLAY)
	var seat:=Vector3(root.x,y,root.z-1.31)
	box(seat+Vector3.UP*.41,Vector3(3.21,.13,.66),S_CLAY)
	solid(seat+Vector3.UP*.28,Vector3(3.21,.55,.66))

func house_shape(dim:Vector2,yaw:float,floors:int,kind:int,tint:Color,index:int) -> void:
	var frame:=Transform3D(Basis(Vector3.UP,yaw),Vector3.ZERO)
	var height:=3.28+float(floors-1)*2.65
	var upper:=dim*Vector2(.94,.91)
	solid(Vector3(0,height*.5,0),Vector3(dim.x,height,dim.y),yaw)
	for side in 4:
		var angle:=yaw+PI*.5*float(side)
		var b:=Basis(Vector3.UP,angle)
		var w:=dim.x if side%2==0 else dim.y
		var d:=dim.y if side%2==0 else dim.x
		var f:=Transform3D(b,b*Vector3(0,0,d*.5))
		skin(f*Vector3(0,height*.50,0.),Vector2(w,height),false,angle,masonry,"Plaster and reused masonry",
			tint,Vector2(w/4.2,height/4.4))
		box(f*Vector3(0,.27,.078),Vector3(w+.20,.49,.21),S_CLAY,angle)
		for floor_index in floors:
			var yy:=1.53+float(floor_index)*2.64
			var count:=maxi(2,roundi(w/3.05))
			var pitch:=w/float(count)
			for j in count:
				var pos:=((float(j)+.5)/float(count)-.5)*w
				if side==0 and floor_index==0 and j==count/2:continue
				fit_window(f,pos,yy,Vector2(pitch*.53,1.31 if kind!=2 else 1.50),angle,false)
				if kind==1:
					for k in [-1,1]:
						box(f*Vector3(pos+float(k)*pitch*.31,yy,.13),Vector3(.24,1.39,.14),S_TEA,angle)
				if kind==2 and floor_index==1 and side==0 and j%2==0:
					box(f*Vector3(pos,yy-.86,.49),Vector3(pitch*.70,.181,1.01),S_CALM,angle,true)
					box(f*Vector3(pos,yy-.49,.951),Vector3(pitch*.62,.082,.08),S_COAL,angle)
					for k in 4:
						box(f*Vector3(pos+(float(k)-1.5)*pitch*.145,yy-.657,.949),Vector3(.048,.33,.06),S_COAL,angle)
		if side==0:
			var accent:=S_TEA if index%2==0 else S_CLAY
			pane(f*Vector3(0,1.25,.25),Vector2(1.70,2.19),angle)
			box(f*Vector3(0,2.64,.52),Vector3(3.43,.20,1.31),accent,angle)
			for s in [-1,1]:
				box(f*Vector3(float(s)*1.58,1.29,.879),Vector3(.12,2.57,.14),accent,angle)
				solid(f*Vector3(float(s)*1.58,1.28,.881),Vector3(.12,2.56,.14),angle)
			box(f*Vector3(0,.058,.69),Vector3(3.43,.13,1.36),S_CALM,angle)
		if side in [0,1,3]:
			repair_front62(f,w,height,side,kind,index,tint)
		box(f*Vector3(0,height-.15,.106),Vector3(w+.21,.21,.30),S_CALM,angle)
	if kind in [0,1]:
		var steps:=.18 if kind==0 else .30
		var amount:=sin(steps)*upper.y*.54
		for s in [-1,1]:
			var k:=float(s)
			var basis:=frame.basis*Basis(Vector3.RIGHT,steps*k)
			make_cell("Tiled roofscape",bevel,frame*Vector3(0,height+.07+amount*.5,k*dim.y*.257),
				basis.scaled_local(Vector3(dim.x+.44,.205,dim.y*.55)),terra_mat,true,257,Color.WHITE)
		var ends:=batch_stream()
		for s in [-1.,1.]:
			var a:=frame*Vector3(s*dim.x*.5,height-.035,-dim.y*.50)
			var b:=frame*Vector3(s*dim.x*.5,height-.035,dim.y*.50)
			var c:=frame*Vector3(s*dim.x*.5,height+amount+.08,0.)
			patch(ends,a,b,c,c,tint)
		node_mesh(ends,"Closed gable surfaces",masonry)
	else:
		box(Vector3(0,height+.07,0),Vector3(dim.x+.31,.27,dim.y+.38),S_COAL,yaw,true,245.)
		var p:=frame*Vector3(0,height+.61,-.94)
		box(p,Vector3(upper.x*.64,.91,upper.y*.57),tint.darkened(.13),yaw,true,249.)
		box(p+Vector3.UP*.44,Vector3(upper.x*.66,.17,upper.y*.60),S_CALM,yaw,true,249.)

# Hand-built, flush fittings on full faces, not a random prop scatter.
# Outward depth stays within the existing collar, and the walk into each
# house uses the exact previous clearance. No visual louvers cut windows.
func repair_front62(f:Transform3D,w:float,height:float,side:int,kind:int,index:int,tint:Color)->void:
	var angle:=f.basis.get_euler().y
	var darker:=tint.darkened(.22)
	var accent:Color=[Color("#556e63"),Color("#7b5660"),Color("#376b70"),Color("#7c6350")][kind]
	var iron:=Color("#4d524f")
	var clay:=Color("#a36d53")
	var band_height:=.625+float(kind%2)*.10
	box(f*Vector3(.0,band_height,.123),Vector3(w*.974,.10,.170),darker,angle,false)
	if side!=0:
		# Pipe and junction boxes on the return, not beside every doorway.
		var sign_value:=1.0 if (side+index)%2==0 else -1.0
		var p:=w*.474*sign_value
		var q:=w*.29*sign_value
		var level:=minf(height-.58,3.04+float(index%3)*.131)
		rail(f*Vector3(p,.30,.248),f*Vector3(p,level,.248),.105,iron)
		rail(f*Vector3(p,.30,.248),f*Vector3(p,.10,.40),.095,iron)
		rail(f*Vector3(p,level,.248),f*Vector3(q,level,.248),.081,iron)
		for y in [.70,1.66,level-.15]:
			box(f*Vector3(p,y,.164),Vector3(.21,.068,.236),iron.lightened(.20),angle,false)
		box(f*Vector3(q,level-.23,.139),Vector3(.42,.60,.24),accent,angle)
		for i in 4:
			box(f*Vector3(q,level-.31+float(i)*.089,.271),Vector3(.29,.027,.039),iron,angle,false)
		var repair:=w*(-.33 if sign_value>0 else .32)
		for brick_i in range(3+(index%3)):
			var shift:=float(posmod(brick_i*11+index,5))*.185
			box(f*Vector3(repair+shift,.26+float(brick_i)*.168,.067),
				Vector3(.26+float(brick_i%2)*.12,.112,.12),clay.lerp(darker,float(brick_i%3)*.19),angle,false)
		return
	# Different lower-front construction languages within the same district.
	var gap:float=[1.74,2.01,2.18,1.83][kind]
	for side_sign in [-1,1]:
		var x:=float(side_sign)*w*.448
		box(f*Vector3(x,1.19,.114),Vector3(.32,2.39,.216),accent,angle)
		box(f*Vector3(x,.26,.150),Vector3(.43,.45,.28),darker,angle)
		box(f*Vector3(x,2.40,.201),Vector3(.445,.18,.39),S_CALM.darkened(.12),angle)
		var brace:=float(side_sign)*1.58
		rail(f*Vector3(brace,2.32,.26),f*Vector3(brace,2.59,.70),.08,iron)
	box(f*Vector3(0,2.84,.151),Vector3(gap*2.+.55,.18,.23),darker,angle)
	for joist in 7:
		var x:=(float(joist)-3.)*gap*.44
		box(f*Vector3(x,2.53,.61),Vector3(.083,.12,1.05),accent.darkened(.27),angle,false)
		if kind in [0,2]:
			var shade:=accent.lightened(.22) if joist%2==0 else S_CALM.lightened(.06)
			box(f*Vector3(x,2.71,1.17),Vector3(gap*.438,.167,.112),shade,angle,false)
	if kind in [1,3]:
		var x:=float(-1 if index%2==1 else 1)*(gap+.41)
		box(f*Vector3(x,2.25,.211),Vector3(.19,.255,.193),iron,angle)
		box(f*Vector3(x,2.244,.325),Vector3(.112,.155,.029),Color("#d9ad6a"),angle,false)
		for i in 3:
			var u:=x+(float(i)-1.)*.053
			box(f*Vector3(u,2.24,.349),Vector3(.015,.16,.020),iron,angle,false)
	facade_landings+=1

func lay_landscape(mobile:bool) -> void:
	# Several staggered green bands break the entire exposed lawn. They
	# thin past the last front, so the outside of the quarter is still land.
	var bed:=batch_stream()
	var verge:=batch_stream()
	for i in range(2,SPINE.size()-1):
		var a:Vector2=SPINE[i]
		var b:Vector2=SPINE[i+1]
		var n:=a.direction_to(b).orthogonal()
		var near:=3.6 if i<9 else 2.85
		var far:=6.1 if i<8 else 7.7
		for side in [-1,1]:
			var direction:=n*float(side)
			var aa:=ground_local(a+direction*near,.058)
			var ab:=ground_local(b+direction*near,.058)
			var ba:=ground_local(a+direction*far,.097)
			var bb:=ground_local(b+direction*far,.093)
			patch(verge,aa,ab,bb,ba,S_MOSS.darkened(float(posmod(i+side,4))*.045),.23)
	for patch_index in 4:
		var center:=Vector2(-126.0-float(patch_index)*8.55,-25.1-float(patch_index)*16.2)
		if patch_index==1:center=Vector2(-152.,-28.)
		if patch_index==2:center=Vector2(-163.,-86.)
		if patch_index==3:center=Vector2(-164.,-105.)
		for tri in 13:
			var at:=TAU*float(tri)/13.
			var to:=TAU*float(tri+1)/13.
			var radius:=Vector2(11.2+float(patch_index)*1.8,7.6+float(patch_index)*1.70)
			var a:=center+Vector2.from_angle(at)*radius
			var b:=center+Vector2.from_angle(to)*radius
			var ma:=center.lerp(a,.58)
			var mb:=center.lerp(b,.58)
			var tint:=S_MOSS.lerp(Color("#799262"),float(tri%5)*.11)
			var p:=ground_local(a,.04)
			var q:=ground_local(b,.04)
			var r:=ground_local(mb,.44)
			var s:=ground_local(ma,.44)
			patch(bed,p,q,r,s,tint,.24)
			var tip:=ground_local(center,.69)
			patch(bed,s,r,tip,tip,tint.lightened(.10),.28)
	for i in 30:
		var j:=float(i)
		var q:=Vector2(-30.8-j*4.25,-14.5+sin(j*.71)*5.7 if i%2==0 else -80.2+sin(j*.48)*7.8)
		if i>=18:
			q=Vector2(-107.0-float(i-18)*4.0,(-30.0 if i%2==0 else -101.5)+sin(j)*9.1)
		if not tree_clear(q):continue
		var p:=ground_local(q)
		var key:String=["maple_05","palmetto_04","maple_04","palmetto_02"][i%4]
		var size:=Vector3(5.5+float(i%3)*1.2,7.3+float(i%5)*.44,6.1)
		prop(key,p,size,j*.78,true,255.)
		solid(p+Vector3.UP*.79,Vector3(.34,1.58,.36))
		for k in (3 if mobile else 5):
			var o:=q+Vector2.from_angle(float(k)*2.39+j)*(1.36+float(k)*.76)
			var foot:=ground_local(o,.028)
			prop("evergreen_hedge" if (k+i)%3==0 else "flowering_low",foot,Vector3(2.15,1.06,1.72),float(k)*.83)
	for j in 9:
		var x:=-41.-float(j)*11.8
		for z in [-17.2,-92.6]:
			var p:=ground_local(Vector2(x,z),.12)
			box(p+Vector3.UP*.05,Vector3(2.07,.23,1.91),S_CLAY)
			prop("shore_bloom",p+Vector3.UP*.14,Vector3(1.74,.56,1.58),float(j)*.25)
	for index in [6,8,10]:
		var q:Vector2=SPINE[index]+Vector2(1.2,3.66)
		var p:=ground_local(q,.075)
		var row:=land.to_local(host.to_global(p+Vector3.UP*3.13))
		box(p+Vector3.UP*1.52,Vector3(.16,3.05,.16),S_COAL)
		box(p+Vector3.UP*3.07,Vector3(.49,.19,.41),S_CALM)
		land.day_night_lamp_points.append(row)
	node_mesh(verge,"Green strips between curbs and gardens",quay_mat)
	node_mesh(bed,"Low folding garden terraces keyed to island ground",quay_mat)


func tree_clear(q:Vector2) -> bool:
	for spec in HOUSES:
		var centre:Vector2=spec[0]
		var dim:Vector2=spec[1]
		var local:Vector2=(q-centre).rotated(float(spec[2]))
		if absf(local.x)<dim.x*.5+4.0 and absf(local.y)<dim.y*.5+4.0:
			return false
	var walk:=nearest_on_spine(Vector3(q.x,0,q.y))
	return Vector2(walk.x,walk.z).distance_to(q)>3.10
