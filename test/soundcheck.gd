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
 # Verify new crash, scrape, turbo, backfire, nitro ignition, and whoosh channels don't clip
 var fx_cases=["crash_scrape","turbo_bov","backfire_nitro","whoosh_ui"]
 for case_name in fx_cases:
  c.v=62.
  c.rpm=7600.
  c.throttle=1.
  c.boost=0.
  c.slip=0.25
  c.scrape_intensity=0.
  c.turbo_lvl=0
  c.engine_lvl=0
  c.backfire_pulse=0.
  c.bov_pulse=0.
  c.nitro_ignite_pulse=0.
  c.joint_pulse=0.
  c.landing_shock=0.
  motor.mix_engine(c,.05,.7,true,false)
  if case_name=="crash_scrape":
   c.impact_seq+=1
   c.impact_strength=0.95
   c.scrape_intensity=0.85
  elif case_name=="turbo_bov":
   c.turbo_lvl=3
   c.bov_pulse=1.0
  elif case_name=="backfire_nitro":
   c.engine_lvl=3
   c.boost=1.0
   c.backfire_pulse=1.0
   c.nitro_ignite_pulse=1.0
  elif case_name=="whoosh_ui":
   motor.play_whoosh(1.0)
   motor.play_ui("bank")
  bus.clear_buffer()
  motor.mix_engine(c,.05,.7,true,false)
  await create_timer(.22).timeout
  var fx_samples=bus.get_buffer(bus.get_frames_available())
  var fx_peak=0.
  var fx_mean=0.
  for s in fx_samples:
   fx_peak=maxf(fx_peak,absf(s.x))
   fx_mean+=s.x*s.x
  var fx_rms=sqrt(fx_mean/maxi(fx_samples.size(),1))
  print("fx=",case_name," samples=",fx_samples.size()," peak=",fx_peak," rms=",fx_rms)
  if fx_samples.size()==0 or fx_peak>=1. or fx_rms<.001:fail+=1
 for player in motor.players:player.stop()
 await create_timer(.13).timeout
 quit(fail)
