extends Node3D
const Drive=preload("res://dynamics.gd")
const Vehicle=preload("res://vehicle.gd")
const Roads=preload("res://roads.gd")
const Island=preload("res://island.gd")
const Motor=preload("res://motor.gd")
const HUD=preload("res://hud.gd")
const SAVE="user://azure.ini"
const PAINTS=["ff5715","df1536","1fbddb","bcdd30","315edb","e5edf1","6f37b3","313948"]
const ASSIST=["手动操控","转向稳定","稳定 + 入弯辅助"]
const QUALITY=["流畅","均衡","精细"]
const FEEL=["柔和","标准","灵敏"]
var map=Roads.new()
var c=Drive.new(map)
var island=Island.new()
var engine_sound=Motor.new()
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
var quality=1
var day=false
var volume=7
var hood=false
var assist=1
var feel=1
var fullscreen=false
var t=0.
var orbit=0.
var yaw=-PI*.5
var snap=true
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
var slow=0.
var interval=0.
var resolution_scale=1.
var frame_times=PackedInt32Array()
var last_frame=0
var fps_avg=0
var fps_low=0
var frame_sum=0
var in_test=false

func _ready():
 get_tree().auto_accept_quit=false
 Engine.max_fps=30
 cfg.load(SAVE)
 for k in ["quality","assist","feel","model","day","volume","skill","fullscreen","hood","paints"]:
  set(k,cfg.get_value("player",k,get(k)))
 add_child(island)
 island.setup(map)
 for a in map.traps:free_gates.append(island.gate(map.roads[a[0]],a[1],1))
 add_child(engine_sound)
 add_child(camera)
 camera.near=.09
 camera.far=4400
 get_window().size_changed.connect(set_quality)
 set_quality()
 set_light()
 if fullscreen:set_full()
 c.model=model
 tune()
 show_car(model,paints[model])
 var layer=CanvasLayer.new()
 add_child(layer)
 hud.g=self
 layer.add_child(hud)
 hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 camera_update(0.)
func save_settings():
 for k in ["quality","assist","feel","model","day","volume","skill","fullscreen","hood","paints"]:
  cfg.set_value("player",k,get(k))
 if cfg.save(SAVE)!=OK:message("无法写入本机存档")
func set_full():
 if DisplayServer.get_name()=="headless":return
 DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
 if not fullscreen:
  get_window().size=Vector2i(1280,720)
  get_window().move_to_center()
func set_quality():
 island.change(quality)
 resolution_scale=minf(1.,720./maxf(720.,get_window().size.y))*[.8,1.,1.][quality]
 slow=0.
 get_viewport().scaling_3d_scale=resolution_scale
 get_viewport().msaa_3d=Viewport.MSAA_2X if quality==2 else Viewport.MSAA_DISABLED
func tune():
 c.assist=assist
 c.sensitivity=[.71,1.,1.34][feel]
func pano():
 return island.SUNNY if day else island.SUNSET
func set_light():
 island.light(day)
 if car:car.mat.set_shader_parameter("pano",pano())
 for b in racers:b.mesh.mat.set_shader_parameter("pano",pano())
func show_car(id,col):
 if car:
  car.visible=false
  car.queue_free()
 show_model=id
 show_paint=col
 car=Vehicle.new()
 add_child(car)
 car.setup(id,PAINTS[col],pano())
 sync_car()
func sync_car():
 car.position=c.location()+Vector3.UP*.04
 car.rotation=Vector3(atan(c.grade),-c.heading-PI*.5,0.)
 if state not in ["home","garage"]:car.drive(c)
func message(s,sec=2.2):
 text=s
 msgtime=sec
func change(s):
 state=s
 last_frame=0
 row=0
 snap=true
 Engine.max_fps=60 if state=="drive" else 30
 Input.mouse_mode=Input.MOUSE_MODE_HIDDEN if s=="drive" else Input.MOUSE_MODE_VISIBLE
 if s=="drive":remind=5.2
 if s=="garage":
  orbit=0.
  show_car(model,paints[model])
 if s=="home":
  remove_event()
  c.reset(map.roads[0],map.START)
  c.nitro=1.
  show_car(model,paints[model])
 if s=="events":row=selected
 if s=="settings":row=0
func sub(s):
 from_state=state
 change(s)
func resume():
 change("drive")
func back():
 if state=="drive":change("pause")
 elif state=="pause":resume()
 elif state=="finish":free_drive()
 elif state=="home":row=hud.items().size()-1
 else:
  if state=="events":contest=active_type
  if state=="garage":show_car(model,paints[model])
  change(from_state)
func free_drive():
 remove_event()
 c.reset(c.near[0],c.near[1],1 if c.forward().dot(c.near[4])>=0 else -1)
 c.nitro=1.
 resume()
func fast_travel(i):
 remove_event()
 var a=map.destinations[i]
 c.reset(map.roads[a[0]],a[1])
 c.nitro=1.
 resume()
 message(map.NAMES[a[0]]+"   /   自由驾驶")
func reset_car():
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
 for item in free_gates:item.visible=true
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
 remove_event()
 for item in free_gates:item.visible=false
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
   var b={"mesh":mesh,"d":8.+j*6.7,"v":0.,"id":id,"lane":[-3.37,3.58,-3.55,3.5][j],"pace":[.925,.99,.96,1.02][j]*[.90,1.,1.11][skill],"cool":0.}
   racers.append(b)
   bot_position(b,0.)
 resume()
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
   elif absf(b.d-distance)<4. and b.cool<=0. and b.mesh.position.distance_to(c.location())<2.33:
    c.v=maxf(0.,minf(c.v*.91,b.v*.96))
    b.v+=.3
    c.contact=.29
    b.cool=1.6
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
  save_settings()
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
    save_settings()
   message(("达成目标" if speed>=a[2] else "测速门")+"   %d km/h    /    个人最佳 %d"%[speed,maxi(best,speed)],3.)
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
 if event>=0:check_event(prev,h)
 else:scan_traps(prev,h)
func _physics_process(dt):
 if state!="drive" or in_test:return
 var x=float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
 var gas=Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
 var stop=Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
 var hand=Input.is_key_pressed(KEY_SPACE)
 var nos=Input.is_key_pressed(KEY_SHIFT)
 for j in 2:
  if state=="drive":drive_step(dt*.5,x,gas,stop,hand,nos)
func camera_update(dt):
 sync_car()
 car.visible=true
 if state in ["home","garage"]:
  var a=.72+.119*sin(t*.33) if state=="home" else orbit+.87
  var dist=5.92 if state=="home" else 6.9
  var eye=Vector3(sin(a)*dist,1.26+.18*cos(a),cos(a)*dist)
  var side=Vector3(cos(a),0.,-sin(a))
  camera.position=car.to_global(eye)
  camera.fov=46. if state=="home" else 43.
  camera.look_at(car.to_global(Vector3.UP*.68-side*(1.62 if state=="home" else 1.51)))
  return
 var speed=clampf(absf(c.v)/86.,0.,1.)
 var heading=c.heading-c.slide*.79
 yaw=heading if snap else lerp_angle(yaw,heading,1.-exp(-dt*(10.+speed*6.)))
 snap=false
 var axes=Basis.from_euler(Vector3(atan(c.grade),-yaw-PI*.5,0.))
 var bump=.008*speed*speed+.025*c.boost+.14*c.contact
 var shake=Vector3(sin(t*45.),cos(t*72.),0.)*bump
 if hood:
  camera.position=car.to_global(Vector3(0.,1.104,-1.17))+shake*.5
  camera.look_at(car.to_global(Vector3(0.,.58,-11.8)))
  camera.fov=64.+speed*12.+c.boost*6.
 else:
  var arm=Vector3(0.,2.33+.15*speed,6.43+.34*speed+.33*c.boost)
  var aim=Vector3(0.,1.03-.49*speed,-4.5)
  camera.position=car.position+axes*arm+shake
  camera.look_at(car.position+axes*aim)
  camera.fov=55.+speed*12.2+6.1*c.boost
  camera.rotate_object_local(Vector3.BACK,clampf(-c.lateral*.0016,-.035,.035))
func _process(dt):
 t+=dt
 if state=="garage":orbit+=dt*.185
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
 camera_update(dt)
 engine_sound.mix_engine(c,dt,volume/10.,state=="drive",hood)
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
func adjust(i,dir):
 match i:
  0:quality=posmod(quality+dir,3);set_quality()
  1:assist=posmod(assist+dir,3);tune()
  2:feel=posmod(feel+dir,3);tune()
  3:volume=posmod(volume+dir,11)
  4:day=not day;set_light()
  5:hood=not hood
  6:fullscreen=not fullscreen;set_full()
  7:skill=posmod(skill+dir,3)
  8:back()
 save_settings()
func nav(key):
 if key==KEY_F11:adjust(6,1);return
 if key==KEY_F1:adjust(0,1);message("画质   /   "+QUALITY[quality]);return
 if key==KEY_F2:adjust(4,1);message("晴天" if day else "日落");return
 if key==KEY_F3:adjust(1,1);message(ASSIST[assist]);return
 if key==KEY_F4:volume=0 if volume>0 else 7;save_settings();message("声音关闭" if volume==0 else "声音开启");return
 if key==KEY_ESCAPE:back();return
 if key==KEY_C and state in ["drive","pause","home"]:adjust(5,1);return
 if state=="home" and key==KEY_W:resume();return
 if state in ["drive","pause","home"]:
  if key==KEY_T or key==KEY_Y:contest=key==KEY_Y;sub("events");return
  if key==KEY_M:sub("map");return
  if key==KEY_G:
   if event<0:sub("garage")
   else:message("比赛中无法换车")
   return
 if state=="drive":
  if key==KEY_R:reset_car()
  if key==KEY_P:change("pause")
  return
 if state=="pause" and key==KEY_P:resume();return
 var dx=int(key in [KEY_RIGHT,KEY_D])-int(key in [KEY_LEFT,KEY_A])
 var dy=int(key in [KEY_DOWN,KEY_S])-int(key in [KEY_UP,KEY_W])
 var ok=key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]
 if state=="garage":
  if dx:choose_model(posmod(show_model+dx,6))
  if dy:show_car(show_model,posmod(show_paint+dy,PAINTS.size()))
  if key==KEY_G:back()
  if ok:take_car()
  return
 if state=="events":
  if dx:contest=not contest
  if key==KEY_T:contest=false
  if key==KEY_Y:contest=true
 if state=="map" and key==KEY_M:back();return
 if state=="settings" and dx:adjust(row,dx);return
 row=posmod(row+dy,hud.items().size())
 if ok:activate(row)
func choose_model(id):
 show_car(id,paints[id])
 orbit=0.
func take_car():
 model=show_model
 paints[model]=show_paint
 c.model=model
 save_settings()
 free_drive()
 message(Drive.NAMES[model])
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
func _input(e):
 if e is InputEventKey and e.pressed and not e.echo:nav(e.keycode)
 elif e is InputEventMouseButton and e.pressed and state!="drive":
  if e.button_index==MOUSE_BUTTON_LEFT:hud.point(hud.get_local_mouse_position(),true)
  elif e.button_index==MOUSE_BUTTON_RIGHT:back()
 elif e is InputEventMouseMotion and state!="drive":hud.point(hud.get_local_mouse_position(),false)
