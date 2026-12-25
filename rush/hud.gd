extends Control
const UI=preload("res://assets/ui.otf")
const D=preload("res://assets/display.ttf")
const B=preload("res://assets/body.ttf")
const W=Color("f8fcff")
const LABEL=Color("b9cedd")
const MINT=Color("c2ff35")
const SKY=Color("40eaff")
const ACCENT=Color("ff641b")
const DARK=Color("08111e")
const GLASS=Color("071320d7")
const DEG=PI/180.
var g
var targets=[]
var cache={}
func fmt(value):
 if value<=0.:return "--:--.---"
 var n=roundi(value*1000.)
 return "%02d:%02d.%03d"%[n/60000,(n/1000)%60,n%1000]
func txt(s,x,y,sz=18,col=W,font=UI,align=0):
 var p=Vector2(x,y)
 if align!=0:p.x-=font.get_string_size(str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x*(.5 if align==1 else 1.)
 draw_string(font,p.round(),str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)
func rect(x,y,w,h,col):
 draw_rect(Rect2(x,y,w,h),col)
func stripe(x,y,w,h,col,slant=10.):
 draw_colored_polygon(PackedVector2Array([Vector2(x+slant,y),Vector2(x+w+slant,y),Vector2(x+w,y+h),Vector2(x,y+h)]),col)
func grad(x,y,w,h,a,b,vertical=false):
 var colors=PackedColorArray([a,a,b,b] if vertical else [a,b,b,a])
 draw_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+w,y),Vector2(x+w,y+h),Vector2(x,y+h)]),colors)
func logo(x,y,k=1.):
 for i in 3:stripe(x+15*k*i,y,10*k,29*k,ACCENT if i==2 else W,10*k)
func hit(x,y,w,h,kind,i):
 targets.append([Rect2(x,y,w,h),kind,i])
func point(pos,click):
 for a in targets:
  if not a[0].has_point(pos):continue
  var i=a[2]
  if a[1]=="row":
   g.row=i
   if click:g.activate(i)
  elif click:
   match a[1]:
    "car":g.choose_model(i)
    "paint":g.show_car(g.show_model,i)
    "go":g.take_car()
    "back":g.back()
    "race":g.contest=i
    "set":g.adjust(i,-1)
  return
func items():
 match g.state:
  "home":return ["自由驾驶","我的车库","赛事中心","海岛地图","游戏设置","退出游戏"]
  "pause":return ["继续驾驶","重新比赛" if g.event>=0 else "我的车库","赛事中心","海岛地图","游戏设置","返回主菜单"]
  "events":return g.map.RACE_NAMES
  "settings":return ["画面质量","驾驶辅助","转向灵敏度","音量","天空","驾驶视角","全屏","对手难度","返回"]
  "finish":return ["再跑一次","自由驾驶","返回主菜单"]
  "map":
   var list=[]
   for d in g.map.destinations:list.append(g.map.NAMES[d[0]])
   return list
 return [""]
func badge(x,y,s,w=44):
 rect(x,y,w,24,Color("314356cd"))
 txt(s,x+w*.5,y+18,15,W,B,1)
func footer(title):
 grad(0,646,1280,74,Color("040b1400"),Color("040b14f3"),true)
 if g.state!="home":
  badge(50,668,"ESC",46)
  txt("返回",107,686,15)
  hit(38,660,120,43,"back",0)
 txt(title,53 if g.state=="home" else 204,686,15,LABEL)
 txt("RUSHLINE   /   AZURE COAST    •    03",1225,686,18,W,D,2)
func heading(en,cn):
 logo(54,49,.76)
 txt(en,109,69,17,LABEL,B)
 txt(cn,51,136,47,W)
func main_menu():
 grad(0,0,823,720,Color("040b14fd"),Color("040b1400"))
 grad(0,0,397,720,Color("040b147f"),Color("040b1400"))
 var home=g.state=="home"
 logo(56,58)
 txt("AZURE COAST",123,81,22,W,B)
 txt("蔚蓝海岸",318,81,17,W)
 if home:
  txt("RUSHLINE",47,193,124,W,D)
  txt("03",496,144,32,ACCENT,D)
 else:txt("暂停驾驶",53,177,57,W)
 var hotkeys=["W","G","T  /  Y","M","", ""] if home else ["ESC","" if g.event>=0 else "G","T  /  Y","M","",""]
 var names=items()
 for i in names.size():
  var focus=i==g.row
  var y=231+i*60
  stripe(53,y,315,52,ACCENT if focus else Color("142537b8"))
  if focus:stripe(42,y,6,52,W)
  txt(names[i],84,y+34,21,W)
  txt(hotkeys[i],346,y+33,18,W if focus else LABEL,B,2)
  hit(50,y,331,57,"row",i)
 grad(662,506,618,144,Color("060f1b00"),Color("060f1baf"))
 txt(g.Drive.NAMES[g.model],1218,567,53,W,D,2)
 txt(g.Drive.TAGS[g.model],1216,604,18,W,UI,2)
 rect(1229,530,4,76,ACCENT)
 footer("方向键  选择        ENTER  确认        F11  全屏")
func garage():
 grad(0,0,704,720,Color("040c18ff"),Color("040c1800"))
 grad(0,430,1280,290,Color("030c1900"),Color("030c19e9"),true)
 heading("GARAGE     /     0%d    OF    06"%(g.show_model+1),"我的车库")
 var i=g.show_model
 var p=g.Drive.SPEC[i]
 txt(g.Drive.NAMES[i],51,210,60,W,D)
 txt(g.Drive.TAGS[i],55,248,19,SKY)
 for j in 3:
  var v=[p[6]/370.,(p[3]-6.)/7.,(p[5]-.65)/.5][j]
  var y=291+j*48
  txt(["标称极速","起步动力","弯道抓地"][j],55,y,16)
  rect(151,y-10,138,7,Color("4a5466"))
  rect(151,y-10,138*v,7,W)
  txt(["%d km/h"%p[6],"%.1f"%p[3],"%.2f"%p[5]][j],390,y,17,LABEL,B,2)
 for j in g.PAINTS.size():
  var x=58+j*42
  if j==g.show_paint:draw_rect(Rect2(x-4,418,38,38),W,false,2.)
  rect(x,422,30,30,Color(g.PAINTS[j]))
  hit(x-4,418,39,39,"paint",j)
 stripe(55,493,318,52,ACCENT)
 txt("驾驶此车",84,527,20)
 txt("ENTER",351,527,18,W,B,2)
 hit(55,493,326,52,"go",0)
 for j in 6:
  var x=50+196*j
  stripe(x,580,186,53,Color("f7faff") if i==j else GLASS)
  rect(x+16,598,6,18,Color(g.PAINTS[g.paints[j]]))
  txt(g.Drive.NAMES[j],x+34,615,24,DARK if i==j else W,D)
  hit(x,580,191,54,"car",j)
 footer("左右键  换车        上下键  车漆        ENTER  出发")
func settings():
 heading("PREFERENCES","游戏设置")
 var labels=items()
 var values=[g.QUALITY[g.quality],g.ASSIST[g.assist],g.FEEL[g.feel],str(g.volume*10)+"%","晴天" if g.day else "日落","车头" if g.hood else "跟车","开" if g.fullscreen else "关",["休闲","标准","挑战"][g.skill],""]
 for i in labels.size():
  var y=163+52*i
  stripe(53,y,528,45,ACCENT if i==g.row else Color("1a3044cb"))
  txt(labels[i],79,y+30,18)
  if i<8:
   txt(values[i],426,y+30,18,W,UI,1)
   txt("<",300,y+30,21,W,B)
   txt(">",551,y+30,21,W,B)
   hit(266,y,66,47,"set",i)
  hit(52,y,542,49,"row",i)
 txt("驾驶按键",694,139,26)
 var controls=[["W  /  S","油门  /  刹车，停稳后按住倒车"],["A  /  D","轻点微调，按住持续转向"],["SHIFT","氮气加速"],["SPACE","手刹漂移"],["C  /  R","切换视角  /  车辆复位"],["T  /  Y","计时赛  /  电脑竞速"],["G  /  M","自由换车  /  地图传送"],["F1  /  F2","画质  /  晴天与日落"],["F3  /  F4","驾驶辅助  /  静音"],["F11  /  ESC","全屏  /  暂停与返回"]]
 for i in controls.size():
  txt(controls[i][0],695,186+i*39,18,SKY,B)
  txt(controls[i][1],848,186+i*39,17)
 txt("对手难度在下一场比赛生效",694,608,16,LABEL)
 footer("上下键  选择        左右键  调节        自动保存")
func worldpoint(p):
 return Vector2(938.,346.)+(p-Vector2(-500.,-492.))*.245
func overview():
 rect(666,39,548,608,Color("102435b8"))
 for j in 10:
  rect(686+j*56,39,1,608,Color("65809524"))
  rect(666,58+j*63,548,1,Color("65809524"))
 var sel=g.state=="events"
 txt("N",701,94,20,W,B,1)
 draw_line(Vector2(701,53),Vector2(701,72),W,2.)
 for r in g.map.roads:
  if not cache.has(r):
   var route=PackedVector2Array()
   for p in r.planar:route.append(worldpoint(p))
   cache[r]=route
  draw_polyline(cache[r],Color("7591a5"),4.,true)
 if sel:
  var r=g.map.courses[g.row]
  if not cache.has(r):
   var poly=PackedVector2Array()
   for p in r.planar:poly.append(worldpoint(p))
   cache[r]=poly
  draw_polyline(cache[r],MINT,6.,true)
  var p0=cache[r][0]
  draw_circle(p0,11,DARK)
  draw_circle(p0,7,MINT)
  if g.row!=2:draw_circle(cache[r][-1],7,ACCENT)
  txt("起点",p0.x+17,p0.y+5,15)
 else:
  for i in g.map.destinations.size():
   var a=g.map.destinations[i]
   var p=worldpoint(g.map.roads[a[0]].flat(a[1]))
   draw_circle(p,13,ACCENT if g.row==i else DARK)
   txt(str(i+1),p.x,p.y+6,16,W,B,1)
  for a in g.map.traps:
   var p=worldpoint(g.map.roads[a[0]].flat(a[1]))
   draw_circle(p,6,SKY)
  var me=worldpoint(g.c.pos)
  draw_arc(me,16,0,TAU,28,W,2.,true)
  txt("测速点",1148,618,15,SKY)
  draw_circle(Vector2(1133,612),5,SKY)
func destinations():
 heading("ISLAND   /   FAST TRAVEL","海岛地图")
 overview()
 for i in g.map.destinations.size():
  var y=176+i*61
  stripe(55,y,475,51,ACCENT if i==g.row else Color("1a3044cb"))
  txt("0"+str(i+1),80,y+33,22,W,D)
  txt(items()[i],148,y+34,20)
  if i==g.row:txt("传送  >",503,y+33,17,W,UI,2)
  hit(56,y,482,56,"row",i)
 txt("确认传送会结束当前比赛" if g.event>=0 else "白圈为当前位置，蓝点为测速门",57,594,17,LABEL)
 footer("上下键  选择地点        ENTER  传送")
func events():
 heading("RACE   /   SELECT","赛事中心")
 overview()
 for i in 2:
  stripe(55+i*256,170,246,53,ACCENT if int(g.contest)==i else Color("264257"))
  txt(["T    计时赛","Y    电脑竞速"][i],180+i*256,205,20,W,UI,1)
  hit(55+i*256,170,246,53,"race",i==1)
 for i in 3:
  var y=248+i*106
  stripe(55,y,500,94,Color("e8f5ff") if i==g.row else Color("193043e7"))
  var col=DARK if i==g.row else W
  var r=g.map.courses[i]
  txt(items()[i],80,y+39,24,col)
  txt("%.2f km   /   %d 个检查点"%[r.total/1000.,r.gates.size()],81,y+74,16,col)
  txt("个人最佳",521,y+34,14,col,UI,2)
  txt(fmt(g.record(i,g.contest)),522,y+75,34,col,D,2)
  hit(54,y,507,96,"row",i)
 txt(["长直道，试试起步就按住 Shift","提前减速，山顶路口转入雨林小径","经过大桥、山地和小镇后返回起点"][g.row],54,610,18,LABEL)
 footer("左右键  模式        上下键  赛道        ENTER  开赛")
func results():
 heading("FINISH   /   "+["TIME TRIAL","RACE"][int(g.contest)],g.map.RACE_NAMES[g.event])
 if g.contest:txt("第 %d 名   /   5"%g.rank_pos,58,200,30,MINT)
 else:txt("完成全部检查点",58,200,25,MINT)
 txt(fmt(g.elapsed+g.time_penalty),49,307,115,W,D)
 txt("个人新纪录" if g.pb else "个人最佳    "+fmt(g.old),58,356,25,SKY)
 txt("最高车速  %d km/h       罚时  +%.0f 秒"%[roundi(g.peak),g.time_penalty],57,399,19,LABEL)
 if g.fps_avg>0:
  txt("平均 %d FPS      低帧参考 %d FPS"%[g.fps_avg,g.fps_low],58,431,17,W)
 for i in 3:
  var y=454+i*61
  stripe(53,y,340,51,ACCENT if i==g.row else GLASS)
  txt(items()[i],83,y+34,20)
  hit(52,y,348,55,"row",i)
 footer("上下键  选择        ENTER  确认")
func gauge(c):
 var center=Vector2(1121,563)
 var start=133.*DEG
 var span=275.*DEG
 var rev=clampf(c.rpm/8400.,0.,1.)
 var redline=Color("ff5c43")
 draw_circle(center,115.,Color("041121b8"),true,-1,true)
 draw_arc(center,113,start,start+span,85,Color("e3edff55"),2,true)
 draw_arc(center,104,start,start+span,85,Color("526279"),8,true)
 draw_arc(center,104,start+span*.874,start+span,25,Color("ef5539"),8,true)
 draw_arc(center,104,start,start+span*rev,68,redline if rev>.893 else W,8,true)
 for i in 41:
  var v=Vector2.from_angle(start+span*i/40.)
  draw_line(center+v*(86. if i%5==0 else 91.),center+v*95.,W,2. if i%5==0 else 1.,true)
 var rpm=Vector2.from_angle(start+span*rev)
 draw_line(center+rpm*82,center+rpm*113,ACCENT,4.,true)
 txt("%03d"%roundi(absf(c.v)*3.6),1120,584,86,W,D,1)
 txt("KM/H",1120,608,16,LABEL,B,1)
 stripe(1104,492,30,29,ACCENT,5)
 txt("R" if c.v<-.1 else str(c.gear),1122,515,25,W,D,1)
 for j in 15:
  stripe(1041+j*10,634,8,10,SKY if j<roundi(c.nitro*15) else Color("476271"),3)
 txt("NITRO",1120,664,14,W,B,1)
func minimap(c):
 var p=Vector2(146,567)
 draw_circle(p,109,Color("051323c4"),true,-1,true)
 draw_arc(p,108,0.,TAU,80,Color("e9f7ff67"),2,true)
 var k=.61-.0023*minf(86.,absf(c.v))
 var rot=-c.heading-PI*.5
 var scale_sq=99.*99./(k*k)
 var lines=g.map.roads.duplicate()
 if g.event>=0:lines.append(g.track)
 for line in lines:
  var active=line==g.track
  var v=line.planar
  var part=PackedVector2Array()
  var tint=MINT if active else Color("bbccda")
  var w=4. if active else 7.
  for j in range(0,v.size(),3):
   var a=v[j]-c.pos
   if a.length_squared()<scale_sq:part.append(p+a.rotated(rot)*k)
   elif part.size()>0:
    if part.size()>1:draw_polyline(part,tint,w,true)
    part.clear()
  if part.size()>1:draw_polyline(part,tint,w,true)
 if g.event>=0:
  var target=(g.track.flat(g.track.gates[g.gate])-c.pos).rotated(rot)*k
  if target.length()<99:
   draw_circle(p+target,8.,DARK)
   draw_circle(p+target,5.,MINT)
  for b in g.racers:
   var delta=(g.track.flat(b.d)-c.pos).rotated(rot)*k
   if delta.length()<99.:draw_circle(p+delta,4.,ACCENT)
 else:
  for a in g.map.traps:
   var delta=(g.map.roads[a[0]].flat(a[1])-c.pos).rotated(rot)*k
   if delta.length()<99.:draw_circle(p+delta,5.,SKY)
 var north=p+Vector2.UP.rotated(rot)*101.
 draw_circle(north,11,DARK)
 txt("N",north.x,north.y+5,14,W,B,1)
 for i in [1.22,1.]:
  draw_colored_polygon(PackedVector2Array([p+Vector2(0,-15)*i,p+Vector2(10,11)*i,p+Vector2(0,6)*i,p+Vector2(-10,11)*i]),DARK if i>1. else SKY)
func driving():
 var c=g.c
 var speed=absf(c.v)
 var drag=clampf((speed-37.)*.014+c.boost*.54,0.,1.)
 if drag>.02:
  for i in 32:
   var a=Vector2.from_angle(i*2.4)
   var r=fposmod(g.t*(1.9+drag*1.42)+i*.731,1.)
   var q=a*Vector2(680.,410.)
   var p=Vector2(640,322)+q*(.65+r*.5)
   draw_line(p,p+q*(.048+.23*drag),Color(.83,.94,1.,.17*drag*r),1.45,true)
 grad(0,0,1280,133,Color("02091589"),Color("02091500"),true)
 grad(0,545,1280,175,Color("02091500"),Color("02091591"),true)
 stripe(33,31,246,64,GLASS)
 stripe(28,31,5,64,ACCENT)
 txt("FREE DRIVE" if g.event<0 else "GRID RACE" if g.contest else "TIME TRIAL",56,56,16,SKY,B)
 txt(g.map.NAMES[c.near[0].id] if g.event<0 else g.map.RACE_NAMES[g.event],55,83,21)
 if g.event>=0:
  txt("%d / %d"%[g.gate,g.track.gates.size()],257,80,23,W,D,2)
  stripe(991,30,250,64,GLASS)
  txt(fmt(g.elapsed+g.time_penalty),1226,78,45,W,D,2)
  txt("%d/5"%g.rank_pos if g.contest else "TIME",1018,73,23,MINT,D)
  var left=maxf(0.,g.track.gates[g.gate]-g.distance)
  var goal="终点" if g.gate+1==g.track.gates.size() else "检查点"
  stripe(539,31,192,51,GLASS)
  txt(goal,572,65,18,MINT)
  txt("%d m"%ceili(left),712,66,27,W,D,2)
  rect(548,80,187,3,Color("8994aa"))
  rect(548,80,187*g.distance/g.track.total,3,MINT)
  if g.count>0:
   draw_circle(Vector2(640,233),69,GLASS)
   txt(str(ceili(g.count)),639,271,109,MINT,D,1)
  elif g.wrong:
   stripe(480,162,312,46,DARK)
   txt("偏离赛道     R  返回检查点附近",640,193,17,Color("ff955d"),UI,1)
 else:
  stripe(1028,31,218,42,GLASS)
  txt(g.Drive.NAMES[g.model],1052,60,21,W,D)
  txt("%d FPS"%Engine.get_frames_per_second(),1228,59,15,SKY,B,2)
  if g.trap_i>=0 and g.msgtime<=0:
   var a=g.map.traps[g.trap_i]
   stripe(474,35,324,44,GLASS)
   txt("测速门   %d m      目标   %d km/h"%[ceili(g.trap_dist),a[2]],640,64,17,SKY,UI,1)
 if c.advice<64. and c.v>maxf(c.advice-9.,9.) and g.event!=0 and g.count<=0:
  stripe(37,108,232,40,GLASS)
  txt(("辅助制动" if c.assisted else "右弯  >" if c.next_bend>0 else "<  左弯")+"     %d km/h"%int(c.advice*3.6),155,135,17,Color("ff9658") if c.v>c.advice else W,UI,1)
 if g.msgtime>0. and not g.wrong:
  var w=clampf(UI.get_string_size(g.text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+65,132.,754.)
  stripe(633-w*.5,113,w,50,GLASS)
  txt(g.text,640,146,20,MINT,UI,1)
 minimap(c)
 gauge(c)
 if g.remind>0. and g.event<0 and speed<25.:
  stripe(290,635,690,43,GLASS)
  txt("W  加速     A / D  转向     S  刹车     Shift  氮气     G  换车     T  比赛     ESC  暂停",640,663,16,W,UI,1)
 elif g.event<0:
  txt("G   车库       M   地图       T   计时       Y   竞速",640,687,15,W,UI,1)
func _draw():
 targets.clear()
 match g.state:
  "home","pause":main_menu()
  "garage":garage()
  "drive":driving()
  "finish":
   grad(0,0,936,720,Color("030d1aff"),Color("06121d12"))
   results()
  _:
   rect(0,0,1280,720,Color("061323e5"))
   match g.state:
    "events":events()
    "map":destinations()
    "settings":settings()
