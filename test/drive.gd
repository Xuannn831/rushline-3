extends SceneTree
const Roads=preload("res://roads.gd")
const Car=preload("res://dynamics.gd")
func _init():
 var m=Roads.new()
 var fail=0
 for road in m.roads:
  print(road.id," ",road.planar[0]," ",road.planar[-1]," length ",road.total)
 for k in 3:
  var track=m.courses[k]
  for id in 6:
   var c=Car.new(m,id)
   c.reset(track,0)
   var d=0.
   var index=0
   var touches=0
   var peak=0.
   var last=0.
   var x=0.
   var gas=true
   var brake=false
   for frame in 48000:
    if frame%12==0:
     d=track.progress(c.pos,index)
     var aim=track.flat(d+maxf(10.,c.v*.63))-c.pos
     var angle=c.forward().angle_to(aim)-c.yaw*.105
     x=signf(angle) if absf(angle)>.049 else 0.
     var speed=track.speed_at(d)*.91
     gas=c.v<speed
     brake=c.v>speed+2.
     if frame%1200==0:
      if frame>0 and d-last<3:break
      last=d
    var p=c.pos
    var hit=c.contact
    c.step(1./120.,x,gas,brake,false,k==0,k==0)
    if hit<c.contact:touches+=1
    peak=maxf(peak,c.v*3.6)
    if track.passed(track.gates[index],p,c.pos):
     index+=1
     if index>=track.gates.size():break
   if index<track.gates.size():fail+=1
   print(k," model ",id," gates ",index,"/",track.gates.size()," seconds %.2f  top %.1f  impacts %d"%[c.t,peak,touches]," d ",int(d)," near ",c.near[0].id,"/",int(c.near[1]))
 quit(fail)
