extends SceneTree
var motor
func _initialize():
 call_deferred("begin")
func begin():
 var bus=AudioEffectCapture.new()
 bus.buffer_length=.41
 AudioServer.add_bus_effect(0,bus)
 var c=load("res://dynamics.gd").new(load("res://roads.gd").new())
 motor=load("res://motor.gd").new()
 root.add_child(motor)
 var fail=0
 for v in [0.,12.,34.,66.,83.,-1.]:
  c.v=maxf(0.,v)
  c.rpm=960.+maxf(0.,v)*85.
  c.throttle=1. if v>0 else 0.
  c.boost=1. if v>=80 else 0.
  c.slip=.61 if v==34 else 0.
  motor.mix_engine(c,1.,.7,v>=0,false)
  await create_timer(.13).timeout
  bus.clear_buffer()
  await create_timer(.19).timeout
  var samples=bus.get_buffer(bus.get_frames_available())
  var peak=0.
  var mean=0.
  for s in samples:
   peak=maxf(peak,absf(s.x))
   mean+=s.x*s.x
  var rms=sqrt(mean/maxi(samples.size(),1))
  print("m/s=",v," samples=",samples.size()," peak=",peak," rms=",rms)
  if samples.size()==0 or peak>=1. or (v>=0 and rms<.001) or (v<0. and peak>.001):fail+=1
 for player in motor.players:player.stop()
 await create_timer(.13).timeout
 quit(fail)
