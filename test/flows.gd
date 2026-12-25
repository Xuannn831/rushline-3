extends SceneTree
var g
var fail=0
func _initialize():
 call_deferred("go")
func verify(cond,label):
 if cond:print("OK ",label)
 else:
  print("FAIL ",label)
  fail+=1
func go():
 g=load("res://game.gd").new()
 g.in_test=true
 root.add_child(g)
 g.set_process(false) # Logic-only test. The mix is exercised separately by soundcheck.gd.
 g.nav(KEY_W)
 g.nav(KEY_G)
 for k in 6:
  g.nav(KEY_RIGHT)
  g.nav(KEY_DOWN)
  g.nav(KEY_ENTER)
  verify(g.state=="drive" and g.model==(k+1)%6 and g.c.model==g.model,"garage "+str(k))
  g.nav(KEY_G)
 g.nav(KEY_ESCAPE)
 g.nav(KEY_ESCAPE)
 verify(g.state=="pause","pause")
 g.nav(KEY_ESCAPE)
 g.nav(KEY_C)
 verify(g.hood,"hood")
 g.nav(KEY_F2)
 g.nav(KEY_F1)
 g.nav(KEY_F1)
 g.nav(KEY_F1)
 g.nav(KEY_F3)
 g.nav(KEY_F3)
 g.nav(KEY_F3)
 verify(g.quality==1 and g.assist==1 and g.day,"settings")
 for k in 6:
  g.nav(KEY_M)
  g.activate(k)
  verify(g.state=="drive" and g.c.near[0].id==g.map.destinations[k][0],"map "+str(k))
 g.fast_travel(0)
 for k in 1930:g.drive_step(1./120.,0.,true,false,false,true)
 print("speed before braking ",g.c.v*3.6)
 for k in 970:g.drive_step(1./120.,0.,false,true,false,false)
 print("separate reverse ",g.c.v," trap ",g.cfg.get_value("traps","0",0))
 verify(g.c.v<-.3 and g.cfg.get_value("traps","0",0)>0,"trap and reverse")
 for contest in [false,true]:
  for i in 3:
   g.nav(KEY_Y if contest else KEY_T)
   g.activate(i)
   verify(g.state=="drive" and g.count==3. and g.racers.size()==(4 if contest else 0),"grid setup")
   g.nav(KEY_T if contest else KEY_Y)
   g.nav(KEY_ESCAPE)
   verify(g.contest==contest,"keep active event after entering mode selector")
   var d=0.
   var x=0.
   var gas=true
   var brake=false
   var near=0
   var max_impact=0
   var c=g.c
   var r=g.track
   for j in 36000:
    if g.state=="finish":break
    if j%12==0:
     d=r.progress(c.pos,g.gate)
     var aim=r.flat(d+maxf(10.,c.v*.63))-c.pos
     var angle=c.forward().angle_to(aim)-c.yaw*.105
     x=signf(angle) if absf(angle)>.049 else 0.
     var speed=r.speed_at(d)*.91
     gas=c.v<speed
     brake=c.v>speed+2.
    var impact=c.contact
    g.drive_step(1./120.,x,gas,brake,false,i==0)
    if impact<c.contact:max_impact+=1
    if g.wrong:near+=1
   print("drive ",i," type ",contest," gates ",g.gate,"/",r.gates.size()," place ",g.rank_pos," seconds ",g.elapsed," impacts ",max_impact," off-course ticks ",near)
   verify(g.state=="finish" and g.record(i,contest)>0.,"finish & save")
   g.free_drive()
   await process_frame
 g.contest=true
 g.start(2)
 g.count=0.
 for i in 600:g.drive_step(1./120.,0.,true,false,false,false)
 g.nav(KEY_R)
 verify(g.c.v==0. and g.time_penalty==2.,"race reset")
 g.nav(KEY_ESCAPE)
 g.activate(1)
 verify(g.count>0 and g.time_penalty==0.,"restart grid")
 g.nav(KEY_ESCAPE)
 g.activate(5)
 verify(g.state=="home" and g.event==-1 and g.racers.size()==0,"home")
 var file=ConfigFile.new()
 verify(file.load(g.SAVE)==OK and file.get_value("times","solo1",0.)>0. and file.get_value("times","grid2",0.)>0.,"persist records")
 print("failures ",fail)
 g.engine_sound.silence()
 await create_timer(.14).timeout
 quit(fail)
