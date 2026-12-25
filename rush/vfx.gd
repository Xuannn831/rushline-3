extends Node3D

const SMOKE_CAPS=[48,72,96]
const SKID_CAPS=[160,240,320]
const SPARK_CAPS=[40,64,96]
const MAX_SMOKE=96
const MAX_SKID=320
const MAX_SPARK=96
const HIDE_XFORM=Transform3D(Basis(Vector3.ZERO,Vector3.ZERO,Vector3.ZERO),Vector3(0.,-999.,0.))
const CLEAR_COL=Color(0.,0.,0.,0.)
const WORLD_AABB=AABB(Vector3(-4000.,-500.,-4000.),Vector3(8000.,1000.,8000.))

var quality:int=1
var is_setup:bool=false
var rng:=RandomNumberGenerator.new()
var elapsed:float=0.

# Tire smoke pool
var smoke_mmi:MultiMeshInstance3D=null
var smoke_mm:MultiMesh=null
var smoke_cap:int=72
var smoke_cursor:int=0
var smoke_accum:float=0.
var smoke_pos:=PackedVector3Array()
var smoke_vel:=PackedVector3Array()
var smoke_age:=PackedFloat32Array()
var smoke_life:=PackedFloat32Array()
var smoke_size:=PackedFloat32Array()
var smoke_alpha:=PackedFloat32Array()

# Ground skidmarks ring buffer
var skid_mmi:MultiMeshInstance3D=null
var skid_mm:MultiMesh=null
var skid_cap:int=240
var skid_cursor:int=0
var skid_prev:Array=[Vector3.ZERO,Vector3.ZERO]
var skid_has_prev:Array=[false,false]
var last_car_pos:=Vector3.ZERO
var has_last_car_pos:bool=false

# Exhaust nitro & backfire flames (2 pooled meshes)
var flame_nodes:Array=[]
var flame_mat:ShaderMaterial=null

# Collision & wall-scrape sparks pool
var spark_mmi:MultiMeshInstance3D=null
var spark_mm:MultiMesh=null
var spark_cap:int=64
var spark_cursor:int=0
var spark_accum:float=0.
var spark_pos:=PackedVector3Array()
var spark_vel:=PackedVector3Array()
var spark_age:=PackedFloat32Array()
var spark_life:=PackedFloat32Array()
var spark_ground:=PackedFloat32Array()
var last_impact_seq:int=0
var last_contact_high:bool=false

func setup(q:int=1)->void:
 if is_setup:
  set_quality(q)
  return
 rng.seed=421337
 _init_smoke()
 _init_skids()
 _init_flames()
 _init_sparks()
 is_setup=true
 set_quality(q)
 clear()

func set_quality(q:int)->void:
 quality=clampi(q,0,2)
 smoke_cap=SMOKE_CAPS[quality]
 skid_cap=SKID_CAPS[quality]
 spark_cap=SPARK_CAPS[quality]
 if smoke_mm:
  smoke_mm.visible_instance_count=smoke_cap
  for i in range(smoke_cap,MAX_SMOKE):
   smoke_age[i]=-1.
   smoke_mm.set_instance_transform(i,HIDE_XFORM)
   smoke_mm.set_instance_color(i,CLEAR_COL)
 if skid_mm:
  skid_mm.visible_instance_count=skid_cap
  if skid_cursor>=skid_cap:
   skid_cursor=0
  for i in range(skid_cap,MAX_SKID):
   skid_mm.set_instance_transform(i,HIDE_XFORM)
   skid_mm.set_instance_color(i,CLEAR_COL)
 if spark_mm:
  spark_mm.visible_instance_count=spark_cap
  for i in range(spark_cap,MAX_SPARK):
   spark_age[i]=-1.
   spark_mm.set_instance_transform(i,HIDE_XFORM)
   spark_mm.set_instance_color(i,CLEAR_COL)

func clear()->void:
 if not is_setup:
  return
 smoke_cursor=0
 smoke_accum=0.
 for i in MAX_SMOKE:
  smoke_age[i]=-1.
  smoke_mm.set_instance_transform(i,HIDE_XFORM)
  smoke_mm.set_instance_color(i,CLEAR_COL)
 skid_cursor=0
 skid_has_prev=[false,false]
 has_last_car_pos=false
 for i in MAX_SKID:
  skid_mm.set_instance_transform(i,HIDE_XFORM)
  skid_mm.set_instance_color(i,CLEAR_COL)
 spark_cursor=0
 spark_accum=0.
 last_contact_high=false
 for i in MAX_SPARK:
  spark_age[i]=-1.
  spark_mm.set_instance_transform(i,HIDE_XFORM)
  spark_mm.set_instance_color(i,CLEAR_COL)
 for fn in flame_nodes:
  fn.visible=false

func _init_smoke()->void:
 smoke_pos.resize(MAX_SMOKE)
 smoke_vel.resize(MAX_SMOKE)
 smoke_age.resize(MAX_SMOKE)
 smoke_life.resize(MAX_SMOKE)
 smoke_size.resize(MAX_SMOKE)
 smoke_alpha.resize(MAX_SMOKE)
 smoke_age.fill(-1.)
 var quad:=QuadMesh.new()
 quad.size=Vector2(1.,1.)
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
void vertex(){
 vec3 s=vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
 MODELVIEW_MATRIX=mat4(
  vec4(s.x,0.0,0.0,0.0),
  vec4(0.0,s.y,0.0,0.0),
  vec4(0.0,0.0,s.z,0.0),
  VIEW_MATRIX*MODEL_MATRIX[3]
 );
}
void fragment(){
 vec2 p=(UV-0.5)*2.0;
 float r2=dot(p,p);
 float soft=exp(-r2*3.4)*(1.0-smoothstep(0.20,1.0,sqrt(r2)));
 float wisp=0.84+0.16*sin(p.x*5.0+p.y*4.0);
 ALBEDO=COLOR.rgb;
 ALPHA=clamp(soft*wisp*COLOR.a,0.0,0.78);
}"""
 var mat:=ShaderMaterial.new()
 mat.shader=sh
 quad.material=mat
 smoke_mm=MultiMesh.new()
 smoke_mm.transform_format=MultiMesh.TRANSFORM_3D
 smoke_mm.use_colors=true
 smoke_mm.mesh=quad
 smoke_mm.instance_count=MAX_SMOKE
 smoke_mmi=MultiMeshInstance3D.new()
 smoke_mmi.multimesh=smoke_mm
 smoke_mmi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 smoke_mmi.custom_aabb=WORLD_AABB
 add_child(smoke_mmi)

func _build_skid_mesh()->ArrayMesh:
 var pts:=PackedVector3Array([
  Vector3(-.5,0.,0.),Vector3(.5,0.,0.),Vector3(.5,0.,1.),
  Vector3(.5,0.,1.),Vector3(-.5,0.,1.),Vector3(-.5,0.,0.)
 ])
 var nrm:=PackedVector3Array()
 nrm.resize(6)
 nrm.fill(Vector3.UP)
 var uvs:=PackedVector2Array([
  Vector2(0.,0.),Vector2(1.,0.),Vector2(1.,1.),
  Vector2(1.,1.),Vector2(0.,1.),Vector2(0.,0.)
 ])
 var arr:=[]
 arr.resize(Mesh.ARRAY_MAX)
 arr[Mesh.ARRAY_VERTEX]=pts
 arr[Mesh.ARRAY_NORMAL]=nrm
 arr[Mesh.ARRAY_TEX_UV]=uvs
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
void fragment(){
 float edge=smoothstep(0.0,0.22,UV.x)*(1.0-smoothstep(0.78,1.0,UV.x));
 float tread=0.84+0.16*sin(UV.x*25.1327);
 ALBEDO=COLOR.rgb;
 ALPHA=clamp(edge*tread*COLOR.a,0.0,0.72);
}"""
 var mat:=ShaderMaterial.new()
 mat.shader=sh
 mesh.surface_set_material(0,mat)
 return mesh

func _init_skids()->void:
 skid_mm=MultiMesh.new()
 skid_mm.transform_format=MultiMesh.TRANSFORM_3D
 skid_mm.use_colors=true
 skid_mm.mesh=_build_skid_mesh()
 skid_mm.instance_count=MAX_SKID
 skid_mmi=MultiMeshInstance3D.new()
 skid_mmi.multimesh=skid_mm
 skid_mmi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 skid_mmi.custom_aabb=WORLD_AABB
 add_child(skid_mmi)

func _build_flame_mesh()->ArrayMesh:
 var pts:=PackedVector3Array()
 var nrm:=PackedVector3Array()
 var uvs:=PackedVector2Array()
 # 3 crossed longitudinal tapered fins along +Z (pointing out tailpipe)
 for fin in 3:
  var ang=PI*float(fin)/3.
  var dir=Vector3(cos(ang),sin(ang),0.)
  var w0=.095
  var w1=.022
  var n=Vector3(-dir.y,dir.x,0.)
  var a=-dir*w0
  var b=dir*w0
  var c=dir*w1+Vector3(0.,0.,1.)
  var d=-dir*w1+Vector3(0.,0.,1.)
  pts.append_array(PackedVector3Array([a,b,c,c,d,a]))
  for _k in 6:nrm.append(n)
  uvs.append_array(PackedVector2Array([
   Vector2(0.,0.),Vector2(1.,0.),Vector2(1.,1.),
   Vector2(1.,1.),Vector2(0.,1.),Vector2(0.,0.)
  ]))
 var arr:=[]
 arr.resize(Mesh.ARRAY_MAX)
 arr[Mesh.ARRAY_VERTEX]=pts
 arr[Mesh.ARRAY_NORMAL]=nrm
 arr[Mesh.ARRAY_TEX_UV]=uvs
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
 return mesh

func _init_flames()->void:
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_add;
uniform float boost_amt=0.0;
uniform float backfire_amt=0.0;
uniform float flicker=0.0;
void fragment(){
 float z=clamp(UV.y,0.0,1.0);
 float x=abs(UV.x-0.5)*2.0;
 float width_t=max(0.10,1.0-z*0.76);
 float shape=1.0-smoothstep(0.0,1.0,x/width_t);
 float along=smoothstep(0.0,0.07,z)*pow(1.0-z,1.1);
 float wave=0.80+0.20*sin(z*18.0-flicker*44.0);
 float intensity=shape*along*wave;
 vec3 nitro_col=mix(vec3(0.90,0.99,1.0),vec3(0.06,0.68,1.0),smoothstep(0.08,0.72,z));
 vec3 fire_col=mix(vec3(1.0,0.96,0.74),vec3(1.0,0.34,0.04),smoothstep(0.10,0.78,z));
 float bf_w=clamp(backfire_amt/max(0.001,backfire_amt+boost_amt*0.75),0.0,1.0);
 vec3 col=mix(nitro_col,fire_col,bf_w);
 float power=clamp(max(boost_amt,backfire_amt*1.2),0.0,1.0);
 ALBEDO=col*(1.30+0.65*(1.0-z));
 ALPHA=clamp(intensity*power*1.4,0.0,0.96);
}"""
 flame_mat=ShaderMaterial.new()
 flame_mat.shader=sh
 var mesh:=_build_flame_mesh()
 mesh.surface_set_material(0,flame_mat)
 flame_nodes.clear()
 for _i in 2:
  var mi:=MeshInstance3D.new()
  mi.mesh=mesh
  mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  mi.visible=false
  add_child(mi)
  flame_nodes.append(mi)

func _build_spark_mesh()->ArrayMesh:
 var pts:=PackedVector3Array()
 var nrm:=PackedVector3Array()
 var uvs:=PackedVector2Array()
 for fin in 2:
  var d=Vector3(1.,0.,0.) if fin==0 else Vector3(0.,1.,0.)
  var n=Vector3(0.,1.,0.) if fin==0 else Vector3(1.,0.,0.)
  var w=.034
  var a=-d*w
  var b=d*w
  var c=d*w+Vector3(0.,0.,1.)
  var e=-d*w+Vector3(0.,0.,1.)
  pts.append_array(PackedVector3Array([a,b,c,c,e,a]))
  for _k in 6:nrm.append(n)
  uvs.append_array(PackedVector2Array([
   Vector2(0.,0.),Vector2(1.,0.),Vector2(1.,1.),
   Vector2(1.,1.),Vector2(0.,1.),Vector2(0.,0.)
  ]))
 var arr:=[]
 arr.resize(Mesh.ARRAY_MAX)
 arr[Mesh.ARRAY_VERTEX]=pts
 arr[Mesh.ARRAY_NORMAL]=nrm
 arr[Mesh.ARRAY_TEX_UV]=uvs
 var mesh:=ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_add;
void fragment(){
 float across=1.0-abs(UV.x-0.5)*2.0;
 float along=smoothstep(0.0,0.18,UV.y)*(1.0-smoothstep(0.32,1.0,UV.y));
 float core=pow(max(0.0,across),1.5)*along;
 ALBEDO=mix(COLOR.rgb,vec3(1.0,0.98,0.88),core*0.65)*1.55;
 ALPHA=clamp(core*COLOR.a,0.0,1.0);
}"""
 var mat:=ShaderMaterial.new()
 mat.shader=sh
 mesh.surface_set_material(0,mat)
 return mesh

func _init_sparks()->void:
 spark_pos.resize(MAX_SPARK)
 spark_vel.resize(MAX_SPARK)
 spark_age.resize(MAX_SPARK)
 spark_life.resize(MAX_SPARK)
 spark_ground.resize(MAX_SPARK)
 spark_age.fill(-1.)
 spark_mm=MultiMesh.new()
 spark_mm.transform_format=MultiMesh.TRANSFORM_3D
 spark_mm.use_colors=true
 spark_mm.mesh=_build_spark_mesh()
 spark_mm.instance_count=MAX_SPARK
 spark_mmi=MultiMeshInstance3D.new()
 spark_mmi.multimesh=spark_mm
 spark_mmi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 spark_mmi.custom_aabb=WORLD_AABB
 add_child(spark_mmi)

func _prop(obj,key:String,fallback:float)->float:
 var val=obj.get(key)
 return float(val) if val!=null else fallback

func _prop_bool(obj,key:String,fallback:bool)->bool:
 var val=obj.get(key)
 return bool(val) if val!=null else fallback

func _spawn_smoke(world_pos:Vector3,base_vel:Vector3,slip_val:float)->void:
 var i=smoke_cursor
 smoke_cursor=(smoke_cursor+1)%smoke_cap
 smoke_pos[i]=world_pos+Vector3(rng.randf_range(-.16,.16),.08,rng.randf_range(-.16,.16))
 smoke_vel[i]=base_vel*.16+Vector3(rng.randf_range(-.9,.9),rng.randf_range(.75,1.65),rng.randf_range(-.9,.9))
 smoke_age[i]=0.
 smoke_life[i]=rng.randf_range(.52,.88)
 smoke_size[i]=rng.randf_range(.42,.62)+slip_val*.28
 smoke_alpha[i]=clampf(.22+slip_val*.34,.18,.52)

func _emit_skid(wheel_idx:int,world_pos:Vector3,intensity:float)->void:
 var p:=Vector3(world_pos.x,world_pos.y+.05,world_pos.z)
 if not skid_has_prev[wheel_idx]:
  skid_prev[wheel_idx]=p
  skid_has_prev[wheel_idx]=true
  return
 var prev:Vector3=skid_prev[wheel_idx]
 var delta:=p-prev
 var dist:=delta.length()
 if dist>6.5:
  skid_prev[wheel_idx]=p
  return
 if dist<.42:
  return
 var fwd:=delta/dist
 var right:=Vector3.UP.cross(fwd)
 if right.length_squared()<.0001:
  right=Vector3.RIGHT
 else:
  right=right.normalized()
 var up:=fwd.cross(right).normalized()
 var tire_w:=.29
 var basis:=Basis(right*tire_w,up,fwd*(dist+.06))
 var i=skid_cursor
 skid_cursor=(skid_cursor+1)%skid_cap
 skid_mm.set_instance_transform(i,Transform3D(basis,prev))
 var alpha:=clampf(.24+intensity*.44,.22,.68)
 skid_mm.set_instance_color(i,Color(.04,.045,.055,alpha))
 skid_prev[wheel_idx]=p

func _spawn_spark(origin:Vector3,vel:Vector3,ground_y:float)->void:
 var i=spark_cursor
 spark_cursor=(spark_cursor+1)%spark_cap
 spark_pos[i]=origin
 spark_vel[i]=vel
 spark_age[i]=0.
 spark_life[i]=rng.randf_range(.18,.44)
 spark_ground[i]=ground_y

func _spark_burst(origin:Vector3,car_vel:Vector3,rebound_dir:Vector3,ground_y:float,count:int,strength:float)->void:
 for _k in count:
  var spread:=Vector3(rng.randf_range(-1.,1.),rng.randf_range(.15,1.25),rng.randf_range(-1.,1.))
  var vel:=car_vel*rng.randf_range(.25,.65)+rebound_dir*(3.5+strength*9.5)+spread*(2.5+strength*5.5)
  _spawn_spark(origin+Vector3(rng.randf_range(-.18,.18),rng.randf_range(-.12,.18),rng.randf_range(-.3,.3)),vel,ground_y)

func update(dt:float,car_node,c)->void:
 if not is_setup:
  setup(quality)
 var step_dt=clampf(dt,0.,.05)
 elapsed+=step_dt

 if car_node==null or c==null or not is_instance_valid(car_node):
  for fn in flame_nodes:
   fn.visible=false
  skid_has_prev=[false,false]
  has_last_car_pos=false
  _step_smoke(step_dt)
  _step_sparks(step_dt)
  return

 var car_xf:Transform3D=car_node.global_transform if car_node.is_inside_tree() else car_node.transform
 var car_pos:Vector3=car_xf.origin
 if has_last_car_pos and car_pos.distance_squared_to(last_car_pos)>144.:
  skid_has_prev=[false,false]
 last_car_pos=car_pos
 has_last_car_pos=true

 var speed:=absf(float(c.v))
 var slip:=float(c.slip)
 var airborne:=_prop_bool(c,"airborne",false)
 var fwd_world:Vector3=-car_xf.basis.z
 var right_world:Vector3=car_xf.basis.x
 var car_vel:=fwd_world*float(c.v)

 # Rear wheel world positions
 var rear_locals:Array=car_node.get_rear_wheel_positions() if car_node.has_method("get_rear_wheel_positions") else [Vector3(-.88,.02,1.35),Vector3(.88,.02,1.35)]
 var rear_worlds:Array=[]
 for rl in rear_locals:
  var wp:Vector3=car_xf*rl
  wp.y=float(c.height)
  rear_worlds.append(wp)

 # 1. Tire Smoke emission
 if not airborne and slip>.16 and speed>5.:
  var rate:float=[18.,28.,40.][quality]*clampf((slip-.14)*1.9,.25,1.35)
  smoke_accum+=step_dt*rate
  while smoke_accum>=1.:
   smoke_accum-=1.
   for wp in rear_worlds:
    _spawn_smoke(wp,car_vel,slip)
 else:
  smoke_accum=minf(smoke_accum,.5)

 # 2. Ground Skidmarks emission
 var braking_hard:bool=bool(c.brake) and speed>18.
 if not airborne and speed>3. and (slip>.28 or braking_hard):
  var skid_str:=clampf(maxf((slip-.24)*1.6,.55 if braking_hard else 0.),.25,1.)
  for wi in mini(2,rear_worlds.size()):
   _emit_skid(wi,rear_worlds[wi],skid_str)
 else:
  skid_has_prev=[false,false]

 # 3. Exhaust Nitro & Backfire Flames
 var boost_val:=clampf(float(c.boost),0.,1.)
 var bf_val:=clampf(_prop(c,"backfire_pulse",0.),0.,1.)
 var show_flames:bool=boost_val>.05 or bf_val>.05
 if show_flames:
  flame_mat.set_shader_parameter("boost_amt",boost_val)
  flame_mat.set_shader_parameter("backfire_amt",bf_val)
  flame_mat.set_shader_parameter("flicker",elapsed)
  var ex_locals:Array=car_node.get_exhaust_positions() if car_node.has_method("get_exhaust_positions") else [Vector3(-.45,.32,2.35),Vector3(.45,.32,2.35)]
  var flick:=.85+.30*absf(sin(elapsed*58.))
  var len_z:=maxf(boost_val*1.28,bf_val*1.12)*flick
  var rad_xy:=(.90+.38*maxf(boost_val,bf_val*1.25))*(.92+.16*sin(elapsed*73.))
  var fbasis:=Basis(car_xf.basis.x*rad_xy,car_xf.basis.y*rad_xy,car_xf.basis.z*maxf(.22,len_z))
  for fi in mini(flame_nodes.size(),ex_locals.size()):
   var fn:MeshInstance3D=flame_nodes[fi]
   fn.visible=true
   var ex_pt:Vector3=ex_locals[fi]
   var fxf:=Transform3D(fbasis,car_xf*ex_pt)
   if fn.is_inside_tree():
    fn.global_transform=fxf
   else:
    fn.transform=fxf
 else:
  for fn in flame_nodes:
   fn.visible=false

 # 4. Collision & Wall-Scrape Sparks
 var w_v=car_node.get("width")
 var h_v=car_node.get("half")
 var car_w:float=float(w_v) if w_v!=null else .98
 var car_half:float=float(h_v) if h_v!=null else 2.3
 var scrape:=_prop(c,"scrape_intensity",0.)
 if scrape>.05:
  var sside:=_prop(c,"scrape_side",1.)
  if absf(sside)<.1:sside=1.
  var srate:float=[22.,38.,56.][quality]*clampf(scrape,.2,1.2)
  spark_accum+=step_dt*srate
  while spark_accum>=1.:
   spark_accum-=1.
   var local_pt:=Vector3(sside*car_w,.34,rng.randf_range(-car_half*.55,car_half*.65))
   var origin:Vector3=car_xf*local_pt
   var rebound:Vector3=(-right_world*sside*.7+Vector3.UP*.45).normalized()
   var svel:=-fwd_world*maxf(4.,speed*.42)+rebound*rng.randf_range(2.5,6.5)+Vector3(rng.randf_range(-1.5,1.5),rng.randf_range(.5,2.5),rng.randf_range(-1.5,1.5))
   _spawn_spark(origin,svel,float(c.height)+.04)
 else:
  spark_accum=minf(spark_accum,.5)

 var seq_v=c.get("impact_seq")
 var trigger_impact:bool=false
 var imp_strength:=.6
 var imp_side:=1.
 if seq_v!=null:
  var seq:=int(seq_v)
  if seq!=last_impact_seq:
   last_impact_seq=seq
   if seq>0:
    trigger_impact=true
    imp_strength=clampf(_prop(c,"impact_strength",.6),.2,1.)
    imp_side=_prop(c,"impact_side",1.)
 else:
  var contact_high:bool=float(c.contact)>.25
  if contact_high and not last_contact_high:
   trigger_impact=true
   imp_strength=clampf(speed/55.,.3,1.)
   imp_side=1. if float(c.lateral)>=0. else -1.
  last_contact_high=contact_high

 if trigger_impact:
  if absf(imp_side)<.1:imp_side=1.
  var origin:Vector3=car_xf*Vector3(imp_side*car_w,.40,-car_half*.35)
  var rebound:Vector3=(-right_world*imp_side*.85+Vector3.UP*.55).normalized()
  var burst_n:int=roundi(lerpf(8.,[14.,20.,26.][quality],imp_strength))
  _spark_burst(origin,car_vel,rebound,float(c.height)+.04,burst_n,imp_strength)

 _step_smoke(step_dt)
 _step_sparks(step_dt)

func _step_smoke(dt:float)->void:
 for i in smoke_cap:
  var age:=smoke_age[i]
  if age<0.:
   continue
  age+=dt
  var life:=smoke_life[i]
  if age>=life:
   smoke_age[i]=-1.
   smoke_mm.set_instance_transform(i,HIDE_XFORM)
   smoke_mm.set_instance_color(i,CLEAR_COL)
   continue
  smoke_age[i]=age
  var t:=age/life
  var p:=smoke_pos[i]+smoke_vel[i]*dt
  smoke_vel[i]*=maxf(0.,1.-dt*2.4)
  smoke_vel[i].y+=dt*.45
  smoke_pos[i]=p
  var sz:=smoke_size[i]*(1.+t*2.8)
  var a:=smoke_alpha[i]*sin(minf(1.,t*4.5)*PI*.5)*pow(1.-t,1.35)
  smoke_mm.set_instance_transform(i,Transform3D(Basis.from_scale(Vector3(sz,sz,sz)),p))
  smoke_mm.set_instance_color(i,Color(.84,.86,.90,a))

func _step_sparks(dt:float)->void:
 for i in spark_cap:
  var age:=spark_age[i]
  if age<0.:
   continue
  age+=dt
  var life:=spark_life[i]
  if age>=life:
   spark_age[i]=-1.
   spark_mm.set_instance_transform(i,HIDE_XFORM)
   spark_mm.set_instance_color(i,CLEAR_COL)
   continue
  spark_age[i]=age
  var v:=spark_vel[i]
  v.y-=17.5*dt
  var p:=spark_pos[i]+v*dt
  var gy:=spark_ground[i]
  if p.y<gy:
   p.y=gy
   v.y=absf(v.y)*.42
   v.x*=.78
   v.z*=.78
  spark_pos[i]=p
  spark_vel[i]=v
  var t:=age/life
  var spd:=v.length()
  var dir:=v/maxf(.001,spd)
  var up:=Vector3.UP if absf(dir.y)<.98 else Vector3.RIGHT
  var right:=up.cross(dir).normalized()
  up=dir.cross(right).normalized()
  var streak_len:=clampf(spd*.055,.16,1.15)*(1.-t*.4)
  var thickness:=lerpf(1.1,.45,t)
  var b:=Basis(right*thickness,up*thickness,dir*streak_len)
  spark_mm.set_instance_transform(i,Transform3D(b,p-dir*streak_len*.5))
  var col:=Color(1.,lerpf(.90,.36,t),lerpf(.48,.05,t),1.-t*t)
  spark_mm.set_instance_color(i,col)
