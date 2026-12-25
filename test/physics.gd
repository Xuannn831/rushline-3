extends SceneTree
const Roads=preload("res://roads.gd")
const Car=preload("res://dynamics.gd")
func _init():
 var m=Roads.new()
 for id in 6:
  var data=[]
  for type in 3:
   var c=Car.new(m,id)
   c.v=120/3.6
   for step in 240:c.step(1./120.,1. if step<20 else 0.,type>0,false,false,type==2)
   data.append(c.pos.x)
  var test=Car.new(m,id)
  test.v=120/3.6
  for j in 84:test.step(1./120.,1.,true,false,false,true)
  print(id," tap ",data," boost and turn for 0.7 s ",test.pos.x," yaw ",test.yaw)
 for r in m.courses:print(r.total," ",r.gates.size())
 quit()
