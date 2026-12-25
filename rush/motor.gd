extends Node
const SOUND=[
 preload("res://assets/idle.wav"),
 preload("res://assets/mid.wav"),
 preload("res://assets/high.wav"),
 preload("res://assets/road.wav"),
 preload("res://assets/tire.mp3"),
 preload("res://assets/shift.wav"),
 preload("res://assets/bump.wav"),
 preload("res://assets/crash_thud.wav"),
 preload("res://assets/crash_metal.wav"),
 preload("res://assets/crash_debris.wav"),
 preload("res://assets/scrape.wav"),
 preload("res://assets/backfire.wav"),
 preload("res://assets/turbo.wav"),
 preload("res://assets/bov.wav"),
 preload("res://assets/nitro_boom.wav"),
 preload("res://assets/rumble.wav"),
 preload("res://assets/joint.wav"),
 preload("res://assets/whoosh.wav"),
 preload("res://assets/ui_bank.wav"),
 preload("res://assets/ui_break.wav"),
 preload("res://assets/ui_buy.wav"),
]
const IDX_CRASH_THUD=7
const IDX_CRASH_METAL=8
const IDX_CRASH_DEBRIS=9
const IDX_SCRAPE=10
const IDX_BACKFIRE=11
const IDX_TURBO=12
const IDX_BOV=13
const IDX_NITRO_BOOM=14
const IDX_RUMBLE=15
const IDX_JOINT=16
const IDX_WHOOSH=17
const IDX_UI_BANK=18
const IDX_UI_BREAK=19
const IDX_UI_BUY=20
const WAV_LOOPS=[0,1,2,3,IDX_SCRAPE,IDX_TURBO,IDX_RUMBLE]

var players=[]
var previous=1
var hit=false
var gain=0.
var _vol=0.7
var _oneshot_energy=0.
var _last_impact_seq=0
var _prev_backfire=0.
var _prev_bov=0.
var _prev_nitro=0.
var _prev_joint=0.
var _prev_landing=0.
var _scrape_smooth=0.
var _turbo_smooth=0.
var _rumble_smooth=0.

func _ready():
 for i in SOUND.size():
  var p=AudioStreamPlayer.new()
  p.stream=SOUND[i].duplicate()
  if i in WAV_LOOPS and p.stream is AudioStreamWAV:
   p.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
   p.stream.loop_begin=0
   p.stream.loop_end=roundi(p.stream.get_length()*p.stream.mix_rate)
  elif i==4:
   p.stream.loop=true
  p.volume_db=-80
  players.append(p)
  add_child(p)

func silence():
 for p in players:
  p.stop()
 _oneshot_energy=0.
 _scrape_smooth=0.
 _turbo_smooth=0.
 _rumble_smooth=0.

func _stop_driving_channels():
 for i in IDX_UI_BANK:
  if i<players.size() and players[i].playing:
   players[i].stop()
 _scrape_smooth=0.
 _turbo_smooth=0.
 _rumble_smooth=0.

func _exit_tree():
 silence()

func level(i,amount,pitch):
 if i>=players.size():return
 players[i].volume_db=linear_to_db(maxf(.0001,gain*amount))
 players[i].pitch_scale=clampf(pitch,0.25,3.5)

func _play_shot(i: int, linear_amp: float, pitch: float):
 if i>=players.size() or linear_amp<=0.001:return
 var safe_amp=minf(linear_amp,0.50)/(1.0+_oneshot_energy*0.75)
 _oneshot_energy=minf(1.25,_oneshot_energy+safe_amp*0.65)
 players[i].volume_db=linear_to_db(maxf(.0001,safe_amp))
 players[i].pitch_scale=clampf(pitch,0.35,3.0)
 players[i].play()

func play_whoosh(strength: float = 1.0):
 if _vol<=0.005 or players.size()<=IDX_WHOOSH:return
 var s=clampf(strength,0.15,1.0)
 var base_g=maxf(gain,_vol*0.72)
 var amp=base_g*s*0.44
 var p=0.88+0.28*s+randf_range(-0.04,0.04)
 _play_shot(IDX_WHOOSH,amp,p)

func play_ui(kind: String):
 if _vol<=0.005 or players.size()<=IDX_UI_BUY:return
 var idx=-1
 var mul=0.45
 match kind:
  "bank":
   idx=IDX_UI_BANK
   mul=0.46
  "break":
   idx=IDX_UI_BREAK
   mul=0.44
  "buy":
   idx=IDX_UI_BUY
   mul=0.48
  _:
   return
 var p=players[idx]
 p.volume_db=linear_to_db(maxf(.0001,minf(0.55,_vol*mul)))
 p.pitch_scale=1.0
 p.play()

func _sync_optional_loop(idx: int, amt: float, pitch: float, headroom: float):
 if idx>=players.size():return
 var p=players[idx]
 if amt>0.003:
  level(idx,amt*headroom,pitch)
  if not p.playing:
   p.play()
 else:
  if p.playing:
   p.stop()
  p.volume_db=-80

func mix_engine(c,dt,volume,driving,hood):
 _vol=clampf(float(volume),0.,1.)
 _oneshot_energy=maxf(0.,_oneshot_energy-dt*2.4)
 gain=lerpf(gain,_vol*(.72 if driving else 0.),1.-exp(-dt*15.))
 if not driving or _vol<=0.:
  if gain<.0009:
   _stop_driving_channels()
   return
 elif not players[0].playing:
  for j in 5:players[j].play()

 var rev=c.rpm
 var low=clampf((rev-1250.)/1770.,0.,1.)*PI*.5
 var high=clampf((rev-3600.)/3500.,0.,1.)*PI*.5
 var wind=clampf(absf(c.v)/82.,0.,1.)
 var pitch=c.SPEC[c.model][8]
 var cut_mul=0.64 if c.redline_cut>0.5 else 1.0
 var strength=(.39+.32*c.throttle+c.boost*.07)*(.47 if c.shift>.09 else 1.)*(.85 if hood else 1.)*cut_mul

 var a0=(.25+.2*c.throttle)*cos(low)
 var a1=strength*sin(low)*cos(high)
 var a2=strength*.83*sin(high)
 var a3=wind**1.35*(.45 if hood else .37)+c.boost*.17
 var a4=clampf((c.slip-.22)*.89,0.,.55)

 # Optional continuous loops: wall scrape, turbo whine, shoulder rumble
 var scrape_target=clampf(c.scrape_intensity,0.,1.)*0.40 if driving else 0.
 _scrape_smooth=lerpf(_scrape_smooth,scrape_target,1.-exp(-dt*22.))

 var turbo_target=0.
 if driving and c.turbo_lvl>0:
  var spool=clampf((rev-2500.)/5500.,0.,1.)*(0.24+0.76*c.throttle+0.25*c.boost)
  turbo_target=spool*(0.09+0.055*float(c.turbo_lvl))*(0.85 if hood else 1.0)
 _turbo_smooth=lerpf(_turbo_smooth,turbo_target,1.-exp(-dt*14.))

 var rumble_target=(clampf(absf(c.v)/36.,0.,1.)*0.34) if (driving and c.surface==2) else 0.
 _rumble_smooth=lerpf(_rumble_smooth,rumble_target,1.-exp(-dt*18.))

 # Dynamic multi-channel master headroom so mixed peak stays safely < 1.0
 var loop_sum=a0+a1+a2+a3+a4+_scrape_smooth+_turbo_smooth+_rumble_smooth
 var est_total=loop_sum*gain+_oneshot_energy
 var headroom=1.0 if est_total<=0.76 else 0.76/est_total

 level(0,a0*headroom,clampf(rev/1150.,.79,2.4)*pitch)
 level(1,a1*headroom,clampf(rev/5200.,.32,1.64)*pitch)
 level(2,a2*headroom,clampf(rev/5770.,.51,1.49)*pitch)
 level(3,a3*headroom,.68+wind*.57+c.boost*.22)
 level(4,a4*headroom,.79+wind*.27)
 level(5,.51*headroom,pitch)
 level(6,.45*headroom,1.)

 _sync_optional_loop(IDX_SCRAPE,_scrape_smooth,0.84+0.44*wind+0.16*c.scrape_intensity,headroom)
 _sync_optional_loop(IDX_TURBO,_turbo_smooth,0.66+0.76*clampf((rev-2000.)/6400.,0.,1.),headroom)
 _sync_optional_loop(IDX_RUMBLE,_rumble_smooth,0.66+0.64*wind,headroom)

 var prev_shot_e=_oneshot_energy
 if driving and _vol>0.:
  if previous!=c.gear and c.shift>0:
   players[5].play()

  # Velocity-scaled 3-layer crash playback on impact_seq change
  var fired_crash=false
  if c.impact_seq!=_last_impact_seq:
   _last_impact_seq=c.impact_seq
   fired_crash=true
   var imp=clampf(c.impact_strength,0.16,1.0)
   var jit=randf_range(-0.05,0.05)
   var shot_h=gain*headroom
   _play_shot(IDX_CRASH_THUD,shot_h*(0.24+0.42*imp),1.08-0.26*imp+jit)
   if imp>=0.25:
    _play_shot(IDX_CRASH_METAL,shot_h*(0.16+0.40*imp),0.96+0.20*(1.-imp)+jit)
   if imp>=0.45:
    _play_shot(IDX_CRASH_DEBRIS,shot_h*(0.16+0.32*imp),0.92+0.18*imp+jit)
  elif not hit and c.contact>0:
   players[6].play()

  # Exhaust backfire pop
  if c.backfire_pulse>0.2 and c.backfire_pulse>_prev_backfire+0.02:
   var bf_amp=gain*headroom*clampf(c.backfire_pulse,0.25,1.0)*(0.32+0.05*float(c.engine_lvl))
   _play_shot(IDX_BACKFIRE,bf_amp,pitch*randf_range(0.92,1.12))

  # Turbo blow-off valve flutter
  if c.bov_pulse>0.2 and c.bov_pulse>_prev_bov+0.02:
   var bv_amp=gain*headroom*clampf(c.bov_pulse,0.25,1.0)*(0.24+0.05*float(c.turbo_lvl))
   _play_shot(IDX_BOV,bv_amp,randf_range(0.94,1.08))

  # Nitro ignition boom
  if c.nitro_ignite_pulse>0.2 and c.nitro_ignite_pulse>_prev_nitro+0.02:
   _play_shot(IDX_NITRO_BOOM,gain*headroom*0.44,randf_range(0.96,1.04))

  # Bridge expansion joint double-thump
  if c.joint_pulse>0.2 and c.joint_pulse>_prev_joint+0.02:
   var j_amp=gain*headroom*clampf(absf(c.v)/42.,0.22,0.85)*0.32
   _play_shot(IDX_JOINT,j_amp,0.78+0.42*wind)

  # Suspension landing thump
  if not fired_crash and c.landing_shock>0.25 and _prev_landing<=0.18:
   _play_shot(IDX_CRASH_THUD,gain*headroom*(0.16+0.26*c.landing_shock),0.80+0.10*c.landing_shock)

  # Same-frame sidechain ducking on loops if one-shots fired this frame
  if _oneshot_energy>prev_shot_e+0.01:
   var post_total=loop_sum*gain+_oneshot_energy
   if post_total>0.72:
    var h2=0.72/post_total
    level(0,a0*h2,clampf(rev/1150.,.79,2.4)*pitch)
    level(1,a1*h2,clampf(rev/5200.,.32,1.64)*pitch)
    level(2,a2*h2,clampf(rev/5770.,.51,1.49)*pitch)
    level(3,a3*h2,.68+wind*.57+c.boost*.22)
    level(4,a4*h2,.79+wind*.27)
    _sync_optional_loop(IDX_SCRAPE,_scrape_smooth,0.84+0.44*wind+0.16*c.scrape_intensity,h2)
    _sync_optional_loop(IDX_TURBO,_turbo_smooth,0.66+0.76*clampf((rev-2000.)/6400.,0.,1.),h2)
    _sync_optional_loop(IDX_RUMBLE,_rumble_smooth,0.66+0.64*wind,h2)

 _prev_backfire=c.backfire_pulse
 _prev_bov=c.bov_pulse
 _prev_nitro=c.nitro_ignite_pulse
 _prev_joint=c.joint_pulse
 _prev_landing=c.landing_shock
 hit=c.contact>0
 previous=c.gear
