extends RefCounted
const NAMES=["椰林海岸","晴海大桥","云顶山道","落日山坡","海风小镇","雨林小径","棕榈大道"]
const RACE_NAMES=["跨海冲刺","云顶攻弯","环岛挑战"]
const WIDTH=7.8
const START=55.0
const P=preload("res://paths.gd")
var roads=[]
var courses=[]
var grid={}
var junctions=[]
var traps=[]
var destinations=[]
var drift_zones=[]
var speed_zones=[]
class Line:
 var pts=PackedVector3Array()
 var planar=PackedVector2Array()
 var lengths=PackedFloat32Array()
 var dirs=PackedVector2Array()
 var limits=PackedFloat32Array()
 var total=0.0
 var gates=[]
 var id=0
 func add(p):
  var v=Vector2(p.x,p.z)
  if pts.size():
   var d=v-planar[-1]
   if d.length()<0.01:return
   total+=d.length()
   dirs.append(d.normalized())
  lengths.append(total)
  planar.append(v)
  pts.append(p)
 func idx(d):
  return clampi(lengths.bsearch(d,true)-1,0,dirs.size()-1)
 func at(d):
  var i=idx(d)
  return pts[i].lerp(pts[i+1],clampf((d-lengths[i])/(lengths[i+1]-lengths[i]),0,1))
 func flat(d):
  var p=at(d)
  return Vector2(p.x,p.z)
 func tangent(d,w=4.0):
  return (flat(d+w)-flat(d-w)).normalized()
 func right(d):
  var t=tangent(d)
  return Vector3(-t.y,0,t.x)
 func side(d,x=0.,height=0.):
  return at(d)+right(d)*x+Vector3.UP*height
 func slope(d):
  var a=at(d-6)
  var b=at(d+6)
  return (b.y-a.y)/maxf(1.0,Vector2(a.x-b.x,a.z-b.z).length())
 func compute_limits():
  limits.resize(pts.size())
  for i in range(pts.size()-1,-1,-1):
   var d=lengths[i]
   var bend=absf(tangent(d-10).angle_to(tangent(d+10)))
   var v=clampf(sqrt(11.2*20.0/maxf(.001,bend)),12,100)
   if i<pts.size()-1:v=minf(v,sqrt(limits[i+1]*limits[i+1]+17.0*(lengths[i+1]-d)))
   limits[i]=v
 func speed_at(d):
  return limits[idx(d)]
 func progress(p,next):
  var start=gates[next-1] if next>0 else 0.
  var end=gates[next] if next<gates.size() else total
  var best=INF
  var result=start
  for i in range(idx(start),idx(end)+1):
   var v=p-planar[i]
   var s=clampf(v.dot(dirs[i]),0.,lengths[i+1]-lengths[i])
   var r=(v-dirs[i]*s).length_squared()
   if r<best:
    best=r
    result=s+lengths[i]
  return clampf(result,start,end)
 func passed(d,prev,now):
  var p=flat(d)
  var t=tangent(d)
  return (prev-p).dot(t)<0 and (now-p).dot(t)>=0 and absf((now-p).cross(t))<9.4
func _init():
 for data in P.ROADS:
  var r=Line.new()
  r.id=roads.size()
  for q in data:r.add(Vector3(q[0],q[1],q[2]))
  r.compute_limits()
  roads.append(r)
  junctions.append(r.planar[0])
  junctions.append(r.planar[-1])
  for i in r.dirs.size():
   var key=Vector2i((r.planar[i]/38.).floor())
   for x in range(-1,2):
    for y in range(-1,2):
     var q=key+Vector2i(x,y)
     if not grid.has(q):grid[q]=[]
     grid[q].append(Vector2i(r.id,i))
 make_course([[0,START],[1,0.,roads[1].total-50]],205.)
 make_course([[2,7],[5,roads[5].total,40]],155.)
 make_course([[0,START],[1],[2],[3],[4],[0,0.,START]],203.)
 traps=[[1,776.,220,255,295],[2,388.,115,135,165],[4,234.,115,135,165]]
 destinations=[[0,START],[1,137.],[2,20.],[4,35.],[6,33.],[5,33.]]
 drift_zones=[
  {"id":"dz_mountain","name":"云顶发卡弯","road":2,"start_d":520.,"end_d":1020.,"stars":[12000,24000,40000]},
  {"id":"dz_sunset","name":"落日连续弯","road":3,"start_d":780.,"end_d":1260.,"stars":[11000,22000,36000]},
  {"id":"dz_rainforest","name":"雨林山径弯","road":5,"start_d":150.,"end_d":710.,"stars":[10000,20000,34000]}
 ]
 speed_zones=[
  {"id":"sz_coast","name":"椰林极速带","road":0,"start_d":75.,"end_d":240.,"stars":[150,195,240]},
  {"id":"sz_bridge","name":"晴海大桥极速区","road":1,"start_d":220.,"end_d":720.,"stars":[220,265,310]}
 ]
func make_course(legs,spacing):
 var c=Line.new()
 for l in legs:
  var r=roads[l[0]]
  var a=l[1] if l.size()>1 else 0.0
  var b=l[2] if l.size()>2 else r.total
  var n=ceili(absf(a-b)/4.)
  for i in n+1:c.add(r.at(lerpf(a,b,i/float(n))))
 c.compute_limits()
 var count=ceili(c.total/spacing)
 for j in range(1,count+1):c.gates.append(j*c.total/count)
 courses.append(c)
func junction(p,w=20.):
 for q in junctions:
  if q.distance_squared_to(p)<w*w:return true
 return false
func nearest(p):
 var best=INF
 var road=roads[0]
 var at=0.
 var foot=Vector2.ZERO
 var dir=Vector2.UP
 for edge in grid.get(Vector2i((p/38.).floor()),[]):
  var r=roads[edge.x]
  var j=edge.y
  var v=p-r.planar[j]
  if v.length_squared()>best*2+55:continue
  var u=r.dirs[j]
  var d=clampf(v.dot(u),0.,r.lengths[j+1]-r.lengths[j])
  var sep=v-u*d
  if sep.length_squared()<best:
   best=sep.length_squared()
   foot=p-sep
   at=r.lengths[j]+d
   dir=u
   road=r
 return [road,at,foot,sqrt(best),dir]
