extends Node3D
const Batch=preload("res://batch.gd")
const UP=Vector3.UP
const WHITE=Color("f7edcd")
const STEEL=Color("788695")
const INK=Color("132337")
const ORANGE=Color("fa591d")
const GRAY=Color("424851")
const ATLAS=preload("res://assets/trees.webp")
const SUNSET=preload("res://assets/sunset.webp")
const SUNNY=preload("res://assets/horizon.webp")
var map
var stuff
var pavement
var trees
var ocean
var sky
var env
var sun
var noise
var road_batch
var detail
var plant
var rng=RandomNumberGenerator.new()
var chunks=[]
var quality=1
func at3(v):
 return Vector3(v.x,0,v.y)
func shader(code):
 var m=ShaderMaterial.new()
 m.shader=code
 return m
func setup(layout):
 map=layout
 rng.seed=729531
 stuff=StandardMaterial3D.new()
 stuff.vertex_color_use_as_albedo=true
 stuff.vertex_color_is_srgb=true
 stuff.cull_mode=BaseMaterial3D.CULL_DISABLED
 stuff.roughness=.73
 var im=Image.create(256,256,false,Image.FORMAT_L8)
 var values=PackedByteArray()
 values.resize(65536)
 for i in 65536:values[i]=rng.randi()%256
 im=Image.create_from_data(256,256,false,Image.FORMAT_L8,values)
 im.generate_mipmaps()
 noise=ImageTexture.create_from_image(im)
 pavement=shader(preload("res://pavement.gdshader"))
 pavement.set_shader_parameter("grain",noise)
 trees=shader(preload("res://leaves.gdshader"))
 trees.set_shader_parameter("leaves",ATLAS)
 ocean=shader(preload("res://sea.gdshader"))
 ocean.set_shader_parameter("noise_map",noise)
 var sea=MeshInstance3D.new()
 sea.mesh=PlaneMesh.new()
 sea.mesh.size=Vector2(6600,6600)
 sea.material_override=ocean
 sea.cast_shadow=0
 add_child(sea)
 env=Environment.new()
 env.background_mode=Environment.BG_SKY
 sky=shader(preload("res://sky.gdshader"))
 env.sky=Sky.new()
 env.sky.sky_material=sky
 env.sky.radiance_size=Sky.RADIANCE_SIZE_64
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("dae7ff")
 env.ambient_light_energy=.73
 env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
 env.fog_enabled=true
 env.fog_mode=Environment.FOG_MODE_DEPTH
 env.fog_depth_begin=96
 env.fog_depth_end=565
 env.fog_depth_curve=1.51
 env.fog_density=.91
 env.fog_sky_affect=.0
 var world=WorldEnvironment.new()
 world.environment=env
 add_child(world)
 sun=DirectionalLight3D.new()
 add_child(sun)
 sun.position=Vector3(550,640,-905)
 sun.look_at(Vector3.ZERO)
 sun.shadow_enabled=true
 sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
 sun.directional_shadow_max_distance=84
 sun.shadow_bias=.056
 sun.shadow_normal_bias=1.
 light(false)
 for r in map.roads:construct(r)
 span()
func light(day):
 sky.set_shader_parameter("pano",SUNNY if day else SUNSET)
 sky.set_shader_parameter("offset",-.04 if day else 0.)
 ocean.set_shader_parameter("daylight",1. if day else 0.)
 sun.light_color=Color("fff5dd") if day else Color("ffddba")
 sun.light_energy=1.03 if day else 1.14
 env.fog_light_color=Color("95cce2") if day else Color("f8b289")
 env.fog_light_energy=.88
func change(q):
 quality=q
 sun.shadow_enabled=q>0
 sun.directional_shadow_max_distance=65. if q==1 else 104.
 env.fog_depth_end=[372.,532.,761.][q]
 for x in chunks:x[0].visibility_range_end=x[1]*[.68,1.,1.34][q]
func construct(r):
 var town=r.id==4 or r.id==6
 var hill=r.id in [2,3,5]
 for i in range(0,r.dirs.size(),34):
  road_batch=Batch.new(pavement)
  detail=Batch.new(stuff)
  plant=Batch.new(trees)
  for j in range(i,mini(r.dirs.size(),i+34)):
   var d=r.lengths[j];var e=r.lengths[j+1]
   var a=r.pts[j];var b=r.pts[j+1]
   var x=r.right(d);var y=r.right(e)
   var mid=r.flat((d+e)*.5)
   var is_junction=map.junction(mid,14.)
   var is_bridge=r.id==1 and (d>52 and d<r.total-48)
   var base=Color("414756") if is_bridge else Color("383d49")
   if is_junction:base.a=.79
   var eps=UP*(r.id*.005)
   road_batch.q(a-x*7.8+eps,a+x*7.8+eps,b+y*7.8+eps,b-y*7.8+eps,base,Vector2(-7.8,d),Vector2(7.8,e))
   for sign_side in [-1,1]:
    var xx=x*sign_side;var yy=y*sign_side
    var shore=(r.id in [0,1] and sign_side>0)
    var l=a+xx*7.78+eps;var k=b+yy*7.78+eps
    if is_bridge:
     detail.q(l,k,k-UP*1.43,l-UP*1.43,STEEL)
     if j%12==0:
      detail.box(a+xx*6.-UP*10.,1.23,19.6,1.27,Color("9ba5a6"))
     if j%6==0:
      detail.rail(a+x*7.25+eps,a-x*7.25+eps,.11,.017,INK)
    else:
     var t=18. if shore else (54. if not hill else 49.)
     var col=Color("cfbe9a") if town or shore else Color("5e803e")
     col.a=.24
     var near_l=a+xx*7.4-UP*.047;var near_k=b+yy*7.4-UP*.047
     var p=a+xx*t;var q=b+yy*t
     p.y+=(-1.8 if shore else .0 if town else 2.+1.7*sin(d*.05))
     q.y+=(-1.8 if shore else .0 if town else 2.+1.7*sin(e*.05))
     # Lower the verge where another branch crosses this strip.
     if minf(d,r.total-e)<127. and not shore:
      var drop=1.-smoothstep(81.,126.,minf(d,r.total-e))
      p.y=lerpf(p.y,a.y-3.4,drop)
      q.y=lerpf(q.y,b.y-3.4,drop)
      near_l.y-=drop*.58
      near_k.y-=drop*.58
     road_batch.q(near_l,p,q,near_k,col,Vector2(0,d),Vector2(t,e))
     var start=p+xx*20.;start.y=-2.
     var end=q+yy*20.;end.y=-2.
     road_batch.q(p,start,end,q,col,Vector2(0,d),Vector2(20,e))
    if (is_junction and not shore) or map.nearest(Vector2(l.x,l.z))[3]<7.55:continue
    if town:
     detail.rail(l+UP*.075,k+UP*.075,.31,.15,WHITE)
     if j%8==1 and sign_side==-1:
      var lamp=l+xx*1.2
      detail.rail(lamp,lamp+UP*7.,.126,.135,INK)
      detail.rail(lamp+UP*7.,l+UP*7.-xx,.18,.14,STEEL)
      detail.rail(l+UP*6.92,l+UP*6.92-xx,.27,.1,WHITE)
     if j%5==0 and map.nearest(Vector2((a+xx*22).x,(a+xx*22).z))[3]>14:
      villa(a+xx*21.,-xx)
    else:
     if is_bridge:detail.rail(l+UP*.243,k+UP*.243,.38,.47,Color("9eaaae"))
     detail.rail(l+UP*.734,k+UP*.734,.154,.207,STEEL)
     detail.rail(l+UP*.84,k+UP*.84,.166,.039,WHITE)
     detail.rail(l,l+UP*.81,.126,.15,GRAY)
     detail.box(l+UP*.91,.139,.151,.138,Color("ffb736"))
    if j%(7 if is_bridge else 13)==2 and not town:
     var p=l+xx*.293
     var flag=ORANGE if j%2==0 else INK
     detail.rail(p,p+UP*5.37,.062,.062,INK)
     detail.q(p+UP*5.3,p+UP*5.1+xx*.824,p+UP*1.6+xx*.824,p+UP*1.9,flag)
     for k2 in 3:
      var u=p+UP*(4.96-k2*.319)-Vector3.FORWARD*.027
      detail.rail(u,u+xx*.837-UP*.287,.07,.125,WHITE)
    if not is_bridge:
     if j%4==0 and (not shore or j%8==0):
      foliage(a+xx*rng.randf_range(10.1,13.),rng.randf_range(9.,15.4),rng.randi()%2,-xx)
     if not town and not shore:
      var at=a+xx*rng.randf_range(19.,26.)
      if j%3==0:foliage(at,rng.randf_range(16.,28.) if hill else rng.randf_range(9.,18.),3,-xx)
      if j%2==0:foliage(a+xx*12.3,rng.randf_range(3.2,7.8),2,-xx)
     elif j%3==0:foliage(a+xx*12.,2.2,2,-xx)
    if j%6==2 and not is_bridge:
     var bend=r.tangent(d-12).angle_to(r.tangent(d+12))
     if absf(bend)>.164 and signf(bend)!=sign_side:
      var signpos=l+xx*.54
      detail.rail(signpos,signpos+UP*2.44,.09,.11,STEEL)
      var center=signpos+UP*2.03
      var ahead=at3(r.tangent(d))
      detail.q(center-xx*.72+UP*.72,center+xx*.72+UP*.72,center+xx*.72-UP*.72,center-xx*.72-UP*.72,Color("ffbb22"))
      for which in [-1.,1.]:
       detail.rail(center+xx*.34+which*UP*.61,center-xx*.35,.209,.21,INK)
  for x in [[road_batch.make(self),610.],[detail.make(self,true),380.],[plant.make(self,true),337.]]:
   if x[0]:chunks.append(x)
func junction_dist(p):
 var dist=INF
 for q in map.junctions:dist=minf(dist,p.distance_squared_to(q))
 return sqrt(dist)
func foliage(base,h,idx,n):
 var p=Vector2(base.x,base.z)
 if map.nearest(p)[3]<minf(16.,8.1+h*.17):return
 var u=Vector2((idx%2)*.5,floorf(idx/2.)*.5)
 var w=h
 var dy=[.97,.977,.985,.924][idx]
 var px=[.385,.273,.50,.50][idx]
 var off=base-UP*(h*(1-dy)+.22+.64*(1.-smoothstep(73.,123.,junction_dist(p))))
 for angle in [PI*.25,-PI*.25]:
  var side=n.rotated(UP,angle)
  var l=off-side*w*px
  var k=l+side*w
  plant.q(l+UP*h,k+UP*h,k,l,Color(.954,.896,.79),u+Vector2(.003,.003),u+Vector2(.497,.497))
func villa(p,f):
 var right=UP.cross(f)
 var basis=Basis(right,UP,f)
 var h=rng.randi_range(2,3)*3.51
 var col=Color(["eeaa64","f3eadb","e57256","85bfc5","ffcf85","d9d4c8"][rng.randi()%6])
 detail.box(p+UP*(h*.5-.72),13.,h+1.44,10.,col,basis)
 detail.box(p+UP*h,13.42,.29,10.5,WHITE,basis)
 for s in [-1,1]:
  detail.tri(p+right*6.53*s-f*5.2+UP*h,p+right*6.53*s+f*5.2+UP*h,p+right*6.53*s+UP*(h+1.8),col)
  detail.q(p-right*6.9+f*5.39*s+UP*h,p+right*6.9+f*5.39*s+UP*h,p+right*6.9+UP*(h+1.86),p-right*6.9+UP*(h+1.86),Color("ba5539"))
 var face=p+f*5.
 for y in range(roundi(h/3.51)):
  for k in range(-1,2):
   var a=face+right*3.9*k+UP*(y*3.5+1.78)
   detail.box(a,2.47,2.13,.23,WHITE,basis)
   detail.box(a+f*.112,2.12,1.88,.112,Color("264756"),basis)
   detail.rail(a+f*.18-UP*.96,a+f*.18+UP*.96,.06,.066,WHITE)
   if y>0:detail.box(a-UP+f*.376,2.96,.202,1.4,WHITE,basis)
 for j in range(14):
  detail.box(face+right*(.74*j-4.81)+UP*3.+f*.687,.76,.116,1.75,Color("0b8886") if j%2 else WHITE,basis*Basis(Vector3.RIGHT,.23))
func span():
 var r=map.roads[1]
 var b=Batch.new(stuff)
 for center in [296.,735.]:
  for s in [-1.,1.]:
   var base=r.side(center,9.46*s,-1.)
   var top=base+UP*71.-Vector3.RIGHT*s*6.79
   b.rail(base,top,2.06,2.82,WHITE)
   b.rail(base+Vector3.BACK*1.409,top+Vector3.BACK*1.409,.594,.084,Color("ffc04b"))
   for j in 12:
    var u=base.lerp(top,.48+j*.042)
    for k in [-1.,1.]:
     b.rail(u,r.side(center+(j*13.4+31)*k,8.07*s,.45),.118,.12,WHITE)
  var p=r.at(center)+UP*62.7
  b.box(p,8.,2.22,2.4,WHITE)
 b.make(self,true)
func gate(r,d,kind=0):
 var b=Batch.new(stuff)
 var line=Color("b6ff2e") if kind==0 else Color("35e6ff") if kind==1 else ORANGE
 for s in [-1.,1.]:
  b.rail(r.side(d,7.04*s),r.side(d,7.04*s,6.54),.47,.45,INK)
  b.rail(r.side(d,6.85*s,.13),r.side(d,6.85*s,6.44),.24,.55,line)
  for k in 3:
   b.rail(r.side(d,s*(6.27-.364*k),6.68),r.side(d,s*(6.06-.364*k),6.05),.51,.202,line)
 b.rail(r.side(d,-7.22,6.44),r.side(d,7.22,6.44),.48,.84,INK)
 b.rail(r.side(d,-7.21,5.99),r.side(d,7.21,5.99),.54,.088,line)
 if kind==2:
  for i in 28:
   for j in 2:
    b.q(r.side(d+j*.5,i*.5-7,.059),r.side(d+j*.5,i*.5-6.5,.059),r.side(d+j*.5+.5,i*.5-6.5,.059),r.side(d+j*.5+.5,i*.5-7,.059),WHITE if (i+j)%2 else INK)
 return b.make(self,false,520.)

func route(r):
 var paint=StandardMaterial3D.new()
 paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 paint.vertex_color_use_as_albedo=true
 paint.vertex_color_is_srgb=true
 paint.cull_mode=BaseMaterial3D.CULL_DISABLED
 var b=Batch.new(paint)
 for d in range(14,int(r.total)-3,12):
  var a=r.tangent(d-14.)
  var turn=absf(a.angle_to(r.tangent(d+14.)))
  if turn<.06 and not map.junction(r.flat(d),90.):continue
  var color=Color("bef148") if r.speed_at(d)>31. else Color("ffa83b")
  for s in [-1.,1.]:
   b.q(r.side(d,.6*s,.092),r.side(d+.44,.6*s,.092),r.side(d+1.29,0.,.092),r.side(d+.85,0.,.092),color)
 return b.make(self)
