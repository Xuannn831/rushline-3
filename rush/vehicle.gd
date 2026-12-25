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
const NEON_COLORS=[
 Color(0.,0.,0.,0.),
 Color(.08,.94,1.,.03),
 Color(1.,.44,.06,.03),
 Color(1.,.14,.80,.03),
 Color(.42,1.,.14,.03),
 Color(.86,.95,1.,.03)
]
const RIM_COLORS=[
 Color(.52,.58,.64,.08),
 Color(.055,.065,.085,.34),
 Color(.86,.67,.22,.08),
 Color(.58,.38,.21,.08),
 Color(.92,.95,.98,.08)
]
const EXHAUST_X=[.163,.607,.369,.573,.609,.103]
static var _neon_shader:Shader=null
static var _beam_shader:Shader=null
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
var visual_cfg:Dictionary={}
var time_mode:int=0
var headlight_quality:int=1
var stance_drop:float=0.
var camber_rad:float=0.
var neon_glow:MeshInstance3D=null
var neon_glow_mat:ShaderMaterial=null
var beam_mesh:MeshInstance3D=null
var beam_mat:ShaderMaterial=null
var headlight_spot:SpotLight3D=null
func paint(c):
 col=Color(c);col.a=1.
func setup(car_id,color,sky,reduced=false,vcfg={}):
 id=car_id
 low=reduced
 visual_cfg=vcfg if vcfg is Dictionary else {}
 var cfg=Drive.SPEC[id]
 half=cfg[0]*.5;width=cfg[1]*.5;high=cfg[2];axle=half*[.594,.595,.608,.593,.603,.61][id]
 var stance_idx=clampi(int(visual_cfg.get("stance",0)),0,2)
 stance_drop=[0.,-.04,-.08][stance_idx]
 camber_rad=[0.,.012,.032][stance_idx]
 var finish_idx=clampi(int(visual_cfg.get("finish",0)),0,3)
 var neon_idx=clampi(int(visual_cfg.get("neon",0)),0,NEON_COLORS.size()-1)
 paint(color)
 mat=ShaderMaterial.new()
 mat.shader=preload("res://coach.gdshader")
 mat.set_shader_parameter("pano",sky)
 mat.set_shader_parameter("finish",float(finish_idx))
 mat.set_shader_parameter("night",1. if time_mode==2 else 0.)
 mat.set_shader_parameter("backfire",0.)
 m=Batch.new(mat)
 body=Node3D.new()
 body.position.y=stance_drop
 add_child(body)
 shell()
 glass()
 trim()
 if neon_idx>0:
  _add_neon_strips(NEON_COLORS[neon_idx])
 m.make(body,true)
 for s in [-1,1]:
  for z in [-axle,axle]:
   wheel(s,z)
 shadow()
 if neon_idx>0:
  _build_neon_glow(NEON_COLORS[neon_idx])
 _build_headlights()
 _update_headlights()
func _ensure_shaders():
 if _neon_shader==null:
  _neon_shader=Shader.new()
  _neon_shader.code="""shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_add;
uniform vec3 glow_color=vec3(0.08,0.94,1.0);
uniform float night=0.0;
void fragment(){
 vec2 p=(UV-0.5)*2.0;
 float d=length(max(abs(p)-vec2(0.32,0.52),vec2(0.0)));
 float radial=exp(-d*d*6.5)*(1.0-smoothstep(0.08,1.05,length(p*vec2(0.95,0.92))));
 float alpha=radial*(0.28+0.44*night);
 ALBEDO=glow_color*(1.05+0.65*night);
 ALPHA=alpha;
}"""
 if _beam_shader==null:
  _beam_shader=Shader.new()
  _beam_shader.code="""shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_add;
uniform float intensity=1.0;
void fragment(){
 float z=clamp(UV.y,0.0,1.0);
 float x=(UV.x-0.5)*2.0;
 float spread=mix(0.24,1.0,z);
 float left_x=(x+mix(0.14,0.28,z))/spread;
 float right_x=(x-mix(0.14,0.28,z))/spread;
 float beam_l=exp(-left_x*left_x*4.2);
 float beam_r=exp(-right_x*right_x*4.2);
 float cone=clamp(beam_l+beam_r,0.0,1.25);
 float along=smoothstep(0.0,0.09,z)*pow(1.0-z,1.45);
 float core=exp(-x*x*2.4)*pow(1.0-z,2.1)*0.45;
 float a=clamp((cone*along*0.42+core)*intensity,0.0,0.68);
 ALBEDO=mix(vec3(0.95,0.97,1.0),vec3(0.76,0.88,1.0),z);
 ALPHA=a;
}"""
func _add_neon_strips(nc:Color):
 for s in [-1.,1.]:
  var x=width*s*.87
  m.rail(Vector3(x,.142,-axle+.42),Vector3(x,.142,axle-.42),.036,.024,nc)
 m.rail(Vector3(-width*.68,.145,-half+.11),Vector3(width*.68,.145,-half+.11),.032,.022,nc)
 m.rail(Vector3(-width*.64,.145,half-.11),Vector3(width*.64,.145,half-.11),.032,.022,nc)
func _build_neon_glow(nc:Color):
 _ensure_shaders()
 neon_glow_mat=ShaderMaterial.new()
 neon_glow_mat.shader=_neon_shader
 neon_glow_mat.set_shader_parameter("glow_color",Vector3(nc.r,nc.g,nc.b))
 neon_glow_mat.set_shader_parameter("night",1. if time_mode==2 else 0.)
 var b=Batch.new(neon_glow_mat)
 var gx=width+1.05
 var gz=half+.85
 b.q(Vector3(-gx,.056,-gz),Vector3(gx,.056,-gz),Vector3(gx,.056,gz),Vector3(-gx,.056,gz),Color.WHITE)
 neon_glow=b.make(self)
func _build_headlights():
 _ensure_shaders()
 beam_mat=ShaderMaterial.new()
 beam_mat.shader=_beam_shader
 beam_mat.set_shader_parameter("intensity",0.65 if low else 1.0)
 var b=Batch.new(beam_mat)
 var reach=11.5 if low else 21.0
 var near_w=width*1.05
 var far_w=3.2 if low else 5.6
 var z0=-half-.08
 var z1=-half-reach
 b.q(Vector3(-near_w,.08,z0),Vector3(near_w,.08,z0),Vector3(far_w,.26,z1),Vector3(-far_w,.26,z1),Color.WHITE,Vector2(0.,0.),Vector2(1.,1.))
 beam_mesh=b.make(self)
 if beam_mesh:
  beam_mesh.visible=false
 if not low:
  headlight_spot=SpotLight3D.new()
  headlight_spot.position=Vector3(0.,.74,-half-.14)
  headlight_spot.rotation=Vector3(-.105,0.,0.)
  headlight_spot.light_color=Color(.95,.97,1.)
  headlight_spot.light_energy=2.7
  headlight_spot.spot_range=38.
  headlight_spot.spot_angle=37.
  headlight_spot.spot_attenuation=1.32
  headlight_spot.shadow_enabled=false
  headlight_spot.visible=false
  add_child(headlight_spot)
func _update_headlights():
 var is_night=time_mode==2
 if beam_mesh:
  beam_mesh.visible=is_night
 if beam_mat:
  var mult=[1.15,0.92,0.85][clampi(headlight_quality,0,2)]
  beam_mat.set_shader_parameter("intensity",(.62 if low else mult))
 if headlight_spot:
  headlight_spot.visible=is_night and headlight_quality>=1 and not low
  headlight_spot.spot_range=48. if headlight_quality>=2 else 36.
  headlight_spot.light_energy=3.2 if headlight_quality>=2 else 2.6
func set_time_mode(mode:int,sky_tex=null):
 time_mode=clampi(mode,0,2)
 if mat:
  if sky_tex!=null:
   mat.set_shader_parameter("pano",sky_tex)
  mat.set_shader_parameter("night",1. if time_mode==2 else 0.)
 if neon_glow_mat:
  neon_glow_mat.set_shader_parameter("night",1. if time_mode==2 else 0.)
 _update_headlights()
func set_headlight_quality(q:int):
 headlight_quality=clampi(q,0,2)
 _update_headlights()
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
func _build_spoiler(rear:float,depth:float,spoiler_idx:int):
 if spoiler_idx==0:
  return
 for s in [-1.,1.]:
  if spoiler_idx==1:
   if id in [0,3,4,5]:
    var h=depth+(.214 if id in [4,5] else .105)
    m.rail(Vector3(.55*s,depth-.02,rear-.247),Vector3(.605*s,h,rear-.172),.081,.083,CARBON)
    m.box(Vector3(s*.49,h,rear-.166),.99,.047,.185,BLACK,Basis(Vector3.RIGHT,-.14))
    m.box(Vector3(s*.958,h,rear-.177),.024,.113,.231,col)
   else:
    m.rail(Vector3(0,depth+.016,rear-.046),Vector3(.829*s,depth+.054,rear-.036),.11,.045,col)
  elif spoiler_idx==2:
   # GT carbon wing
   var h=depth+.255
   var span_x=width*.99
   m.rail(Vector3(.52*s,depth-.015,rear-.26),Vector3(.56*s,h-.01,rear-.15),.055,.115,CARBON)
   m.box(Vector3(s*span_x*.5,h,rear-.12),span_x,.042,.235,CARBON,Basis(Vector3.RIGHT,-.17))
   m.box(Vector3(s*span_x,h+.015,rear-.12),.028,.165,.295,CARBON,Basis(Vector3.UP,s*.04))
   m.box(Vector3(s*(span_x+.016),h+.015,rear-.12),.010,.125,.245,col,Basis(Vector3.UP,s*.04))
  else:
   # Competition double-deck swan-neck wing
   var h1=depth+.275
   var h2=depth+.375
   var span_x=width*1.04
   # Swan-neck top-mounted uprights curving up & over mainplane
   var p_base=Vector3(.46*s,depth-.015,rear-.30)
   var p_mid=Vector3(.48*s,h1+.085,rear-.22)
   var p_top=Vector3(.49*s,h1+.072,rear-.09)
   m.rail(p_base,p_mid,.048,.095,CARBON)
   m.rail(p_mid,p_top,.046,.072,CARBON)
   m.rail(p_top,Vector3(.49*s,h1+.01,rear-.09),.042,.058,METAL)
   # Lower mainplane + upper aggressive flap
   m.box(Vector3(s*span_x*.5,h1,rear-.10),span_x,.038,.25,CARBON,Basis(Vector3.RIGHT,-.14))
   m.box(Vector3(s*span_x*.48,h2,rear+.01),span_x*.96,.032,.145,CARBON,Basis(Vector3.RIGHT,-.29))
   # Tall sculpted endplates with accent fin
   m.box(Vector3(s*span_x,h1+.055,rear-.06),.028,.255,.355,CARBON,Basis(Vector3.UP,s*.05))
   m.box(Vector3(s*(span_x+.016),h1+.06,rear-.06),.011,.19,.28,col,Basis(Vector3.UP,s*.05))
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
  var exhaust=Vector3(s*EXHAUST_X[id],.324,rear+.073)
  ring(exhaust,.09,.033,METAL)
  ring(exhaust-Vector3.BACK*.008,.065,.035,FIRE)
  for j in 4:
   m.box(Vector3(s*(.071+.137*j),.162,rear+.035),.024,.168,.239,BLACK)
  m.rail(Vector3(.9*s,.218,front+.148),Vector3(.833*s,.206,front-.067),.052,.088,BLACK)
 var spoiler_idx=clampi(int(visual_cfg.get("spoiler",1)),0,3)
 _build_spoiler(rear,depth,spoiler_idx)
func wheel(s,z):
 var w=Node3D.new()
 w.position=Vector3((width-.116)*s,rubber,z)
 w.rotation.z=-s*camber_rad
 add_child(w)
 var spin=Node3D.new()
 w.add_child(spin)
 wheels.append(spin)
 if z<0:fronts.append(w)
 var mesh=Batch.new(mat)
 var n=16 if low else 36
 var outer=.153
 var has_rim_col=visual_cfg.has("rim_color")
 var rim_col_idx=clampi(int(visual_cfg.get("rim_color",0)),0,RIM_COLORS.size()-1)
 var rim_col=RIM_COLORS[rim_col_idx] if has_rim_col else METAL
 var spoke_back=BLACK if rim_col_idx==1 else CARBON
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
  mesh.q(a*.268+e,b*.268+e,b*.248+e,a*.248+e,rim_col)
  mesh.q(a*.249+e,b*.249+e,b*.248+c,a*.248+c,BLACK)
  mesh.tri(c,b*.251+c,a*.251+c,CARBON)
  mesh.tri(e+p*.011,a*.069+e+p*.011,b*.069+e+p*.011,BLACK)
  mesh.tri(e+p*.016,a*.036+e+p*.016,b*.036+e+p*.016,col)
  if not low:
   mesh.q(a*.21+c+p*.001,b*.21+c+p*.001,b*.104+c+p*.001,a*.104+c+p*.001,METAL)
 var rim_style=int(visual_cfg.get("rim_style",-1))
 var spokes=[7,5,10,8,6,9][id] if rim_style<0 else [5,7,10,14][clampi(rim_style,0,3)]
 var e_hub=Vector3(s*.158,0,0)
 var e_face=Vector3.RIGHT*s*.012
 if rim_style==3:
  # Multi-spoke mesh (14 spokes arranged as 7 crisp Y-pairs)
  for i in 7:
   var base_a=TAU*i/7.
   for branch in [-1.,1.]:
    var l=Vector3(0,cos(base_a+branch*.06),sin(base_a+branch*.06))
    var r=Vector3(0,cos(base_a+branch*.22),sin(base_a+branch*.22))
    mesh.rail(e_hub+l*.052,e_hub+r*.256,.020,.020,spoke_back)
    mesh.rail(e_hub+l*.064+e_face,e_hub+r*.250+e_face,.012,.013,rim_col)
 else:
  var w_back=.044 if spokes<=5 else (.036 if spokes<=7 else .026)
  var w_face=.023 if spokes<=5 else (.017 if spokes<=7 else .013)
  var twist=.24 if spokes<=7 else .14
  for i in spokes:
   var a=TAU*i/spokes
   var l=Vector3(0,cos(a),sin(a))
   var r=Vector3(0,cos(a+twist),sin(a+twist))
   mesh.rail(e_hub+l*.05,e_hub+r*.259,w_back,w_back-.001,spoke_back)
   mesh.rail(e_hub+l*.067+e_face,e_hub+l*.253+e_face,w_face,w_face+.001,rim_col)
 mesh.make(spin,true)
 if not low:
  var fix=Batch.new(mat)
  fix.box(Vector3(s*.134,0.,.18),.014,.174,.069,Color(1.,.174,.03,.56))
  fix.make(w)
  calipers.append(w)
func _prop(obj,key:String,fallback:float)->float:
 var val=obj.get(key)
 return float(val) if val!=null else fallback
func drive(c):
 mat.set_shader_parameter("brake",1. if c.brake else 0.)
 mat.set_shader_parameter("boost",c.boost)
 mat.set_shader_parameter("backfire",clampf(_prop(c,"backfire_pulse",0.),0.,1.))
 var roll_v=c.get("roll_angle")
 var pitch_v=c.get("pitch_angle")
 var roll=clampf(float(roll_v)*1.15-c.lateral*.0012,-.095,.095) if roll_v!=null else clampf(-c.lateral*.0034,-.082,.082)
 var pitch=clampf(float(pitch_v)*1.15+c.accel*.0008+c.boost*.012,-.068,.058) if pitch_v!=null else clampf(c.accel*.0026+c.boost*.014,-.055,.048)
 var susp_raw=_prop(c,"susp_y",0.)
 var air_v=c.get("airborne")
 var susp=0. if (air_v!=null and bool(air_v)) else clampf(susp_raw*.55,-.065,.038)
 body.rotation.z=roll
 body.rotation.x=pitch
 body.position.y=stance_drop+sin(c.odometer*1.63)*.003-.015*c.slip+susp
 for i in wheels:i.rotation.x=c.spin
 var base_steer=-c.steering*clampf(.61/(1.+c.v*c.v*.005),.072,.61)
 var drift_cs=clampf(c.slide*.58,-.46,.46)
 for i in fronts:i.rotation.y=clampf(base_steer+drift_cs,-.64,.64)
func get_rear_wheel_positions()->Array:
 var x=width-.116
 return [Vector3(-x,.02,axle),Vector3(x,.02,axle)]
func get_exhaust_positions()->Array:
 var ex=EXHAUST_X[id]
 var z=half+.085
 var bxf=body.transform if body else Transform3D.IDENTITY
 return [bxf*Vector3(-ex,.324,z),bxf*Vector3(ex,.324,z)]

