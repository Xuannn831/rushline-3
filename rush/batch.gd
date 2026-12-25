extends RefCounted
var points=PackedVector3Array()
var normals=PackedVector3Array()
var colors=PackedColorArray()
var uv=PackedVector2Array()
var mat
var count=0
func _init(m):mat=m
func v(a,n,c,u):
 points.append(a);normals.append(n);colors.append(c);uv.append(u)
func tri(a,b,c,col):
 var n=(b-a).cross(c-a).normalized()
 v(a,n,col,Vector2.ZERO);v(b,n,col,Vector2.RIGHT);v(c,n,col,Vector2.ONE)
func q(a,b,c,d,col,tl=Vector2.ZERO,br=Vector2.ONE):
 var n=(b-a).cross(d-a).normalized()
 if n.length_squared()<.25:n=(c-b).cross(d-b).normalized()
 var tr=Vector2(br.x,tl.y)
 var bl=Vector2(tl.x,br.y)
 v(a,n,col,tl);v(b,n,col,tr);v(c,n,col,br)
 v(c,n,col,br);v(d,n,col,bl);v(a,n,col,tl)
func box(p,w,h,l,col,basis=Basis.IDENTITY):
 var x=basis.x*w*.5
 var y=basis.y*h*.5
 var z=basis.z*l*.5
 q(p-x-y+z,p+x-y+z,p+x+y+z,p-x+y+z,col)
 q(p+x-y-z,p-x-y-z,p-x+y-z,p+x+y-z,col)
 q(p+x-y+z,p+x-y-z,p+x+y-z,p+x+y+z,col)
 q(p-x-y-z,p-x-y+z,p-x+y+z,p-x+y-z,col)
 q(p-x+y+z,p+x+y+z,p+x+y-z,p-x+y-z,col)
 q(p-x-y-z,p+x-y-z,p+x-y+z,p-x-y+z,col)
func rail(a,b,w,h,col):
 var z=(b-a).normalized()
 var x=Vector3.UP.cross(z).normalized() if absf(z.y)<.999 else Vector3.RIGHT
 box((a+b)*.5,w,h,a.distance_to(b)+.001,col,Basis(x,z.cross(x),z))
func make(parent,shadows=false,limit=0.):
 if points.size()<3:return null
 var mesh=ArrayMesh.new()
 var a=[]
 a.resize(Mesh.ARRAY_MAX)
 a[Mesh.ARRAY_VERTEX]=points;a[Mesh.ARRAY_COLOR]=colors;a[Mesh.ARRAY_NORMAL]=normals;a[Mesh.ARRAY_TEX_UV]=uv
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
 mesh.surface_set_material(0,mat)
 var m=MeshInstance3D.new()
 m.mesh=mesh
 if not shadows:m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 if limit>0:m.visibility_range_end=limit;m.visibility_range_end_margin=8
 parent.add_child(m)
 return m
