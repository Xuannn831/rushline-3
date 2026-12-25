extends Node3D
const Batch=preload("res://batch.gd")
const Drive=preload("res://dynamics.gd")
const BLACK=Color(.028,.039,.058,.34)
const INTAKE=Color(.009,.011,.017,.33)
const GLASS=Color(.04,.09,.13,.88)
const CARBON=Color(.076,.088,.112,.49)
const METAL=Color(.38,.44,.5,.08)
const LIGHT=Color(.91,1.,1.,.59)
const RED=Color(1.,0.,0.,.72)
const TIRE=Color(.059,.064,.073,.33)
const FIRE=Color(.03,.03,.04,.21)
var mat
var body
var wheels=[]
var fronts=[]
var calipers=[]
var m
var col
var id=0
var half
var width
var high
var axle
var rubber=.354
var low=false
var flame=[]
var detail
var day=false
var stripes=0
var panel
func paint(c):
 col=Color(c);col.a=1.
func setup(car_id,color,sky,reduced=false):
 id=car_id
 low=reduced
 var cfg=Drive.SPEC[id]
 half=cfg[0]*.5;width=cfg[1]*.5;high=cfg[2];axle=half*[.594,.595,.608,.593,.603,.61][id]
 paint(color)
 mat=ShaderMaterial.new()
 mat.shader=preload("res://coach.gdshader")
 mat.set_shader_parameter("pano",sky)
 m=Batch.new(mat)
 body=Node3D.new()
 add_child(body)
 shell()
 glass()
 trim()
 m.make(body,true)
 for s in [-1,1]:
  for z in [-axle,axle]:
   wheel(s,z)
 shadow()
func shadow():
 var sm=ShaderMaterial.new()
 sm.shader=preload("res://shadow.gdshader")
 var b=Batch.new(sm)
 b.q(Vector3(-1.64,.048,-half-.72),Vector3(1.64,.048,-half-.72),Vector3(1.64,.048,half+.72),Vector3(-1.64,.048,half+.72),Color.WHITE)
 b.make(self)
func proportions(z):
 var t=z/half
 var v=absf(t)
 var rear=t>0
 var fender=exp(-pow((absf(z)-axle)/.51,2.))
 var w=width*(.926+.073*fender-.085*pow(v,8.)+(.023 if rear else 0.))
 var front=[.55,.61,.562,.60,.655,.53][id]
 var deck=[.88,.84,.835,.89,.934,.9][id]
 var center=lerpf(.825,deck,t) if rear else lerpf(.83,front,-t)
 var corner=center+.04+.113*fender
 if not rear:corner+=.061*fender
 return [w,center,corner]
func slice(z,s):
 var c=proportions(z)
 var w=c[0]*s
 var delta=absf(absf(z)-axle)
 var bottom=.182
 if delta<.40:bottom=.365+sqrt(.40*.40-delta*delta)
 var y=maxf(c[2],bottom+.055)
 var ridge=maxf(c[1],.69 if absf(z)<axle else .0)
 var lip=lerpf(ridge,y,.49)
 return [Vector3(0,ridge,z),Vector3(w*.41,ridge-.017,z),Vector3(w*.68,lip,z),Vector3(w*.855,y,z),Vector3(w*.942,y-.012,z),Vector3(w,y-.066,z),Vector3(w*1.006,lerpf(y-.066,bottom,.52),z),Vector3(w*.958,bottom,z)]
func panel_normal(row,j,z,s):
 var dz=.045
 var next=slice(minf(half,z+dz),s)
 var prev=slice(maxf(-half,z-dz),s)
 var along=next[j]-prev[j]
 var across=(row[mini(j+1,7)]-row[maxi(j-1,0)]).normalized()
 var normal=along.cross(across).normalized()*s
 return Vector3.UP if j==0 else normal
func normals_at(row,z,s):
 var out=[]
 for j in 8:out.append(panel_normal(row,j,z,s))
 return out
func shell():
 var levels=PackedFloat32Array()
 var n=22 if low else 60
 for k in n+1:levels.append(lerpf(-half,half,k/float(n)))
 for a in [-axle,axle]:
  for k in 17:levels.append(a+.399*cos(k*PI/16.))
  levels.append(a-.401);levels.append(a+.401)
 levels.sort()
 for s in [-1,1]:
  var p=slice(-half,s)
  var before=normals_at(p,-half,s) if not low else []
  for z in levels:
   if z-p[0].z<.0001:continue
   var q=slice(z,s)
   var after=normals_at(q,z,s) if not low else []
   for j in range(7):
    m.q(p[j],p[j+1],q[j+1],q[j],col)
    if not low:
     m.normals[-6]=before[j]
     m.normals[-5]=before[j+1]
     m.normals[-4]=after[j+1]
     m.normals[-3]=after[j+1]
     m.normals[-2]=after[j]
     m.normals[-1]=before[j]
   before=after
   if p[7].y>.19 or q[7].y>.19:
    m.q(p[7],q[7],q[7]-Vector3(s*.23,0,0),p[7]-Vector3(s*.23,0,0),INTAKE)
   p=q
  for side in [-1,1]:
   var l=slice(half*side,s)
   for j in 5:
    var a=l[j];var b=l[j+1]
    m.q(a,b,Vector3(b.x,.177,b.z),Vector3(a.x,.177,a.z),col)
  var mid=width*s
  m.box(Vector3(.906*mid,.175,0),.14,.093,axle*2.-.59,CARBON)
  m.rail(Vector3(mid*.984,.206,-axle+.4),Vector3(mid*.998,.218,axle-.4),.043,.044,col)
  var scoop=[.58,.44,.71,.40,.32,.68][id]
  var x=mid*.994
  m.q(Vector3(x,.247,.77),Vector3(x,.29,.83-scoop*1.54),Vector3(x,.677,.78-scoop*.36),Vector3(x,.735,.85),INTAKE)
  m.rail(Vector3(x,.246,.79),Vector3(x,.709,.876),.06,.07,col)
  if not low:
   m.rail(Vector3(x,.34,.85-scoop*1.35),Vector3(x,.67,.85-scoop*.26),.026,.021,CARBON)
   m.rail(Vector3(.955*mid,.79,-.58),Vector3(mid*1.076,.87,-.69),.048,.041,BLACK)
   m.box(Vector3(mid*1.106,.89,-.695),.206,.105,.152,CARBON,Basis(Vector3.UP,s*.24))
   m.box(Vector3(mid*1.108,.92,-.708),.205,.064,.147,col,Basis(Vector3.UP,s*.24))
   m.box(Vector3(.926*mid,.69,.293),.035,.03,.169,BLACK)
 m.box(Vector3(0,.209,0),width*1.54,.187,half*1.91,INTAKE)
func glass():
 var shift=[.0,.205,-.06,.13,.185,-.096][id]
 var front=-1.04+shift
 var rear=1.42+shift*.68
 var a=-.32+shift
 var b=[.53,.76,.49,.81,.89,.49][id]+shift
 var canopy=[.60,.65,.57,.66,.674,.57][id]*width
 var root=.817*width
 for s in [-1.,1.]:
  var last=[]
  for j in 13:
   var u=j/12.
   var t=front+(a-front)*u
   var p=Vector3(0,lerpf(.78,high,u)+.064*sin(u*PI),t-.046*(1-u))
   var q=Vector3(s*lerpf(root,canopy,u),p.y-.048,t+.2*pow(1.-u,2.))
   var r=p.lerp(q,.68)+Vector3.UP*.019
   if j:
    m.q(last[0],last[1],r,p,GLASS);m.q(last[1],last[2],q,r,GLASS)
    m.rail(last[2],q,.062,.052,col)
   last=[p,r,q]
  var roof=BLACK if id in [0,2,5] else col
  var p0=last[0];var p1=last[2]
  var p2=Vector3(s*canopy*.96,high-.069,b)
  var p3=Vector3(0,high-.018,b)
  for j in 8:
   var u=j/8.
   var v=(j+1)/8.
   m.q(p0.lerp(p3,u)+Vector3.UP*.024*sin(PI*u),p1.lerp(p2,u),p1.lerp(p2,v),p0.lerp(p3,v)+Vector3.UP*.024*sin(PI*v),roof)
  var f=Vector3(s*root,.734,front+.2)
  var g=Vector3(s*root,.784,b+.28)
  var e=Vector3(s*root,.798,rear)
  var mid=Vector3(s*.692*width,.818,rear)
  var back=Vector3(0,.857,rear)
  m.q(f,p1,p2,g,GLASS);m.tri(p2,g,e,col)
  m.q(f,g,g-Vector3.UP*.06,f-Vector3.UP*.05,BLACK)
  m.rail(p1,p2,.079,.056,col);m.rail(p2,e,.121,.087,col)
  m.q(p2,p3,back,mid,GLASS)
  m.tri(p2,mid,e,col)
  m.rail(p2,mid,.097,.071,col)
  if id in [0,2,5]:
   for index in range(1,7):
    var t=index/7.
    m.rail(p3.lerp(back,t)+Vector3.UP*.028,p2.lerp(mid,t)+Vector3.UP*.028,.109,.035,CARBON)
  else:
   m.rail(p1.lerp(p2,.79),f.lerp(g,.72),.04,.042,BLACK)
 # Engine cover & hood cut lines
 for s in [-1.,1.]:
  var a1=Vector3(s*.36,.0,-half+.23)
  for j in 13:
   var z=lerpf(-half+.24,front,j/12.)
   var c=proportions(z)
   var a2=Vector3(s*(.364+.091*j/12.),c[1]-.002,z)
   if j:m.rail(a1,a2,.014,.014,CARBON)
   a1=a2
  for j in 5:
   var z=lerpf(rear+.099,half-.165,j/5.)
   m.box(Vector3(s*.414,proportions(z)[1]+.012,z),.507,.025,.055,BLACK)
func ring(center,r,w,c,axis=2):
 var last
 for j in range(21):
  var a=TAU*j/20.
  var point=center+Vector3(cos(a)*r,sin(a)*r,0.)
  if j:m.rail(last,point,w,w,c)
  last=point
func trim():
 var rear=half
 var front=-half
 var depth=proportions(rear)[1]
 var nose=proportions(front)[1]
 m.box(Vector3(0,.18,rear),1.84,.143,.135,BLACK)
 m.box(Vector3(0,.347,rear+.016),1.64,.19,.047,INTAKE)
 m.box(Vector3(0,.198,front-.012),1.823,.112,.186,CARBON)
 m.box(Vector3(0,.334,front-.025),1.592,.188,.075,INTAKE)
 m.box(Vector3(0,depth-.22,rear+.016),1.742,.213,.047,BLACK)
 m.box(Vector3(0,depth-.223,rear+.056),.44,.138,.024,CARBON)
 m.box(Vector3(0,depth-.214,rear+.074),.328,.037,.011,METAL)
 m.box(Vector3(0,depth-.094,rear+.011),1.726,.065,.089,INTAKE)
 if id in [0,2,5]:m.box(Vector3(0,depth-.1,rear+.064),1.534,.022,.014,RED)
 for s in [-1.,1.]:
  m.rail(Vector3(.796*s,.194,front-.081),Vector3(.501*s,.43,front-.072),.056,.048,col)
  m.box(Vector3(s*.777,.312,rear+.033),.186,.203,.096,BLACK)
  m.rail(Vector3(s*.348,nose-.078,front-.043),Vector3(s*.839,nose+.011,front-.042),.085,.104,BLACK)
  for j in 2:
   var y=nose-.062-j*.031
   m.rail(Vector3(s*(.39+.138*j),y,front-.095),Vector3(s*.83,y+.073,front-.094),.021,.021,LIGHT)
  if id in [1,4]:
   for j in 2:
    var point=Vector3(s*(.46+j*.26),depth-.133,rear+.087)
    ring(point,.087,.037,INTAKE)
    ring(point,.073,.022,RED)
    ring(point,.053,.012,RED)
  else:
   var h=depth-.092
   var a=Vector3(.388*s,h-.025,rear+.079)
   var b=Vector3(.806*s,h+.012,rear+.079)
   m.rail(a,b,.034,.035,RED)
   if id==0 or id==5:
    m.rail(b,b+Vector3(s*-.185,-.091,0),.031,.031,RED)
    m.rail(a,a+Vector3(s*.179,-.043,0),.021,.024,RED)
   if id==3:
    for j in 3:m.box(Vector3(s*(.454+j*.118),h-.062,rear+.082),.042,.124,.035,RED,Basis(Vector3.BACK,s*.39))
  if not low:
   for j in 11:
    var x=s*(.273+j*.041)
    m.box(Vector3(x,depth-.231,rear+.045),.011,.113,.01,CARBON,Basis(Vector3.BACK,s*.36))
  var exhaust=Vector3(s*[.163,.607,.369,.573,.609,.103][id],.324,rear+.073)
  ring(exhaust,.09,.033,METAL)
  ring(exhaust-Vector3.BACK*.008,.065,.035,FIRE)
  for j in 4:
   m.box(Vector3(s*(.071+.137*j),.162,rear+.035),.024,.168,.239,BLACK)
  m.rail(Vector3(.9*s,.218,front+.148),Vector3(.833*s,.206,front-.067),.052,.088,BLACK)
  if id in [0,3,4,5]:
   var h=depth+(.214 if id in [4,5] else .105)
   m.rail(Vector3(.55*s,depth-.02,rear-.247),Vector3(.605*s,h,rear-.172),.081,.083,CARBON)
   m.box(Vector3(s*.49,h,rear-.166),.99,.047,.185,BLACK,Basis(Vector3.RIGHT,-.14))
   m.box(Vector3(s*.958,h,rear-.177),.024,.113,.231,col)
  else:
   m.rail(Vector3(0,depth+.016,rear-.046),Vector3(.829*s,depth+.054,rear-.036),.11,.045,col)
func wheel(s,z):
 var w=Node3D.new()
 w.position=Vector3((width-.116)*s,rubber,z)
 add_child(w)
 var spin=Node3D.new()
 w.add_child(spin)
 wheels.append(spin)
 if z<0:fronts.append(w)
 var mesh=Batch.new(mat)
 var n=16 if low else 36
 var outer=.153
 for j in n:
  var u=TAU*j/n;var v=TAU*(j+1)/n
  var a=Vector3(0,cos(u),sin(u))
  var b=Vector3(0,cos(v),sin(v))
  var p=Vector3.RIGHT*s
  var c=p*(outer-.03)
  var e=p*outer
  mesh.q(a*rubber-c,b*rubber-c,b*rubber+c,a*rubber+c,TIRE)
  mesh.q(a*rubber+c,b*rubber+c,b*.324+e,a*.324+e,TIRE)
  mesh.q(a*.324+e,b*.324+e,b*.268+e,a*.268+e,BLACK)
  mesh.q(a*.268+e,b*.268+e,b*.248+e,a*.248+e,METAL)
  mesh.q(a*.249+e,b*.249+e,b*.248+c,a*.248+c,BLACK)
  mesh.tri(c,b*.251+c,a*.251+c,CARBON)
  mesh.tri(e+p*.011,a*.069+e+p*.011,b*.069+e+p*.011,BLACK)
  mesh.tri(e+p*.016,a*.036+e+p*.016,b*.036+e+p*.016,col)
  if not low:
   mesh.q(a*.21+c+p*.001,b*.21+c+p*.001,b*.104+c+p*.001,a*.104+c+p*.001,METAL)
 var spokes=[7,5,10,8,6,9][id]
 for i in spokes:
  var a=TAU*i/spokes
  var e=Vector3(s*.158,0,0)
  var l=Vector3(0,cos(a),sin(a))
  var r=Vector3(0,cos(a+.24),sin(a+.24))
  mesh.rail(e+l*.05,e+r*.259,.036,.035,CARBON)
  mesh.rail(e+l*.067+Vector3.RIGHT*s*.012,e+l*.253+Vector3.RIGHT*s*.012,.017,.018,METAL)
 mesh.make(spin,true)
 if not low:
  var fix=Batch.new(mat)
  fix.box(Vector3(s*.134,0.,.18),.014,.174,.069,Color(1.,.174,.03,.56))
  fix.make(w)
  calipers.append(w)
func drive(c):
 mat.set_shader_parameter("brake",1. if c.brake else 0.)
 mat.set_shader_parameter("boost",c.boost)
 body.rotation.z=clampf(-c.lateral*.0025,-.051,.051)
 body.rotation.x=clampf(c.accel*.0019,-.029,.024)
 body.position.y=sin(c.odometer*1.63)*.003-.015*c.slip
 for i in wheels:i.rotation.x=c.spin
 for i in fronts:i.rotation.y=-c.steering*clampf(.61/(1.+c.v*c.v*.005),.072,.61)
