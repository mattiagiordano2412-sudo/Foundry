extends RefCounted
## Relocate the recorded root/structure conflicts once the complete map exists.
## Generation seed/order outside the audited locations is unchanged.
const SEEDS := preload("res://scripts/island/audit_tree_seeds.gd")
const CELL := 18.
const ANCHORS := {
	Vector2i(13620,11620):Vector2(1358.6,1161.9),
	Vector2i(13631,11344):Vector2(1373.7,1132.1),
	Vector2i(8471,1680):Vector2(837.5,157.5),
	Vector2i(8471,1681):Vector2(837.5,157.5)
}
var roots := {}
var boxes := {}
var footways := {}
var queue:Array=[]
var resolved:Array=[]

func key(q:Vector2)->Vector2i:
	return Vector2i(floori(q.x/CELL),floori(q.y/CELL))

func add_to(db:Dictionary,k:Vector2i,row:Variant)->void:
	if not db.has(k):db[k]=[]
	db[k].append(row)

func hold(p:Vector3,scale_value:float,kind:int,shade:=0.,blocks:=false)->bool:
	var q:=Vector2(p.x,p.z)
	var stamp:=Vector2i(roundi(q.x*10.),roundi(q.y*10.))
	# Coral Surf has projecting awnings and rails outside its collision box.
	# Review the entire nearby palm as a root/canopy pair after buildings exist.
	var surf_local:Vector2=(q-Vector2(1258.,1127.)).rotated(1.53).abs()
	var near_surf:bool=kind==1 and surf_local.x<8.95 and surf_local.y<9.3
	var west_quay:bool=q.x>1178. and q.x<1393. and q.y>1098. and q.y<1202.
	if SEEDS.ROOT_KEYS.has(stamp) or near_surf or west_quay:
		queue.append([p,scale_value,kind,shade,blocks,stamp])
		return true
	add_to(roots,key(q),[q,scale_value])
	return false

func scan(n:Node,land:Node3D)->void:
	if n is CollisionShape3D and not n.disabled and n.shape is BoxShape3D:
		var s:Vector3=n.shape.size
		var t:Transform3D=n.global_transform
		if s.x>=2.6 and s.z>=2.6 and s.y>=1.8 and absf(t.basis.y.dot(Vector3.UP))>.985:
			var p:=land.to_local(t.origin)
			var q:=Vector2(p.x,p.z)
			if absf(p.y-s.y*.5-land.ground(q))<3.:
				var broad:=Vector2(s.x,s.z).length()*.5+7.
				var a:=key(q-Vector2.ONE*broad)
				var b:=key(q+Vector2.ONE*broad)
				var row:=[q,Vector2(s.x,s.z)*.5,t.basis.get_euler().y,p.y+s.y*.5,p.y-s.y*.5]
				for x in range(a.x,b.x+1):
					for z in range(a.y,b.y+1):
						add_to(boxes,Vector2i(x,z),row)
	for c in n.get_children():scan(c,land)

func bake_walks(land:Node3D)->void:
	for route:PackedVector2Array in land.walking_routes:
		for i in range(1,route.size()):
			var a:=route[i-1]
			var b:=route[i]
			var n:=ceili(a.distance_to(b)/2.)
			for j in maxi(n,1):
				var q:=a.lerp(b,float(j)/float(maxi(n,1)))
				add_to(footways,key(q),q)

func boxed(q:Vector2,y:float,s:float,kind:int,primary:bool)->bool:
	var reach:float=float([1.74,2.1,1.9][kind])*s
	for row in boxes.get(key(q),[]):
		var h:Vector2=row[1]
		var local:Vector2=(q-row[0]).rotated(row[2])
		var edge:Vector2=(local.abs()-h).max(Vector2.ZERO)
		if (y+(.45 if primary else .1)<float(row[3])) and (y+4.4*s>float(row[4])) and edge.length()<reach+.43:
			return true
	return false

func safe(q:Vector2,y:float,s:float,kind:int,land:Node3D,authored_bed:bool)->bool:
	if y<.27 or land.lake_inundates(q,.17) or land.is_road_lane(q,1.65) or boxed(q,y,s,kind,false):return false
	if not authored_bed and (absf(land.ground(q+Vector2(1.1,0.))-y)>.58 or absf(land.ground(q+Vector2(0.,1.1))-y)>.58):return false
	var k:=key(q)
	for dx in [-1,0,1]:
		for dz in [-1,0,1]:
			var cell:=k+Vector2i(dx,dz)
			for stamp in roots.get(cell,[]):
				if q.distance_squared_to(stamp[0])<pow((float(stamp[1])+s)*1.20,2):return false
			if not authored_bed:
				for p:Vector2 in footways.get(cell,[]):
					if q.distance_squared_to(p)<6.25:return false
	return true

func finalize(land:Node3D)->Array:
	if queue.is_empty():return resolved
	scan(land,land)
	bake_walks(land)
	for row in queue:
		var p:Vector3=row[0]
		var old:=Vector2(p.x,p.z)
		var s:float=row[1]
		var kind:int=row[2]
		var stamp:Vector2i=row[5]
		var shift:=old
		var anchor:Vector2=ANCHORS.get(stamp,Vector2.INF)
		if anchor.is_finite() and safe(anchor,land.ground(anchor),s,kind,land,true):
			shift=anchor
		elif boxed(old,p.y,s,kind,true):
			# Closest valid pocket, no clearing or dropping an existing tree.
			for ring:float in [3.,4.7,6.5,8.5,11.,14.,17.,21.]:
				for angular in 24:
					var alpha:=TAU*float(angular)/24.+float(posmod(stamp.x+stamp.y,17))*.123
					var q:=old+Vector2(cos(alpha),sin(alpha))*ring
					if not safe(q,land.ground(q),s,kind,land,false):continue
					shift=q
					break
				if shift!=old:break
		var y:float=land.ground(shift)+clampf(p.y-land.ground(old),-.05,.26)
		if shift==old:y=p.y
		add_to(roots,key(shift),[shift,s])
		resolved.append([p,Vector3(shift.x,y,shift.y),s,kind,row[3],row[4],shift!=old])
	return resolved
