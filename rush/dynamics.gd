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
func _init(m,id=0):
 map=m
 model=id
 reset(map.roads[0],map.START)
func reset(r,d,sign_dir=1):
 pos=r.flat(d)
 height=r.at(d).y
 heading=(r.tangent(d)*sign_dir).angle()
 near=map.nearest(pos)
 v=0.;accel=0.;steering=0.;hold=0.;last=0.;reverse_wait=0.;yaw=0.;slip=0.;slide=0.;lateral=0.
 throttle=0.;rpm=960.;gear=1;shift=0.;contact=0.;boost=0.;brake=false;armed=true
 grade=sign_dir*r.slope(d)
func forward():
 return Vector2.from_angle(heading)
func location():
 return Vector3(pos.x,height,pos.y)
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
 reverse_wait=reverse_wait+h if stop and v<=.1 else 0.
 var reverse=reverse_wait>.49
 gas=(gas or nos) and not stop
 hand=hand and s>1.
 assisted=assist==2 and not sprint and v>advice+1. and gas and not hand
 brake=(stop and not reverse) or (gas and v<-.2) or hand or assisted
 var use=nos and gas and armed and not brake and nitro>0 and v>=0
 if use:nitro=maxf(0.,nitro-h/3.85)
 elif s>5:nitro=minf(1.,nitro+h*(.016+.055*slip))
 if nitro<=0:armed=false
 if not nos and nitro>.04:armed=true
 boost=lerpf(boost,1. if use else 0.,1.-exp(-h*10.))
 throttle=lerpf(throttle,1. if (gas and not brake) or reverse else 0.,1.-exp(-h*16.))
 shift=maxf(0.,shift-h)
 if gear<7 and s*GEARS[gear]>8080 and shift<=0:gear+=1;shift=.146
 elif gear>1 and s*GEARS[gear]<4380 and shift<=0:gear-=1;shift=.101
 rpm=lerpf(rpm,clampf(maxf(s*GEARS[gear]+throttle*215.,960.+minf(s/3.,1.)*throttle*1600.),960.,8400.),1.-exp(-h*17.))
 if x==0 or signf(x)!=last:hold=0.
 last=signf(x)
 hold+=h
 # A short input is a trim. Larger steering authority ramps in on sustained input.
 var travel=clampf(hold*sensitivity/(.24+.1*minf(1.,s/36.)),0.,1.)
 var target=x*(.16+.84*travel)
 steering=move_toward(steering,target,h*(11. if x==0 or steering*x<0 else 4.35*sensitivity))
 var grip=cfg[5]*(.78 if near[3]>6.65 else 1.)
 var lat_max=(14.6+minf(6.7,s*s*.00116))*grip
 var yaw_limit=minf(s/4.65,lat_max/maxf(1.,s))
 var desired=steering*yaw_limit*dir*cfg[7]
 if hand:desired*=1.65 if model==4 else 1.49
 var delta=wrapf(near[4].angle()-heading,-PI,PI)
 if absf(delta)>PI*.5:delta=wrapf(delta+PI,-PI,PI)
 if assist and not hand and x==0 and absf(delta)<.48 and v>4. and absf(steering)<.12:
  desired+=clampf(delta*(3.25 if assist==2 else 2.64),-.82*yaw_limit,.82*yaw_limit)
 yaw=lerpf(yaw,desired,1.-exp(-h*(8.8 if hand else 17. if x==0 else 13.)))
 # Give the front tires priority. At the friction limit reduce longitudinal force first.
 var effort=clampf(absf(yaw)*s/lat_max,0.,1.)
 var drive=minf(cfg[3],cfg[4]/maxf(1.,s))*(.18 if shift>.073 else 1.)+6.7*boost
 var power=drive*sqrt(maxf(.09,1.-.94*effort*effort))
 var scrub=effort*effort*maxf(0.,s-21.)*.115
 var force=0.
 if stop and not reverse:force=-14.4 if v>0 else 0.
 elif reverse:force=-5.3
 elif gas and v<-.1:force=14.2
 elif assisted:force=-10.8
 elif gas:force=power
 if hand:force=-dir*8.3
 var drag=.32+s*s*.00045+(.026*s if not gas else 0.)+scrub+(2.2 if near[3]>6.35 else 0.)
 var acc=force-dir*drag-9.81*grade
 var u=v+acc*h
 if (not gas and not reverse and (u*v<=0 or s<.12)) or (stop and not reverse and u<0):u=0.
 var vmax=cfg[6]/3.6
 v=clampf(u,-14.,vmax+9. if use else maxf(vmax,s-h*3.))
 accel=lerpf(accel,(v-dir*s)/h,1.-exp(-10.*h))
 var tail=steering*(.021+.068*effort**4)*(1.24 if model==4 else 1.)
 if hand:tail=clampf(steering*1.04+slide*.51,-.84,.84)
 slide=lerpf(slide,tail*minf(1.,s/12.),1.-exp(-h*(5.2 if hand else 8.6 if assist else 4.8)))
 slip=lerpf(slip,clampf(absf(slide)*1.35+maxf(0.,effort-.88)*2.+(.68 if hand else 0.),0.,1.),h*10.)
 heading=wrapf(heading+yaw*h,-PI,PI)
 var vel=Vector2.from_angle(heading-slide*dir)*v
 pos+=vel*h
 near=map.nearest(pos)
 if near[3]>6.78:
  var normal=(pos-near[2]).normalized()
  pos=near[2]+normal*6.72
  var impact=maxf(0.,vel.dot(normal))
  if impact>2. and contact<=0:contact=.36
  if impact>0.:
   var a=wrapf(near[4].angle()-heading,-PI,PI)
   if absf(a)>PI*.5:a=wrapf(a+PI,-PI,PI)
   heading+=a*(.94 if assist else .73)
   v*=maxf(.14,1.-.92*impact/(s+.05))*.985
   yaw*=.17;slide*=.14;steering*=.67
  near=map.nearest(pos)
 height=near[0].at(near[1]).y
 grade=lerpf(grade,near[0].slope(near[1])*forward().dot(near[4]),1.-exp(-h*9.))
 lateral=lerpf(lateral,yaw*v,h*9.)
 spin=fmod(spin-v*h/.355,TAU)
 odometer+=h*absf(v)
