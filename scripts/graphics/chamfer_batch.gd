extends RefCounted
## One indexed chamfer mesh shared by selected foreground scenery batches.
## A 6-face box becomes 44 triangles; bulk and distant geometry stay boxes.
static var shared: ArrayMesh
const C:=.47
const R:=.50
const AXES:=[Vector3.RIGHT,Vector3.UP,Vector3.BACK]

static func asset()->ArrayMesh:
	if shared:return shared
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var j:=(i+1)%3
		var k:=(i+2)%3
		for si in [-1.,1.]:
			var n:Vector3=AXES[i]*float(si)
			var p:=n*R
			var u:Vector3=AXES[j]*C
			var v:Vector3=AXES[k]*C
			quad(st,p-u-v,p+u-v,p+u+v,p-u+v,n)
		for sj in [-1.,1.]:
			for sk in [-1.,1.]:
				var u:Vector3=AXES[j]*float(sj)
				var v:Vector3=AXES[k]*float(sk)
				var a:Vector3=AXES[i]*C
				quad(st,-a+u*R+v*C,a+u*R+v*C,a+u*C+v*R,-a+u*C+v*R,(u+v).normalized())
	for sx in [-1.,1.]:
		for sy in [-1.,1.]:
			for sz in [-1.,1.]:
				var n:=Vector3(float(sx),float(sy),float(sz))
				var p:=n*C
				triangle(st,p+Vector3(n.x,0,0)*(R-C),p+Vector3(0,n.y,0)*(R-C),p+Vector3(0,0,n.z)*(R-C),n.normalized())
	st.index()
	shared=st.commit()
	shared.resource_name="Foundry 44-triangle chamfer cell"
	return shared

static func quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3)->void:
	triangle(st,a,b,c,n)
	triangle(st,a,c,d,n)

static func triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,n:Vector3)->void:
	# Godot's front face winds clockwise when seen from outside.
	var verts:=[a,c,b] if (b-a).cross(c-a).dot(n)>0. else [a,b,c]
	for p in verts:
		st.set_normal(n)
		var coordinates:=Vector2(p.x,p.z) if absf(n.y)>.65 else (Vector2(p.z,p.y) if absf(n.x)>.65 else Vector2(p.x,p.y))
		st.set_uv(coordinates+Vector2(.5,.5))
		st.add_vertex(p)
