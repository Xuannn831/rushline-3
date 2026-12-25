extends Node3D
const Drive=preload("res://dynamics.gd")
const Vehicle=preload("res://vehicle.gd")
const Roads=preload("res://roads.gd")
const Island=preload("res://island.gd")
const Motor=preload("res://motor.gd")
const HUD=preload("res://hud.gd")
const Progression=preload("res://progression.gd")
const Traffic=preload("res://traffic.gd")
const Skills=preload("res://skills.gd")
const VFX=preload("res://vfx.gd")
const SAVE="user://azure.ini"
const PAINTS=["ff5715","df1536","1fbddb","bcdd30","315edb","e5edf1","6f37b3","313948"]
const ASSIST=["手动操控","转向稳定","稳定 + 入弯辅助"]
const QUALITY=["流畅","均衡","精细"]
const FEEL=["柔和","标准","灵敏"]
const TIME_MODES=["晴天","日落","夜晚"]
const CAM_MODES=["近距跟车","远距跟车","引擎盖","保险杠"]
const SPEED_FEEL=["柔和","标准","强烈"]
const TRAFFIC_DENSITY=["关闭","轻松","标准","繁忙"]
const GEAR_MODES=["自动挡 AT","手动挡 MT"]
const CAM_CYCLE=[0,2,3,1]
const TIME_CYCLE=[1,0,2]
var map=Roads.new()
var c=Drive.new(map)
var island=Island.new()
var engine_sound=Motor.new()
var prog=Progression.new()
var traffic=Traffic.new()
var skills=Skills.new()
var vfx=VFX.new()
var camera=Camera3D.new()
var hud=HUD.new()
var cfg=ConfigFile.new()
var car
var state="home"
var from_state="home"
var row=0
var model=0
var paints=[0,1,2,3,4,5]
var show_model=0
var show_paint=0
var garage_tab:int=0
var garage_row:int=0
var starter_idx:int=0
var quality=1
var day=false
var time_mode:int=1
var volume=7
var hood=false
var cam_mode:int=0
var manual_gear:bool=false
var speed_feel:int=1
var traffic_density:int=2
var assist=1
var feel=1
var fullscreen=false
var t=0.
var orbit=0.
var yaw=-PI*.5
var snap=true
var cam_lag:float=0.
var cam_lag_v:float=0.
var cam_roll:float=0.
var cam_dip:float=0.
var cam_punch:Vector3=Vector3.ZERO
var cam_punch_v:Vector3=Vector3.ZERO
var _cam_impact_seq:int=0
var hitstop_timer:float=0.
var text=""
var msgtime=0.
var remind=0.
var zone_cd=0.
var free_gates=[]
var trap_i=-1
var trap_dist=0.
var count=0.
var elapsed=0.
var time_penalty=0.
var event=-1
var contest=false
var active_type=false
var arrows
var selected=0
var track
var gate=0
var gate_node
var second_gate
var distance=0.
var wrong=false
var rank_pos=1
var racers=[]
var pb=false
var old=0.
var peak=0.
var skill=0
var last_reward:Dictionary={}
var slow=0.
var interval=0.
var resolution_scale=1.
var frame_times=PackedInt32Array()
var last_frame=0
var fps_avg=0
var fps_low=0
var frame_sum=0
var in_test=false
var touch_ui=false
var touch_points={}
var _touch_steer=0.
var _touch_gas=false
var _touch_brake=false
var _touch_hand=false
var _touch_nos=false

func _ready():
 get_tree().auto_accept_quit=false
 Engine.max_fps=30
 touch_ui=DisplayServer.is_touchscreen_available() and not in_test
 cfg.load(SAVE)
 for k in ["quality","assist","feel","model","day","volume","skill","fullscreen","hood","paints"]:
  set(k,cfg.get_value("player",k,get(k)))
 if cfg.has_section_key("player","time_mode"):
  time_mode=clampi(int(cfg.get_value("player","time_mode",1)),0,2)
  day=time_mode==0
 else:
  time_mode=0 if day else 1
 if cfg.has_section_key("player","cam_mode"):
  cam_mode=clampi(int(cfg.get_value("player","cam_mode",0)),0,3)
  hood=cam_mode==2
 else:
  cam_mode=2 if hood else 0
 manual_gear=bool(cfg.get_value("player","manual_gear",false))
 speed_feel=clampi(int(cfg.get_value("player","speed_feel",1)),0,2)
 traffic_density=clampi(int(cfg.get_value("player","traffic_density",2)),0,3)
 prog.load_from(cfg)
 if in_test:
  prog.starter_picked=true
  prog.sandbox=true
 elif prog.starter_picked and not prog.is_unlocked(model):
  for i in Progression.CAR_COUNT:
   if prog.is_unlocked(i):
    model=i
    break
 add_child(island)
 island.setup(map)
 for a in map.traps:free_gates.append(island.gate(map.roads[a[0]],a[1],1))
 for z in map.drift_zones:
  free_gates.append(island.gate(map.roads[z.road],z.start_d,3))
  free_gates.append(island.gate(map.roads[z.road],z.end_d,3))
 for z in map.speed_zones:
  free_gates.append(island.gate(map.roads[z.road],z.start_d,4))
  free_gates.append(island.gate(map.roads[z.road],z.end_d,4))
 add_child(vfx)
 vfx.setup(quality)
 add_child(traffic)
 traffic.setup(map,pano())
 traffic.set_density(traffic_density)
 traffic.set_light(time_mode,pano())
 if in_test:
  traffic.set_active(false)
 skills.setup(map,prog)
 add_child(engine_sound)
 add_child(camera)
 camera.near=.09
 camera.far=4400
 get_window().size_changed.connect(set_quality)
 set_quality()
 set_light()
 if fullscreen:set_full()
 apply_car_tune()
 tune()
 show_car(model,paints[model])
 var layer=CanvasLayer.new()
 add_child(layer)
 hud.g=self
 layer.add_child(hud)
 hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 camera_update(0.)

func save_settings():
 day=time_mode==0
 hood=cam_mode==2
 for k in ["quality","assist","feel","model","day","volume","skill","fullscreen","hood","paints","time_mode","cam_mode","manual_gear","speed_feel","traffic_density"]:
  cfg.set_value("player",k,get(k))
 prog.save_to(cfg)
 if cfg.save(SAVE)!=OK:message("无法写入本机存档")

func set_full():
 if DisplayServer.get_name()=="headless" or OS.has_feature("web"):return
 DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
 if not fullscreen:
  get_window().size=Vector2i(1280,720)
  get_window().move_to_center()

func set_quality():
 island.change(quality)
 vfx.set_quality(quality)
 if car:car.set_headlight_quality(quality)
 var web_cap=.85 if OS.has_feature("web") else 1.
 resolution_scale=minf(web_cap,720./maxf(720.,get_window().size.y))*[.8,1.,1.][quality]
 slow=0.
 get_viewport().scaling_3d_scale=resolution_scale
 get_viewport().msaa_3d=Viewport.MSAA_2X if (quality==2 and not OS.has_feature("web")) else Viewport.MSAA_DISABLED

func tune():
 c.assist=assist
 c.sensitivity=[.71,1.,1.34][feel]
 c.manual_gear=manual_gear

func apply_car_tune():
 c.model=model
 c.manual_gear=manual_gear
 c.apply_tune(prog.effective_stats(model))

func pano():
 return island.SUNNY if time_mode==0 else island.SUNSET

func set_light():
 day=time_mode==0
 island.light(time_mode)
 var sky_tex=pano()
 if car:car.set_time_mode(time_mode,sky_tex)
 traffic.set_light(time_mode,sky_tex)
 for b in racers:b.mesh.set_time_mode(time_mode,sky_tex)

func show_car(id,col):
 if car:
  car.visible=false
  car.queue_free()
 show_model=id
 show_paint=col
 car=Vehicle.new()
 add_child(car)
 car.setup(id,PAINTS[col],pano(),false,prog.get_visual_cfg(id))
 car.set_headlight_quality(quality)
 car.set_time_mode(time_mode,pano())
 sync_car()

func sync_car():
 car.position=c.location()+Vector3.UP*.04
 var vis_slip=c.slide*.56 if state=="drive" else 0.
 car.rotation=Vector3(atan(c.grade),-(c.heading+vis_slip)-PI*.5,0.)
 if state not in ["home","garage","starter"]:car.drive(c)

func message(s,sec=2.2):
 text=s
 msgtime=sec

func _clear_touch():
 touch_points.clear()
 _touch_steer=0.
 _touch_gas=false
 _touch_brake=false
 _touch_hand=false
 _touch_nos=false

func change(s):
 state=s
 last_frame=0
 row=0
 snap=true
 hitstop_timer=0.
 _clear_touch()
 Engine.max_fps=60 if state=="drive" else 30
 var hide_mouse=s=="drive" and not touch_ui and not OS.has_feature("web")
 Input.mouse_mode=Input.MOUSE_MODE_HIDDEN if hide_mouse else Input.MOUSE_MODE_VISIBLE
 if s=="drive":remind=5.2
 if s=="garage":
  orbit=0.
  garage_tab=0
  garage_row=0
  show_car(model,paints[model])
 if s=="starter":
  orbit=0.
  starter_idx=0
  var sid=Progression.STARTERS[starter_idx]
  show_car(sid,paints[sid])
 if s=="home":
  remove_event()
  vfx.clear()
  skills.reset_chain()
  c.reset(map.roads[0],map.START)
  c.nitro=1.
  show_car(model,paints[model])
 if s=="events":row=selected
 if s=="settings":row=0

func sub(s):
 from_state=state
 change(s)

func resume():
 if state=="home" and not prog.starter_picked and not prog.sandbox:
  change("starter")
  return
 change("drive")

func back():
 if state=="drive":change("pause")
 elif state=="pause":resume()
 elif state=="finish":free_drive()
 elif state=="starter":change("home")
 elif state=="home":row=hud.items().size()-1
 else:
  if state=="events":contest=active_type
  if state=="garage":show_car(model,paints[model])
  change(from_state)

func free_drive():
 remove_event()
 vfx.clear()
 skills.reset_chain()
 c.reset(c.near[0],c.near[1],1 if c.forward().dot(c.near[4])>=0 else -1)
 c.nitro=1.
 traffic.reset_around(c.pos)
 resume()

func fast_travel(i):
 remove_event()
 vfx.clear()
 skills.reset_chain()
 var a=map.destinations[i]
 c.reset(map.roads[a[0]],a[1])
 c.nitro=1.
 traffic.reset_around(c.pos)
 resume()
 message(map.NAMES[a[0]]+"   /   自由驾驶")

func reset_car():
 vfx.clear()
 skills.reset_chain()
 if event>=0:
  if count>0:return
  c.reset(track,maxf(0.,distance-5.))
  time_penalty+=2.
  message("返回赛道   +2.00 秒")
 else:
  var r=c.near
  c.reset(r[0],r[1],1 if c.forward().dot(r[4])>=0 else -1)
  message("车辆已复位")
 snap=true

func remove_event():
 if arrows:arrows.queue_free()
 arrows=null
 if gate_node:gate_node.queue_free()
 if second_gate:second_gate.queue_free()
 gate_node=null
 second_gate=null
 for b in racers:b.mesh.queue_free()
 racers.clear()
 for item in free_gates:
  if item:item.visible=true
 event=-1
 track=null
 wrong=false
 count=0.
 trap_i=-1
 msgtime=0.

func next_gate():
 if gate_node:gate_node.queue_free()
 gate_node=second_gate
 if not gate_node:gate_node=island.gate(track,track.gates[gate],2 if gate==track.gates.size()-1 else 0)
 second_gate=null
 if gate+1<track.gates.size():second_gate=island.gate(track,track.gates[gate+1],2 if gate+2==track.gates.size() else 0)

func record_key(i,b):
 return ("grid" if b else "solo")+str(i)

func record(i,b):
 return cfg.get_value("times",record_key(i,b),0.)

func start(i):
 if not prog.starter_picked and not prog.sandbox:
  change("starter")
  return
 remove_event()
 vfx.clear()
 skills.reset_chain()
 for item in free_gates:
  if item:item.visible=false
 event=i
 active_type=contest
 selected=i
 track=map.courses[i]
 if i>0:arrows=island.route(track)
 c.reset(track,0.)
 c.nitro=1.
 gate=0
 distance=0.
 elapsed=0.
 count=3.
 time_penalty=0.
 rank_pos=5 if contest else 1
 peak=0.
 last_reward={}
 fps_avg=0
 fps_low=0
 frame_sum=0
 frame_times.clear()
 old=record(i,contest)
 next_gate()
 if contest:
  for j in 4:
   var id=(model+1+j)%6
   var mesh=Vehicle.new()
   add_child(mesh)
   mesh.setup(id,Drive.COLORS[id],pano(),true)
   mesh.set_time_mode(time_mode,pano())
   var b={"mesh":mesh,"d":8.+j*6.7,"v":0.,"id":id,"lane":[-3.37,3.58,-3.55,3.5][j],"pace":[.925,.99,.96,1.02][j]*[.90,1.,1.11][skill],"cool":0.}
   racers.append(b)
   bot_position(b,0.)
 change("drive")
 remind=0.

func bot_position(b,h):
 var d=b.d
 var mesh=b.mesh
 mesh.position=track.side(d,b.lane+sin(.021*d+b.id)*.48,.04)
 mesh.rotation=Vector3(atan(track.slope(d)),-track.tangent(d).angle()-PI*.5,0.)
 for w in mesh.wheels:w.rotation.x-=h*b.v/.355

func run_field(h):
 rank_pos=1
 for b in racers:
  if b.d<track.total:
   var cfg_b=Drive.SPEC[b.id]
   var limit=minf(cfg_b[6]/3.6,track.speed_at(b.d))*b.pace
   var power=minf(cfg_b[3],cfg_b[4]/maxf(1.,b.v))*b.pace
   if event==0:
    limit=cfg_b[6]/3.6*b.pace
    if elapsed<2.1:power+=3.
   var brake=b.v>limit
   b.v=move_toward(b.v,limit,h*(12. if brake else maxf(1.,power-.00038*b.v*b.v)))
   b.mesh.mat.set_shader_parameter("brake",1. if brake else 0.)
   b.d+=b.v*h
   bot_position(b,h)
   b.cool=maxf(0.,b.cool-h)
   if b.d>=track.total:b.mesh.visible=false
   elif absf(b.d-distance)<4.5 and b.cool<=0. and b.mesh.position.distance_to(c.location())<2.38:
    var b_pos=Vector2(b.mesh.position.x,b.mesh.position.z)
    var b_vel=track.tangent(b.d)*b.v
    var imp=c.apply_car_impact(b_pos,b_vel,.95)
    b.v=maxf(4.,b.v*(1.-.18*imp)+.3)
    b.cool=1.1
    if c.hitstop_req>0.:
     if not in_test:hitstop_timer=maxf(hitstop_timer,c.hitstop_req)
     c.hitstop_req=0.
  if b.d>=distance:rank_pos+=1

func finish():
 if frame_times.size()>=30:
  frame_times.sort()
  fps_avg=roundi(1000000.*frame_times.size()/maxf(1.,frame_sum))
  fps_low=roundi(1000000./maxf(1.,frame_times[ceili(frame_times.size()*.99)-1]))
 var total=elapsed+time_penalty
 pb=old<=0. or old>total
 if pb:
  cfg.set_value("times",record_key(event,contest),total)
 last_reward=prog.race_reward(event,contest,rank_pos,pb,skill)
 save_settings()
 if not prog.sandbox and int(last_reward.get("cr",0))>0:
  engine_sound.play_ui("bank")
 change("finish")

func check_event(prev,h):
 elapsed+=h
 peak=maxf(peak,c.v*3.6)
 distance=track.progress(c.pos,gate)
 var pass_gate=track.passed(track.gates[gate],prev,c.pos)
 if pass_gate:
  gate+=1
  if gate==track.gates.size():
   distance=track.total
   if contest:run_field(h)
   finish()
   return
  next_gate()
 var diff=track.flat(distance)-c.pos
 wrong=diff.length()>13. or (c.v>3 and c.forward().dot(track.tangent(distance))<-.15)
 if contest:run_field(h)

func scan_traps(prev,h):
 zone_cd=maxf(0.,zone_cd-h)
 trap_i=-1
 for j in map.traps.size():
  var a=map.traps[j]
  var r=map.roads[a[0]]
  var d=a[1]
  if zone_cd<=0. and (r.passed(d,prev,c.pos) or r.passed(d,c.pos,prev)):
   var speed=roundi(absf(c.v)*3.6)
   zone_cd=3.
   var best=cfg.get_value("traps",str(j),0)
   if speed>best:
    cfg.set_value("traps",str(j),speed)
   skills.record_speed_trap(j,speed)
   for ev in skills.pop_audio():engine_sound.play_ui(ev)
   save_settings()
  elif c.near[0]==r and absf(d-c.near[1])<295 and (d-c.near[1])*c.forward().dot(c.near[4])>0:
   trap_i=j
   trap_dist=absf(d-c.near[1])

func drive_step(h,x,gas,stop,hand,nos):
 if count>0:
  count=maxf(0.,count-h)
  if count<=0:message("出发！",.74)
  return
 var prev=c.pos
 c.step(h,x,gas,stop,hand,nos,event==0)
 if c.hitstop_req>0.:
  if not in_test:hitstop_timer=maxf(hitstop_timer,c.hitstop_req)
  c.hitstop_req=0.
 if event>=0:
  check_event(prev,h)
  if state!="drive":return
 else:
  scan_traps(prev,h)
 var t_res=traffic.step(h,c,event<0 and count<=0.)
 if t_res.drafting and c.v>10.:
  var eff=prog.effective_stats(model)
  var vmax_draft=float(eff.top_speed)/3.6+11.
  c.v=minf(c.v+float(t_res.draft_boost)*3.8*h,vmax_draft)
 if float(t_res.whoosh)>.1:
  engine_sound.play_whoosh(float(t_res.whoosh))
 var sk_res=skills.step(h,c,t_res,prev,time_mode==2,event>=0)
 for ev in skills.pop_audio():engine_sound.play_ui(ev)
 if (sk_res.banked or not sk_res.zone_completed.is_empty() or not sk_res.milestones.is_empty()) and not in_test:
  save_settings()

func _physics_process(dt):
 if state!="drive" or in_test:return
 if hitstop_timer>0.:
  hitstop_timer=maxf(0.,hitstop_timer-dt)
  return
 var kb_x=float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
 var x=clampf(kb_x+_touch_steer,-1.,1.)
 var gas=Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or _touch_gas
 var stop=Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or _touch_brake
 var hand=Input.is_key_pressed(KEY_SPACE) or _touch_hand
 var nos=Input.is_key_pressed(KEY_SHIFT) or _touch_nos
 for j in 2:
  if state=="drive":drive_step(dt*.5,x,gas,stop,hand,nos)

func camera_update(dt):
 sync_car()
 car.visible=true
 if state in ["home","garage","starter"]:
  var a=.72+.119*sin(t*.33) if state=="home" else (orbit+.65 if state=="starter" else orbit+.87)
  var dist=5.92 if state=="home" else (6.15 if state=="starter" else 6.9)
  var eye=Vector3(sin(a)*dist,1.26+.18*cos(a),cos(a)*dist)
  var side=Vector3(cos(a),0.,-sin(a))
  camera.position=car.to_global(eye)
  camera.fov=46. if state=="home" else (44. if state=="starter" else 43.)
  var off_s=1.62 if state=="home" else (1.15 if state=="starter" else 1.51)
  camera.look_at(car.to_global(Vector3.UP*.68-side*off_s))
  return
 var step_dt=minf(dt,.05)
 var sf=[.65,1.,1.38][clampi(speed_feel,0,2)]
 var speed=clampf(absf(c.v)/86.,0.,1.)
 var heading=c.heading-c.slide*.25
 var follow_rate=lerpf(8.0,4.6,clampf(absf(c.slide)*2.2,0.,1.))+speed*2.8
 yaw=heading if snap else lerp_angle(yaw,heading,1.-exp(-dt*follow_rate))
 if c.impact_seq!=_cam_impact_seq:
  _cam_impact_seq=c.impact_seq
  if not snap:
   var imp=clampf(c.impact_strength,.2,1.)*sf
   var side=float(c.impact_side) if c.impact_side!=0 else 1.
   cam_punch_v+=Vector3(-side*4.8*imp,1.9*imp,3.6*imp)
 if snap:
  cam_lag=0.;cam_lag_v=0.;cam_roll=0.;cam_dip=0.
  cam_punch=Vector3.ZERO;cam_punch_v=Vector3.ZERO
  _cam_impact_seq=c.impact_seq
 cam_punch_v+=(-140.*cam_punch-16.*cam_punch_v)*step_dt
 cam_punch+=cam_punch_v*step_dt
 var target_lag=clampf(c.accel*.042+c.boost*.52+c.shift_kick*.28,-.55,1.15)*sf
 cam_lag_v+=(65.*(target_lag-cam_lag)-12.5*cam_lag_v)*step_dt
 cam_lag=clampf(cam_lag+cam_lag_v*step_dt,-.65,1.25)
 var target_dip=-c.landing_shock*.24*sf-clampf(c.susp_y,-.15,.08)*.35
 cam_dip=lerpf(cam_dip,target_dip,1.-exp(-dt*14.))
 var target_roll=clampf((-c.lateral*.0017-c.slide*.032)*sf,-.042,.042)
 cam_roll=lerpf(cam_roll,target_roll,1.-exp(-dt*8.5))
 var vib_amp=(.0038*speed*speed+.016*c.boost+.022*c.scrape_intensity+.013*(1. if c.surface==2 else 0.)*speed+.030*c.joint_pulse+.09*c.contact)*sf
 var vx=sin(t*37.)+sin(t*61.)*.6+cos(t*97.)*.35
 var vy=cos(t*43.)+sin(t*73.)*.55+sin(t*109.)*.30
 var shake=Vector3(vx,vy,0.)*(vib_amp*.55)
 snap=false
 var axes=Basis.from_euler(Vector3(atan(c.grade),-yaw-PI*.5,0.))
 if cam_mode==2:
  camera.position=car.to_global(Vector3(0.,1.09+cam_dip*.35,-1.16)+cam_punch*.15)+shake*.5
  camera.look_at(car.to_global(Vector3(0.,.56+cam_dip*.2,-12.5)))
  camera.fov=clampf(64.+18.*speed*sf+7.*c.boost*sf,64.,90.)
  camera.rotate_object_local(Vector3.BACK,cam_roll*.45)
 elif cam_mode==3:
  camera.position=car.to_global(Vector3(0.,.48+cam_dip*.25,-car.half-.05)+cam_punch*.12)+shake*.65
  camera.look_at(car.to_global(Vector3(0.,.44+cam_dip*.15,-18.)))
  camera.fov=clampf(70.+20.*speed*sf+8.*c.boost*sf,70.,95.)
  camera.rotate_object_local(Vector3.BACK,cam_roll*.35)
 elif cam_mode==1:
  var h_y=2.68-.30*speed*sf+cam_dip
  var arm=Vector3(0.,h_y,7.25-.65*speed*sf+cam_lag*.75)
  var aim=Vector3(0.,1.08-.36*speed,-5.0)
  camera.position=car.position+axes*(arm+cam_punch)+shake
  camera.look_at(car.position+axes*(aim+Vector3(cam_punch.x*.35,cam_dip*.45,0.)))
  camera.fov=clampf(56.+20.*speed*sf+6.5*c.boost*sf,56.,84.)
  camera.rotate_object_local(Vector3.BACK,cam_roll*.85)
 else:
  var turn_lift=.14*clampf(absf(c.lateral)/18.,0.,1.)
  var h_y=2.18-.36*speed*sf+turn_lift+cam_dip
  var arm=Vector3(0.,h_y,5.75-.85*speed*sf+cam_lag*.68)
  var aim=Vector3(0.,.96-.34*speed,-5.2)
  camera.position=car.position+axes*(arm+cam_punch)+shake
  camera.look_at(car.position+axes*(aim+Vector3(cam_punch.x*.4,cam_dip*.5,0.)))
  camera.fov=clampf(54.+24.*speed*sf+7.5*c.boost*sf,54.,86.)
  camera.rotate_object_local(Vector3.BACK,cam_roll)

func _process(dt):
 t+=dt
 if state in ["garage","starter"]:orbit+=dt*.185
 if state=="drive":
  if event>=0 and count<=0. and not in_test and frame_times.size()<120000:
   var now=Time.get_ticks_usec()
   if last_frame>0:
    frame_times.append(now-last_frame)
    frame_sum+=now-last_frame
   last_frame=now
  remind=maxf(0.,remind-dt)
  msgtime=maxf(0.,msgtime-dt)
  if quality==1 and not in_test:
   interval+=dt
   if interval>=1.:
    interval=0.
    var fps=Engine.get_frames_per_second()
    slow=slow+1. if fps<43 else maxf(0.,slow-1.)
    if slow>=3. and resolution_scale*get_window().size.y>550.:
     resolution_scale=maxf(.35,resolution_scale*.872)
     get_viewport().scaling_3d_scale=resolution_scale
     slow=0.
 else:
  msgtime=maxf(0.,msgtime-dt)
 camera_update(dt)
 if state=="drive":
  vfx.update(dt,car,c)
 engine_sound.mix_engine(c,dt,volume/10.,state=="drive",cam_mode>=2)
 hud.queue_redraw()

func close_game():
 set_process(false)
 set_physics_process(false)
 set_process_input(false)
 engine_sound.silence()
 await get_tree().create_timer(.09).timeout
 get_tree().quit()

func _notification(what):
 if what==NOTIFICATION_WM_CLOSE_REQUEST:close_game()
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT and state=="drive" and not in_test:change("pause")

func cycle_cam():
 var idx=CAM_CYCLE.find(cam_mode)
 cam_mode=CAM_CYCLE[(idx+1)%CAM_CYCLE.size()] if idx>=0 else 2
 hood=cam_mode==2
 save_settings()
 message("视角   /   "+CAM_MODES[cam_mode])

func cycle_time():
 var idx=TIME_CYCLE.find(time_mode)
 time_mode=TIME_CYCLE[(idx+1)%TIME_CYCLE.size()] if idx>=0 else 0
 set_light()
 save_settings()
 message("时段   /   "+TIME_MODES[time_mode])

func toggle_sandbox():
 prog.sandbox=not prog.sandbox
 if not prog.sandbox and prog.starter_picked and not prog.is_unlocked(model):
  for i in Progression.CAR_COUNT:
   if prog.is_unlocked(i):
    model=i
    break
  show_car(model,paints[model])
 apply_car_tune()
 save_settings()

func adjust(i,dir):
 match i:
  0:quality=posmod(quality+dir,3);set_quality()
  1:assist=posmod(assist+dir,3);tune()
  2:feel=posmod(feel+dir,3);tune()
  3:manual_gear=not manual_gear;tune()
  4:speed_feel=posmod(speed_feel+dir,3)
  5:
   traffic_density=posmod(traffic_density+dir,4)
   traffic.set_density(traffic_density)
   traffic.set_active(traffic_density>0)
  6:time_mode=posmod(time_mode+dir,3);set_light()
  7:cam_mode=posmod(cam_mode+dir,4);hood=cam_mode==2
  8:volume=posmod(volume+dir,11)
  9:skill=posmod(skill+dir,3)
  10:fullscreen=not fullscreen;set_full()
  11:toggle_sandbox()
  12:back();return
 save_settings()

func nav(key):
 if key==KEY_F11:adjust(10,1);return
 if key==KEY_F1:adjust(0,1);message("画质   /   "+QUALITY[quality]);return
 if key==KEY_F2:cycle_time();return
 if key==KEY_F3:adjust(1,1);message(ASSIST[assist]);return
 if key==KEY_F4:volume=0 if volume>0 else 7;save_settings();message("声音关闭" if volume==0 else "声音开启");return
 if key==KEY_ESCAPE:back();return
 if key==KEY_C and state in ["drive","pause","home"]:cycle_cam();return
 if state=="home" and key==KEY_W:resume();return
 if state in ["drive","pause","home"]:
  if key==KEY_T or key==KEY_Y:contest=key==KEY_Y;sub("events");return
  if key==KEY_M:sub("map");return
  if key==KEY_G:
   if event<0:sub("garage")
   else:message("比赛中无法换车")
   return
 if state=="drive":
  if manual_gear:
   if key==KEY_E:c.shift_up()
   elif key==KEY_Q:c.shift_down()
  if key==KEY_R:reset_car()
  if key==KEY_P:change("pause")
  return
 if state=="pause" and key==KEY_P:resume();return
 var dx=int(key in [KEY_RIGHT,KEY_D])-int(key in [KEY_LEFT,KEY_A])
 var dy=int(key in [KEY_DOWN,KEY_S])-int(key in [KEY_UP,KEY_W])
 var ok=key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
 if state=="starter":
  if dx:choose_starter(posmod(starter_idx+dx,2))
  if ok:confirm_starter()
  return
 if state=="garage":
  if key==KEY_TAB:set_garage_tab(posmod(garage_tab+1,3));return
  if key==KEY_Q:set_garage_tab(posmod(garage_tab-1,3));return
  if key==KEY_E:set_garage_tab(posmod(garage_tab+1,3));return
  if key==KEY_G:back();return
  if garage_tab==0:
   if dx:choose_model(posmod(show_model+dx,6))
   if dy:show_car(show_model,posmod(show_paint+dy,PAINTS.size()))
   if ok:take_or_buy_car()
  elif garage_tab==1:
   var max_rows=7 if prog.sandbox else 6
   if dy:garage_row=posmod(garage_row+dy,max_rows)
   if ok or dx>0:buy_upgrade_row(garage_row)
  else:
   if dy:garage_row=posmod(garage_row+dy,10)
   if dx:adjust_custom_row(garage_row,dx)
   elif ok:adjust_custom_row(garage_row,1)
  return
 if state=="events":
  if dx:contest=not contest
  if key==KEY_T:contest=false
  if key==KEY_Y:contest=true
 if state=="map" and key==KEY_M:back();return
 if state=="settings" and dx:adjust(row,dx);return
 row=posmod(row+dy,hud.items().size())
 if ok:activate(row)

func choose_starter(idx:int):
 starter_idx=clampi(idx,0,1)
 var sid=Progression.STARTERS[starter_idx]
 show_car(sid,paints[sid])
 orbit=0.

func confirm_starter():
 var sid=Progression.STARTERS[starter_idx]
 prog.pick_starter(sid)
 model=sid
 apply_car_tune()
 show_car(model,paints[model])
 save_settings()
 engine_sound.play_ui("buy")
 free_drive()
 message("欢迎来到蔚蓝海岸   /   获赠 2500 CR",3.2)

func set_garage_tab(tab:int):
 garage_tab=clampi(tab,0,2)
 garage_row=0

func choose_model(id):
 show_car(id,paints[id])
 orbit=0.

func take_or_buy_car():
 if prog.is_unlocked(show_model):
  take_car()
 elif prog.can_buy_car(show_model):
  prog.buy_car(show_model)
  engine_sound.play_ui("buy")
  save_settings()
  message("购入成功   /   "+Drive.NAMES[show_model],2.6)
 elif prog.level<Progression.CAR_REQ_LV[show_model]:
  message("需要声望 Lv.%d 解锁"%Progression.CAR_REQ_LV[show_model])
 else:
  message("金币不足，需要 %d CR"%Progression.CAR_PRICES[show_model])

func take_car():
 if not prog.is_unlocked(show_model):
  take_or_buy_car()
  return
 model=show_model
 paints[model]=show_paint
 apply_car_tune()
 save_settings()
 free_drive()
 message(Drive.NAMES[model])

func buy_upgrade_row(r:int):
 if prog.sandbox and r==6:
  prog.max_sandbox_car(show_model)
  engine_sound.play_ui("buy")
  if show_model==model:apply_car_tune()
  message("沙盒模式   /   全性能部件已满级")
  return
 if r<0 or r>=Progression.UPGRADE_KEYS.size():return
 var key=Progression.UPGRADE_KEYS[r]
 if not prog.is_unlocked(show_model):
  message("请先在选车页购入此车")
  return
 var cur=prog.get_upgrade(show_model,key)
 if cur>=Progression.UPGRADE_MAX:
  message("该部件已升至最高级")
  return
 if prog.buy_upgrade(show_model,key):
  engine_sound.play_ui("buy")
  if show_model==model:apply_car_tune()
  save_settings()
  message("%s   升级至 Lv.%d"%[Progression.UPGRADE_NAMES[r],prog.get_upgrade(show_model,key)])
 else:
  message("金币不足，需要 %d CR"%prog.upgrade_cost(show_model,key))

func adjust_custom_row(r:int,dir:int):
 if r==0:
  show_paint=posmod(show_paint+dir,PAINTS.size())
  paints[show_model]=show_paint
  show_car(show_model,show_paint)
  save_settings()
 elif r>=1 and r<=6:
  var key=Progression.VISUAL_KEYS[r-1]
  var mx=int(Progression.VISUAL_MAX[key])
  var cur=prog.get_visual(show_model,key)
  prog.set_visual(show_model,key,posmod(cur+dir,mx+1))
  show_car(show_model,show_paint)
  save_settings()
 elif r>=7 and r<=9:
  var key=Progression.TUNING_KEYS[r-7]
  var cur=prog.get_tuning(show_model,key)
  prog.set_tuning(show_model,key,clampi(cur+dir,-2,2))
  if show_model==model:apply_car_tune()
  save_settings()

func activate(i):
 match state:
  "settings":adjust(i,1)
  "finish":
   if i==0:start(event)
   elif i==1:free_drive()
   else:change("home")
  "map":fast_travel(i)
  "events":start(i)
  "home":
   match i:
    0:resume()
    1:sub("garage")
    2:contest=false;sub("events")
    3:sub("map")
    4:sub("settings")
    5:close_game()
  "pause":
   match i:
    0:resume()
    1:
     if event>=0:start(event)
     else:sub("garage")
    2:sub("events")
    3:sub("map")
    4:sub("settings")
    5:change("home")

func _to_hud_pos(screen_pos:Vector2)->Vector2:
 return hud.get_canvas_transform().affine_inverse()*screen_pos

func _refresh_touch_controls():
 var steer=0.
 var gas=false
 var brk=false
 var hand=false
 var nos=false
 if state=="drive" and touch_ui:
  var zones:Dictionary=hud.touch_hold_zones()
  for p in touch_points.values():
   if zones["left"].has_point(p):steer-=1.
   elif zones["right"].has_point(p):steer+=1.
   if zones["gas"].has_point(p):gas=true
   if zones["brake"].has_point(p):brk=true
   if zones["hand"].has_point(p):hand=true
   if zones["nos"].has_point(p):nos=true
 _touch_steer=clampf(steer,-1.,1.)
 _touch_gas=gas
 _touch_brake=brk
 _touch_hand=hand
 _touch_nos=nos

func _trigger_touch_action(p:Vector2)->bool:
 var acts:Dictionary=hud.touch_tap_zones()
 for k in acts.keys():
  if acts[k].has_point(p):
   match k:
    "pause":change("pause")
    "cam":nav(KEY_C)
    "time":nav(KEY_F2)
    "reset":reset_car()
    "garage":nav(KEY_G)
    "map":nav(KEY_M)
    "events":contest=false;sub("events")
    "shift_up":
     if manual_gear:c.shift_up()
    "shift_down":
     if manual_gear:c.shift_down()
   return true
 return false

func _input(e):
 if e is InputEventScreenTouch:
  if not in_test and not touch_ui:
   touch_ui=true
   Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  var p=_to_hud_pos(e.position)
  if state=="drive":
   if e.pressed:
    if not _trigger_touch_action(p):
     touch_points[e.index]=p
   else:
    touch_points.erase(e.index)
   _refresh_touch_controls()
  elif e.pressed:
   hud.point(p,true)
 elif e is InputEventScreenDrag:
  if state=="drive" and touch_points.has(e.index):
   touch_points[e.index]=_to_hud_pos(e.position)
   _refresh_touch_controls()
 elif e is InputEventKey and e.pressed and not e.echo:nav(e.keycode)
 elif e is InputEventMouseButton and e.pressed and state!="drive":
  if e.button_index==MOUSE_BUTTON_LEFT:hud.point(hud.get_local_mouse_position(),true)
  elif e.button_index==MOUSE_BUTTON_RIGHT:back()
 elif e is InputEventMouseMotion and state!="drive":hud.point(hud.get_local_mouse_position(),false)
