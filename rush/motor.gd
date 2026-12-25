extends Node
const SOUND=[preload("res://assets/idle.wav"),preload("res://assets/mid.wav"),preload("res://assets/high.wav"),preload("res://assets/road.wav"),preload("res://assets/tire.mp3"),preload("res://assets/shift.wav"),preload("res://assets/bump.wav")]
var players=[]
var previous=1
var hit=false
var gain=0.
func _ready():
 for i in SOUND.size():
  var p=AudioStreamPlayer.new()
  p.stream=SOUND[i].duplicate()
  if i<=3:
   p.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
   p.stream.loop_begin=0
   p.stream.loop_end=roundi(p.stream.get_length()*p.stream.mix_rate)
  elif i==4:p.stream.loop=true
  p.volume_db=-80
  players.append(p)
  add_child(p)
func silence():
 for p in players:p.stop()
func _exit_tree():
 silence()
func level(i,amount,pitch):
 players[i].volume_db=linear_to_db(maxf(.0001,gain*amount))
 players[i].pitch_scale=pitch
func mix_engine(c,dt,volume,driving,hood):
 gain=lerpf(gain,volume*(.72 if driving else 0.),1.-exp(-dt*15.))
 if not driving or volume<=0.:
  if gain<.0009:
   if players[0].playing:silence()
   return
 elif not players[0].playing:
  for j in 5:players[j].play()
 var rev=c.rpm
 var low=clampf((rev-1250.)/1770.,0.,1.)*PI*.5
 var high=clampf((rev-3600.)/3500.,0.,1.)*PI*.5
 var wind=clampf(absf(c.v)/82.,0.,1.)
 var pitch=c.SPEC[c.model][8]
 var strength=(.39+.32*c.throttle+c.boost*.07)*(.47 if c.shift>.09 else 1.)*(.85 if hood else 1.)
 level(0,(.25+.2*c.throttle)*cos(low),clampf(rev/1150.,.79,2.4)*pitch)
 level(1,strength*sin(low)*cos(high),clampf(rev/5200.,.32,1.64)*pitch)
 level(2,strength*.83*sin(high),clampf(rev/5770.,.51,1.49)*pitch)
 level(3,wind**1.35*(.45 if hood else .37)+c.boost*.17,.68+wind*.57+c.boost*.22)
 level(4,clampf((c.slip-.22)*.89,0.,.55),.79+wind*.27)
 level(5,.51,pitch)
 level(6,.45,1.)
 if driving and volume>0 and previous!=c.gear and c.shift>0:players[5].play()
 if driving and volume>0 and not hit and c.contact>0:players[6].play()
 hit=c.contact>0
 previous=c.gear
