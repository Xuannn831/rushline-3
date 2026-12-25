extends RefCounted
# Chassis length, width, height, launch, power, grip, top speed, steering, sound tuning.
const SPEC=[
 [4.62,2.02,1.15,11.6,405.,1.01,321.,1.0,.96],
 [4.76,1.96,1.25,10.3,380.,1.06,309.,.96,.84],
 [4.46,1.98,1.13,11.3,420.,1.13,315.,1.09,1.12],
 [4.57,1.93,1.29,11.7,358.,1.09,299.,.98,.78],
 [4.53,1.91,1.31,9.9,352.,.93,290.,1.14,.88],
 [4.81,2.06,1.12,12.3,493.,1.02,357.,.97,1.04]]
const NAMES=["VORTEX  V12","AURELIA  GT","SPECTRE  X","TITAN  RS","RAIJIN  R","APEX  ONE"]
const TAGS=["中置引擎  /  爆发起步","长途巡航  /  均衡操控","轻量车身  /  山路攻弯","四轮驱动  /  稳定抓地","后轮驱动  /  甩尾漂移","极速旗舰  /  直线冲刺"]
const COLORS=["ff5715","df1536","1fbddb","bcdd30","315edb","e5edf1"]
const GEARS=[0,383,263,192,150,121,99,83]
var map
var model=0
var pos=Vector2.ZERO
var height=0.
var heading=-PI*.5
var v=0.
var accel=0.
var steering=0.
var brake=false
var hold=0.
var last=0.
var reverse_wait=0.
var yaw=0.
var grade=0.
var lateral=0.
var slip=0.
var slide=0.
var spin=0.
var rpm=960.
var gear=1
var shift=0.
var boost=0.
var nitro=1.
var armed=true
var throttle=0.
var contact=0.
var odometer=0.
var near=[]
var t=0.
var assist=1
var sensitivity=1.
var assisted=false
var advice=90.
var next_bend=0.

# Tuning & upgrade state
var tune_cfg: Dictionary = {}
var _launch_mul: float = 1.0
var _power_mul: float = 1.0
var _grip_mul: float = 1.0
var _vmax_mul: float = 1.0
var _steer_mul: float = 1.0
var _brake_mul: float = 1.0
var _nitro_cap: float = 1.0
var _nitro_power: float = 1.0
var _nitro_regen: float = 1.0
var _drift_bias: float = 0.0
var _gear_ratio: float = 0.0
var _stiffness: float = 0.0
var turbo_lvl: int = 0
var engine_lvl: int = 0

# Vertical suspension & chassis attitude
var susp_y: float = 0.
var susp_v: float = 0.
var airborne: bool = false
var air_time: float = 0.
var last_air_time: float = 0.
var landing_shock: float = 0.
var pitch_angle: float = 0.
var roll_angle: float = 0.
var _world_y: float = 0.
var _world_vy: float = 0.
var _prev_road_vy: float = 0.

# Drift & countersteer state
var drift_angle: float = 0.
var drift_exit_boost: float = 0.
var _drift_hold: float = 0.
var _drift_state: float = 0.
var _no_steer_t: float = 0.
var _hand_t: float = 0.

# Transmission, rev-limiter & audio/camera event pulses
var manual_gear: bool = false
var redline_cut: float = 0.
var perfect_shift_timer: float = 0.
var perfect_shift_seq: int = 0
var backfire_pulse: float = 0.
var bov_pulse: float = 0.
var nitro_ignite_pulse: float = 0.
var shift_kick: float = 0.
var _was_using_nos: bool = false
var _prev_gas: bool = false
var _liftoff_cd: float = 0.

# Velocity-scaled guardrail & car collision outputs
var scrape_intensity: float = 0.
var scrape_side: int = 0
var impact_strength: float = 0.
var impact_side: int = 0
var impact_seq: int = 0
var hitstop_req: float = 0.

# Road surface & bridge expansion joints
var surface: int = 0
var joint_pulse: float = 0.
var _last_bridge_joint: int = -1

func _init(m,id=0):
 map=m
 model=id
 apply_tune({})
 reset(map.roads[0],map.START)

func apply_tune(eff: Dictionary):
 tune_cfg=eff.duplicate() if eff else {}
 _launch_mul=clampf(float(tune_cfg.get("launch_mul",1.0)),0.5,2.5)
 _power_mul=clampf(float(tune_cfg.get("power_mul",1.0)),0.5,2.5)
 _grip_mul=clampf(float(tune_cfg.get("grip_mul",1.0)),0.5,2.5)
 _vmax_mul=clampf(float(tune_cfg.get("vmax_mul",1.0)),0.6,2.0)
 _steer_mul=clampf(float(tune_cfg.get("steer_mul",1.0)),0.5,2.0)
 _brake_mul=clampf(float(tune_cfg.get("brake_mul",1.0)),0.5,2.5)
 _nitro_cap=clampf(float(tune_cfg.get("nitro_cap",1.0)),0.5,3.0)
 _nitro_power=clampf(float(tune_cfg.get("nitro_power",1.0)),0.5,2.5)
 _nitro_regen=clampf(float(tune_cfg.get("nitro_regen",1.0)),0.25,3.0)
 _drift_bias=clampf(float(tune_cfg.get("drift_bias",0.0)),-1.0,1.0)
 _gear_ratio=clampf(float(tune_cfg.get("gear_ratio",0.0)),-1.0,1.0)
 _stiffness=clampf(float(tune_cfg.get("stiffness",0.0)),-1.0,1.0)
 turbo_lvl=clampi(int(tune_cfg.get("turbo_lvl",0)),0,3)
 engine_lvl=clampi(int(tune_cfg.get("engine_lvl",0)),0,3)

func _gear_scale(g: int) -> float:
 return float(GEARS[clampi(g,1,7)])*(1.0-0.14*_gear_ratio)

func shift_up() -> bool:
 if gear>=7 or shift>0.04:
  return false
 var is_perfect=manual_gear and rpm>=7500. and rpm<=8300. and throttle>0.35
 if is_perfect:
  perfect_shift_timer=0.45
  perfect_shift_seq+=1
  backfire_pulse=1.0
  shift_kick=1.0
 elif rpm>5800.:
  var bf=clampf((rpm-5600.)/2600.,0.25,0.9)*(0.5+0.16*float(engine_lvl))
  backfire_pulse=maxf(backfire_pulse,clampf(bf,0.,1.))
  shift_kick=maxf(shift_kick,0.65)
 else:
  shift_kick=maxf(shift_kick,0.35)
 if turbo_lvl>0 and rpm>4000.:
  var bv=clampf((rpm-3600.)/4400.,0.3,1.0)*(0.5+0.17*float(turbo_lvl))
  bov_pulse=maxf(bov_pulse,clampf(bv,0.,1.))
 gear+=1
 shift=0.125 if manual_gear else 0.146
 return true

func shift_down() -> bool:
 if gear<=1 or shift>0.04:
  return false
 gear-=1
 shift=0.095 if manual_gear else 0.101
 shift_kick=maxf(shift_kick,0.45)
 if absf(v)*_gear_scale(gear)>5600.:
  backfire_pulse=maxf(backfire_pulse,clampf(0.38+0.16*float(engine_lvl),0.,1.))
 return true

func reset(r,d,sign_dir=1):
 pos=r.flat(d)
 height=r.at(d).y
 heading=(r.tangent(d)*sign_dir).angle()
 near=map.nearest(pos)
 v=0.;accel=0.;steering=0.;hold=0.;last=0.;reverse_wait=0.;yaw=0.;slip=0.;slide=0.;lateral=0.
 throttle=0.;rpm=960.;gear=1;shift=0.;contact=0.;boost=0.;brake=false;armed=true
 grade=sign_dir*r.slope(d)
 susp_y=0.;susp_v=0.;airborne=false;air_time=0.;last_air_time=0.;landing_shock=0.
 pitch_angle=0.;roll_angle=0.;_world_y=height;_world_vy=0.;_prev_road_vy=0.
 drift_angle=0.;drift_exit_boost=0.;_drift_hold=0.;_drift_state=0.;_no_steer_t=0.;_hand_t=0.
 redline_cut=0.;perfect_shift_timer=0.;backfire_pulse=0.;bov_pulse=0.;nitro_ignite_pulse=0.;shift_kick=0.
 _was_using_nos=false;_prev_gas=false;_liftoff_cd=0.
 scrape_intensity=0.;scrape_side=0;impact_strength=0.;impact_side=0;hitstop_req=0.
 _update_surface(true)
 joint_pulse=0.

func forward():
 return Vector2.from_angle(heading)

func location():
 return Vector3(pos.x,height+maxf(0.,susp_y),pos.y)

func _update_surface(init_only: bool = false):
 if near.size()<5:
  surface=0
  return
 var r=near[0]
 var d=float(near[1])
 var dist=float(near[3])
 if dist>6.35:
  surface=2
 elif r.id==1 and d>=52. and d<=r.total-48.:
  surface=1
 else:
  surface=0
 if surface==1:
  var j_idx=int(floor(d/28.0))
  if init_only or _last_bridge_joint<0:
   _last_bridge_joint=j_idx
  elif j_idx!=_last_bridge_joint:
   _last_bridge_joint=j_idx
   if absf(v)>4.0:
    joint_pulse=1.0
    if not airborne:
     susp_v+=0.18*clampf(absf(v)/42.,0.25,1.0)
 else:
  _last_bridge_joint=-1

func apply_car_impact(other_pos: Vector2, other_vel: Vector2, mass_ratio: float = 1.0) -> float:
 var diff=pos-other_pos
 var dist=diff.length()
 var fwd=forward()
 var car_right=Vector2(-fwd.y,fwd.x)
 var n=diff/dist if dist>0.001 else -fwd
 var dir=1. if v>=0. else -1.
 var my_vel=Vector2.from_angle(heading-slide*0.35*dir)*v
 var rel_v=my_vel-other_vel
 var closing=maxf(0.,-rel_v.dot(n))
 var mr=clampf(mass_ratio/(1.0+maxf(0.1,mass_ratio)),0.25,0.85)
 # Elastic separation so cars never overlap or stick
 var sep=maxf(0.18,2.38-dist)*mr
 pos+=n*sep
 near=map.nearest(pos)
 if near[3]>6.72:
  var wall_n=(pos-near[2]).normalized()
  if wall_n.length_squared()>0.0001:
   pos=near[2]+wall_n*6.70
  near=map.nearest(pos)
 # Elastic velocity transfer
 var restitution=0.42
 var j_imp=(1.0+restitution)*maxf(closing,2.4)*mr
 var new_vel=my_vel+n*j_imp
 var cfg=SPEC[model]
 var vmax_lim=(cfg[6]/3.6)*_vmax_mul*(1.0+0.05*_gear_ratio)+12.0
 var new_spd=new_vel.dot(fwd)
 v=clampf(new_spd,-14.,maxf(absf(v)+4.,vmax_lim))
 var lat_v=new_vel.dot(car_right)
 yaw=clampf(yaw+n.dot(car_right)*0.85,-2.8,2.8)
 slide=clampf(slide-clampf(lat_v/maxf(8.,absf(v)+8.),-0.45,0.45)*0.55,-0.65,0.65)
 var side=-1 if n.dot(car_right)>=0. else 1
 var intensity=clampf((closing+1.8)/26.0,0.16,1.0)
 contact=maxf(contact,0.28+0.24*intensity)
 impact_strength=maxf(impact_strength,intensity)
 impact_side=side
 impact_seq+=1
 if intensity>=0.45:
  hitstop_req=maxf(hitstop_req,lerpf(0.035,0.055,(intensity-0.45)/0.55))
 return intensity

func update_advice():
 var r=near[0]
 var d=near[1]
 var sign_dir=1 if forward().dot(near[4])>=0 else -1
 advice=95.
 next_bend=0.
 var dist=0.
 while dist<minf(530,75+v*v/16.):
  var q=d+sign_dir*dist
  var line=r
  if r.id<5:
   if q>r.total:
    q-=r.total;line=map.roads[(r.id+1)%5]
   elif q<0:
    line=map.roads[(r.id+4)%5];q+=line.total
  elif q>r.total or q<0:break
  var turn=line.tangent(q-10*sign_dir).angle_to(line.tangent(q+10*sign_dir))
  var safe=sqrt(201./maxf(.001,absf(turn))+17.*maxf(0.,dist-12.-v*.36))
  if safe<advice:
   advice=safe
   next_bend=turn
  dist+=10.

func step(h,x,gas,stop,hand,nos,sprint=false):
 var cfg=SPEC[model]
 t+=h
 var s=absf(v)
 var dir=1. if v>=0 else -1.
 if fmod(t,.0833)<h:update_advice()
 contact=maxf(0.,contact-h)
 landing_shock=maxf(0.,landing_shock-h*3.5)
 perfect_shift_timer=maxf(0.,perfect_shift_timer-h)
 backfire_pulse=maxf(0.,backfire_pulse-h*3.8)
 bov_pulse=maxf(0.,bov_pulse-h*3.0)
 nitro_ignite_pulse=maxf(0.,nitro_ignite_pulse-h*2.8)
 shift_kick=maxf(0.,shift_kick-h*5.5)
 joint_pulse=maxf(0.,joint_pulse-h*6.0)
 drift_exit_boost=maxf(0.,drift_exit_boost-h)
 impact_strength=maxf(0.,impact_strength-h*1.6)
 _liftoff_cd=maxf(0.,_liftoff_cd-h)
 scrape_intensity=move_toward(scrape_intensity,0.,h*7.5)
 if scrape_intensity<=0.01:scrape_side=0

 reverse_wait=reverse_wait+h if stop and v<=.1 else 0.
 var reverse=reverse_wait>.49
 gas=(gas or nos) and not stop
 hand=hand and s>1.
 if hand:
  _hand_t=minf(1.5,_hand_t+h)
 else:
  _hand_t=0.
 assisted=assist==2 and not sprint and v>advice+1. and gas and not hand
 # Powered handbrake (W+Space) keeps engine alive instead of killing throttle like a dead stop
 brake=(stop and not reverse) or (gas and v<-.2) or (hand and not gas) or assisted

 # Nitro management with tune multipliers + ignition pulse
 var use=nos and gas and armed and not brake and nitro>0 and v>=0
 if use and not _was_using_nos:
  nitro_ignite_pulse=1.0
  shift_kick=maxf(shift_kick,0.85)
 _was_using_nos=use
 if use:nitro=maxf(0.,nitro-h/(3.85*_nitro_cap))
 elif s>5:nitro=minf(1.,nitro+h*(.016+.055*slip)*_nitro_regen)
 if nitro<=0:armed=false
 if not nos and nitro>.04:armed=true
 boost=lerpf(boost,1. if use else 0.,1.-exp(-h*10.))

 # Sudden throttle lift-off detection for backfire / turbo BOV
 if _prev_gas and not gas and _liftoff_cd<=0. and rpm>5200.:
  var bf_lo=clampf((rpm-4900.)/3300.,0.25,1.0)*(0.45+0.18*float(engine_lvl))
  backfire_pulse=maxf(backfire_pulse,clampf(bf_lo,0.,1.))
  if turbo_lvl>0 and rpm>4000.:
   var bv_lo=clampf((rpm-3600.)/4400.,0.35,1.0)*(0.5+0.17*float(turbo_lvl))
   bov_pulse=maxf(bov_pulse,clampf(bv_lo,0.,1.))
  _liftoff_cd=0.36
 _prev_gas=gas

 throttle=lerpf(throttle,1. if (gas and not brake) or reverse else 0.,1.-exp(-h*16.))
 shift=maxf(0.,shift-h)

 # AT / MT transmission
 var g_val=_gear_scale(gear)
 if not manual_gear:
  if gear<7 and s*g_val>8080. and shift<=0.:
   if throttle>0.55 and (engine_lvl>0 or boost>0.2):
    backfire_pulse=maxf(backfire_pulse,clampf(0.4+0.18*float(engine_lvl),0.,1.))
   if turbo_lvl>0 and rpm>4200.:
    bov_pulse=maxf(bov_pulse,clampf(0.4+0.18*float(turbo_lvl),0.,1.))
   shift_kick=maxf(shift_kick,0.5)
   gear+=1;shift=.146
  elif gear>1 and s*g_val<4380. and shift<=0.:
   shift_kick=maxf(shift_kick,0.35)
   gear-=1;shift=.101
 g_val=_gear_scale(gear)

 # RPM & redline fuel-cut rev bounce
 var raw_rpm=maxf(s*g_val+throttle*215.,960.+minf(s/3.,1.)*throttle*1600.)
 var rpm_cap=8520. if (manual_gear or gear==7) else 8400.
 var target_rpm=clampf(raw_rpm,960.,rpm_cap)
 if raw_rpm>8350. and throttle>0.2 and not brake:
  redline_cut=1.0 if fmod(t,0.082)<0.038 else 0.0
  if redline_cut>0.5:
   target_rpm=maxf(7950.,target_rpm-390.)
 else:
  redline_cut=0.0
 rpm=lerpf(rpm,target_rpm,1.-exp(-h*17.))

 # Smooth AAA keyboard steering (exponential damping + speed-sensitive non-linear curve)
 if x==0 or signf(x)!=last:hold=0.
 last=signf(x)
 hold+=h
 if x==0:
  _no_steer_t=minf(2.0,_no_steer_t+h)
 else:
  _no_steer_t=0.
 var speed_t=clampf(s/62.0,0.,1.)
 var steer_rate: float
 if x==0:
  # Gentle self-centering so quick keyboard taps flow into a smooth arc instead of snapping to zero
  steer_rate=lerpf(6.4,5.0,speed_t)
 elif steering*x<0.:
  # Crisp countersteer transition without violent snap
  steer_rate=lerpf(9.6,7.2,speed_t)*sensitivity
 else:
  steer_rate=lerpf(7.2,4.8,speed_t)*sensitivity
 steering=lerpf(steering,float(x),1.-exp(-h*steer_rate))
 if x==0 and absf(steering)<0.004:
  steering=0.
 # Speed-sensitive S-curve: fine precision at high speed, full authority on deep turns
 var s_abs=absf(steering)
 var steer_cmd=signf(steering)*lerpf(s_abs,s_abs*s_abs,0.34*speed_t)

 # AAA Drift State Machine: Space-to-Drift, Brake-to-Drift, and silky long-corner sustain
 var brake_drift=stop and not reverse and s_abs>0.48 and s>23.
 var hand_drift=hand and s>10.
 var sustain_drift=_drift_state>0.22 and absf(slide)>0.11 and gas and s>13. and (s_abs>0.12 or steering*slide>0.)
 if hand_drift:
  _drift_state=lerpf(_drift_state,1.0,1.-exp(-h*7.8))
 elif brake_drift:
  _drift_state=lerpf(_drift_state,0.92,1.-exp(-h*4.6))
 elif sustain_drift:
  # Stay smoothly locked in a flowing drift around long bends while on throttle
  var target_sustain=0.88 if steering*slide>0.04 else 0.72
  _drift_state=lerpf(_drift_state,target_sustain,1.-exp(-h*1.4))
 else:
  var decay_rate=1.8 if (absf(slide)>0.12 and gas and s>14.) else 4.6
  _drift_state=lerpf(_drift_state,0.0,1.-exp(-h*decay_rate))

 # Lateral grip, smooth cornering authority & progressive countersteer stability
 var exit_grip=1.08 if drift_exit_boost>0. else 1.0
 var air_ctrl=0.72 if airborne else 1.0
 var drift_factor=1.0+_drift_bias*0.30
 var grip=cfg[5]*_grip_mul*exit_grip*(.80 if near[3]>6.65 else 1.)*(1.0-maxf(0.,_drift_bias)*0.05)
 var lat_max=(16.2+minf(9.2,s*s*.00142))*grip
 var yaw_limit=minf(s/4.35,lat_max/maxf(1.,s))
 var desired=steer_cmd*yaw_limit*dir*cfg[7]*_steer_mul*air_ctrl
 # Speed-scaled drift turn-in authority: stays calm at low speed, carves corners crisply at high speed
 var hi_spd_drift=lerpf(1.0,1.38,clampf((s-22.)/42.,0.,1.))
 var base_drift_mul=(1.42 if model==4 else 1.34)*(1.0+0.08*_drift_bias)*hi_spd_drift
 var drift_yaw_mul=lerpf(1.0,base_drift_mul,_drift_state)
 desired*=drift_yaw_mul
 # Smooth continuous countersteer blend (lets player hold wide drift line or straighten smoothly)
 var counter_w=clampf((-steering*slide-0.02)*3.8,0.,1.)*clampf((absf(slide)-0.12)/0.24,0.,1.)
 desired*=lerpf(1.0,0.72,counter_w)
 var delta=wrapf(near[4].angle()-heading,-PI,PI)
 if absf(delta)>PI*.5:delta=wrapf(delta+PI,-PI,PI)
 # Gentle straight-line stabilization only after player actually releases steering (>0.28s)
 if assist and not hand and not airborne and _no_steer_t>0.28 and absf(delta)<.28 and v>6. and absf(steering)<.08 and absf(slide)<.12:
  desired+=clampf(delta*(1.65 if assist==2 else 1.15),-.38*yaw_limit,.38*yaw_limit)
 var yaw_rate=lerpf(10.8,8.8,_drift_state) if x!=0 else lerpf(11.5,5.6,_drift_state)
 yaw=lerpf(yaw,desired,1.-exp(-h*yaw_rate))

 # Smooth cornering drive retention (keeps momentum flowing through bends & powered drifts)
 var effort=clampf(absf(yaw)*s/maxf(0.1,lat_max),0.,1.)
 var ratio_accel=1.0-0.08*_gear_ratio
 var launch_eff=cfg[3]*_launch_mul*ratio_accel
 var power_eff=cfg[4]*_power_mul*ratio_accel
 var drive=minf(launch_eff,power_eff/maxf(1.,s))*(.18 if shift>.073 else 1.)
 if perfect_shift_timer>0.:
  drive*=1.12
 if drift_exit_boost>0.:
  drive*=1.07
 if manual_gear and redline_cut>0.5:
  drive*=0.22
 drive+=6.7*_nitro_power*boost
 var power=drive*sqrt(maxf(.34,1.-.66*effort*effort))*(0.35 if airborne else 1.0)
 var scrub=effort*effort*maxf(0.,s-25.)*.068*(1.0-0.35*counter_w)
 var force=0.
 if stop and not reverse:force=-14.4*_brake_mul if v>0 else 0.
 elif reverse:force=-5.3
 elif gas and v<-.1:force=14.2*_brake_mul
 elif assisted:force=-10.8*_brake_mul
 elif gas:force=power
 if hand:
  # Crisp initial entry slowdown, then powered-drift drive when holding W+Space
  var entry_brake=(7.2+minf(8.5,maxf(0.,s-24.)*.26))*_brake_mul
  if gas and s<52. and _hand_t>0.22:
   force=power*0.62-dir*2.4
  elif gas:
   var blend=clampf(_hand_t/0.28,0.,1.)
   force=lerpf(-dir*entry_brake,power*0.48-dir*(entry_brake*0.42),blend)
  else:
   force=-dir*entry_brake
 var drag=.32+s*s*.00045+(.026*s if not gas else 0.)+scrub+(2.2 if near[3]>6.35 else 0.)
 var acc=force-dir*drag-9.81*grade
 var u=v+acc*h
 if (not gas and not reverse and (u*v<=0 or s<.12)) or (stop and not reverse and u<0):u=0.
 var vmax=(cfg[6]/3.6)*_vmax_mul*(1.0+0.05*_gear_ratio)
 var vmax_nos=vmax+9.0*_nitro_power
 v=clampf(u,-14.,vmax_nos if use else maxf(vmax,s-h*3.))
 accel=lerpf(accel,(v-dir*s)/h,1.-exp(-10.*h))

 # Expressive, buttery-smooth drift slip angle (30-37 deg visual swing with tight apex bite)
 var grip_tail=steer_cmd*(.014+.046*effort*effort*effort)*(1.12 if model==4 else 1.)*drift_factor
 var max_drift=(0.64 if model==4 else 0.56)*(1.0+0.12*_drift_bias)
 var drift_dir=steer_cmd if absf(steer_cmd)>0.05 else (signf(slide)*0.72 if absf(slide)>0.08 else 0.)
 var drift_tail=clampf(drift_dir*max_drift+slide*0.26,-max_drift,max_drift)
 var tail=lerpf(grip_tail,drift_tail,_drift_state)
 # Smoothly hold & straighten arc under countersteer
 if counter_w>0.01:
  var hold_tail=slide*0.56+steer_cmd*0.16
  tail=lerpf(tail,hold_tail,counter_w)
 var slide_rate=lerpf(6.5,5.4,_drift_state)
 if counter_w>0.2:
  slide_rate=lerpf(slide_rate,3.8,counter_w)
 slide=lerpf(slide,tail*minf(1.,s/12.),1.-exp(-h*slide_rate))
 drift_angle=slide
 if absf(slide)>0.14 and s>12. and not airborne:
  _drift_hold=minf(3.0,_drift_hold+h)
 elif _drift_hold>0.45 and absf(slide)<0.09 and gas and contact<=0. and not airborne:
  drift_exit_boost=0.65
  _drift_hold=0.
 elif absf(slide)<0.07 or s<8. or contact>0.:
  _drift_hold=maxf(0.,_drift_hold-h*2.5)
 slip=lerpf(slip,clampf(absf(slide)*1.75+_drift_state*0.36+maxf(0.,effort-.86)*1.4+(.35 if hand else 0.),0.,1.),h*11.)

 heading=wrapf(heading+yaw*h,-PI,PI)
 # Keep strong front-axle apex bite while vehicle visually swings out into a dramatic drift angle
 var vel=Vector2.from_angle(heading-slide*0.35*dir)*v
 pos+=vel*h
 near=map.nearest(pos)

 # Velocity-scaled guardrail collision & glancing wall-scrape
 if near[3]>6.78:
  var normal=(pos-near[2]).normalized()
  if normal.length_squared()<0.0001:
   normal=Vector2(-near[4].y,near[4].x)
  var impact=maxf(0.,vel.dot(normal))
  var fwd=forward()
  var car_right=Vector2(-fwd.y,fwd.x)
  var side=1 if normal.dot(car_right)>=0. else -1
  var a=wrapf(near[4].angle()-heading,-PI,PI)
  if absf(a)>PI*.5:a=wrapf(a+PI,-PI,PI)
  if impact<6.0:
   # Glancing wall-scrape: preserve forward momentum with tangential friction
   pos=near[2]+normal*6.72
   if impact>2.2 and contact<=0.:contact=.24
   if impact>0.05:
    var align_w=clampf(0.28+0.11*impact+(0.22 if assist else 0.0),0.,0.90)
    heading=wrapf(heading+a*align_w,-PI,PI)
    v*=maxf(0.84,1.0-0.022*impact)
    yaw*=0.42;slide*=0.42;steering*=0.82
   if s>2.5:
    v*=maxf(0.95,1.0-0.55*h)
    scrape_intensity=clampf((s/46.0)*(0.35+0.12*impact),0.14,1.0)
    scrape_side=side
  else:
   # Heavy impact: elastic lateral rebound impulse + mild angular kick
   var strength=clampf((impact-4.0)/22.0,0.25,1.0)
   pos=near[2]+normal*(6.68-0.14*strength)
   var v_tan=vel-normal*impact
   var v_reb=v_tan*(0.90-0.22*strength)-normal*(impact*0.28)
   v=dir*clampf(v_reb.length(),s*0.28,s*0.92)
   var kick=-side*(0.06+0.14*strength)
   heading=wrapf(heading+a*(0.88 if assist else 0.68)+kick*(0.30 if assist else 0.72),-PI,PI)
   yaw=-side*(0.35+0.95*strength)*(0.38 if assist else 1.0)
   slide=clampf(-side*0.26*strength,-0.55,0.55)
   steering*=0.55
   contact=maxf(contact,0.36+0.18*strength)
   impact_strength=maxf(impact_strength,strength)
   impact_side=side
   impact_seq+=1
   if strength>=0.45:
    hitstop_req=maxf(hitstop_req,lerpf(0.035,0.055,(strength-0.45)/0.55))
   scrape_intensity=maxf(scrape_intensity,0.45*strength)
   scrape_side=side
  near=map.nearest(pos)

 # Surface detection & bridge expansion joints
 _update_surface(false)

 # Road elevation, slope rate-of-change & vertical spring-damper suspension
 var new_height=near[0].at(near[1]).y
 var raw_slope=near[0].slope(near[1])*forward().dot(near[4])
 height=new_height
 grade=lerpf(grade,raw_slope,1.-exp(-h*9.))
 var road_vy=raw_slope*v
 var road_ay=clampf((road_vy-_prev_road_vy)/maxf(0.001,h),-24.0,24.0)
 _prev_road_vy=road_vy

 var stiff_mul=1.0+_stiffness*0.35
 var k_spring=42.0*stiff_mul
 var c_damp=8.8*sqrt(stiff_mul)
 if airborne:
  air_time+=h
  _world_vy-=9.81*h
  _world_y+=_world_vy*h
  susp_y=_world_y-height
  susp_v=_world_vy-road_vy
  if susp_y<=0.0:
   airborne=false
   last_air_time=air_time
   var drop_spd=maxf(0.,-susp_v)
   landing_shock=clampf(drop_spd/7.0,0.,1.)
   susp_y=clampf(susp_y,-0.15,0.)
   susp_v=-drop_spd*0.42
   air_time=0.
 else:
  var crest_kick=-road_ay*1.85
  # Gentle extra rumble chatter on shoulder strip
  var bump_f=sin(odometer*24.0)*0.95 if (surface==2 and s>6.) else 0.0
  var susp_a=-k_spring*susp_y-c_damp*susp_v+crest_kick+bump_f
  susp_v+=susp_a*h
  susp_y+=susp_v*h
  if (susp_y>0.045 and susp_v>0.22 and road_ay<-3.2 and s>34.) or (susp_y>0.075 and susp_v>0.38 and s>22.):
   airborne=true
   air_time=0.
   _world_y=height+susp_y
   _world_vy=road_vy+maxf(susp_v,maxf(0.,-road_ay-2.6)*0.34)
  else:
   susp_y=clampf(susp_y,-0.16,0.08)
   if susp_y<=-0.16 and susp_v<0.:
    susp_v=0.

 # Dynamic chassis pitch & roll for expressive weight transfer
 lateral=lerpf(lateral,yaw*v,h*9.)
 var body_soft=1.0/stiff_mul
 var target_pitch=clampf((accel*0.0024+(0.045 if airborne else 0.)-landing_shock*0.055)*body_soft,-0.075,0.075)
 var target_roll=clampf(-lateral*0.0032*body_soft,-0.085,0.085)
 pitch_angle=lerpf(pitch_angle,target_pitch,1.-exp(-h*14.))
 roll_angle=lerpf(roll_angle,target_roll,1.-exp(-h*13.))

 spin=fmod(spin-v*h/.355,TAU)
 odometer+=h*absf(v)
