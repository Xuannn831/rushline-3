extends Control
const UI=preload("res://assets/ui.otf")
const D=preload("res://assets/display.ttf")
const B=preload("res://assets/body.ttf")
const W=Color("f8fcff")
const LABEL=Color("b9cedd")
const MINT=Color("c2ff35")
const SKY=Color("40eaff")
const ACCENT=Color("ff641b")
const GOLD=Color("ffd43b")
const MAGENTA=Color("ff3ad4")
const RED_WARN=Color("ff4b4b")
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
  elif a[1]=="gupg":
   g.garage_row=i
   if click:g.buy_upgrade_row(i)
  elif a[1]=="gcust_l":
   g.garage_row=i
   if click:g.adjust_custom_row(i,-1)
  elif a[1]=="gcust_r":
   g.garage_row=i
   if click:g.adjust_custom_row(i,1)
  elif click:
   match a[1]:
    "car":g.choose_model(i)
    "paint":g.show_car(g.show_model,i)
    "go":g.take_or_buy_car()
    "back":g.back()
    "race":g.contest=i
    "set":g.adjust(i,-1)
    "gtab":g.set_garage_tab(i)
    "starter_pick":g.choose_starter(i)
    "starter_go":g.confirm_starter()
  return

func items():
 match g.state:
  "home":return ["自由驾驶","我的车库","赛事中心","海岛地图","游戏设置","退出游戏"]
  "pause":return ["继续驾驶","重新比赛" if g.event>=0 else "我的车库","赛事中心","海岛地图","游戏设置","返回主菜单"]
  "events":return g.map.RACE_NAMES
  "settings":return ["画面质量","驾驶辅助","转向灵敏度","换挡模式","速度感强度","车流密度","天空时段","驾驶视角","音量","对手难度","全屏","沙盒全解锁","返回"]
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

func draw_career_badge(x,y,w=296):
 stripe(x,y,w,56,GLASS,8)
 if g.prog.sandbox:
  stripe(x,y,5,56,SKY,8)
  txt("沙盒全解锁",x+22,y+26,17,SKY)
  txt("全车与改装免费体验",x+22,y+47,13,LABEL)
 else:
  stripe(x,y,5,56,GOLD,8)
  txt("LV.%d"%g.prog.level,x+22,y+28,22,SKY,D)
  txt("%d CR"%g.prog.cr,x+w-14,y+28,22,GOLD,D,2)
  rect(x+22,y+38,w-38,5,Color("26394c"))
  rect(x+22,y+38,(w-38)*g.prog.level_progress(),5,MINT)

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
 if g.prog.starter_picked or g.prog.sandbox:
  draw_career_badge(938,44,296)
 var hotkeys=["W","G","T  /  Y","M","",""] if home else ["ESC","" if g.event>=0 else "G","T  /  Y","M","",""]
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
 if home and not g.prog.starter_picked and not g.prog.sandbox:
  txt("按 W 或点击自由驾驶领取首台座驾",1216,632,14,GOLD,UI,2)
 rect(1229,530,4,76,ACCENT)
 footer("方向键  选择        ENTER  确认        F11  全屏")

func starter():
 grad(0,0,760,720,Color("040c18f5"),Color("040c1800"))
 grad(0,480,1280,240,Color("030c1900"),Color("030c19e8"),true)
 heading("CAREER   /   FIRST RIDE","选择你的首台座驾")
 txt("免费领取一辆入门跑车，并获赠 2500 CR 启动资金开启海岛生涯",54,174,17,LABEL)
 var roles=["后驱漂移入门","四驱抓地入门"]
 var notes=["灵活甩尾，山道漂移区利器","稳健抓地，高速与竞速全能"]
 for idx in 2:
  var cid=g.Progression.STARTERS[idx]
  var spec=g.Drive.SPEC[cid]
  var active=idx==g.starter_idx
  var x=52+idx*284
  var y=206
  stripe(x,y,266,292,Color("162b40ee") if active else Color("0a1826d4"),8)
  stripe(x,y,266,5,ACCENT if active else Color("3b5268"),8)
  txt(roles[idx],x+22,y+34,15,GOLD if active else SKY)
  txt(g.Drive.NAMES[cid],x+22,y+74,34,W,D)
  txt(notes[idx],x+22,y+104,14,LABEL)
  for j in 3:
   var v=[spec[6]/370.,(spec[3]-6.)/7.,(spec[5]-.65)/.5][j]
   var by=y+142+j*42
   txt(["标称极速","起步动力","弯道抓地"][j],x+22,by,14,LABEL)
   txt(["%d km/h"%spec[6],"%.1f"%spec[3],"%.2f"%spec[5]][j],x+244,by,15,W,B,2)
   rect(x+22,by+8,222,6,Color("324557"))
   rect(x+22,by+8,222*clampf(v,0.,1.),6,MINT if active else W)
  txt("已选中" if active else "点击预览",x+22,y+276,14,MINT if active else LABEL)
  hit(x,y,266,292,"starter_pick",idx)
 stripe(52,528,364,56,ACCENT)
 txt("领取座驾并出发",86,563,21,W)
 txt("ENTER",392,563,18,W,B,2)
 hit(52,528,370,56,"starter_go",0)
 footer("左右键  切换座驾        ENTER  确认领取        ESC  返回")

func draw_stat_bars(car_id,x,y,w=340,compact=false):
 var base=g.Drive.SPEC[car_id]
 var eff=g.prog.effective_stats(car_id)
 var rows=[
  ["标称极速",base[6]/420.,float(eff.top_speed)/420.,"%d km/h"%roundi(float(eff.top_speed))],
  ["起步动力",(base[3]-6.)/9.,(float(eff.launch)-6.)/9.,"%.1f"%float(eff.launch)],
  ["弯道抓地",(base[5]-.65)/.65,(float(eff.grip)-.65)/.65,"%.2f"%float(eff.grip)],
 ]
 var step=34 if compact else 44
 var bar_x=x+(86 if compact else 92)
 var bar_w=w-(172 if compact else 186)
 for j in 3:
  var ry=y+j*step
  var bv=clampf(rows[j][1],0.,1.)
  var ev=clampf(rows[j][2],0.,1.)
  txt(rows[j][0],x,ry,15 if compact else 16,LABEL if compact else W)
  rect(bar_x,ry-9,bar_w,7,Color("3b495c"))
  if ev>=bv:
   rect(bar_x,ry-9,bar_w*bv,7,W)
   if ev>bv+.002:rect(bar_x+bar_w*bv,ry-9,bar_w*(ev-bv),7,MINT)
  else:
   rect(bar_x,ry-9,bar_w*ev,7,W)
   rect(bar_x+bar_w*ev,ry-9,bar_w*(bv-ev),7,ACCENT)
  txt(rows[j][3],x+w,ry,15 if compact else 17,MINT if ev>bv+.004 else (ACCENT if ev<bv-.004 else LABEL),B,2)

func custom_value_label(car_id,r):
 if r==0:return "配色 %d / %d"%[g.show_paint+1,g.PAINTS.size()]
 if r>=1 and r<=6:
  var key=g.Progression.VISUAL_KEYS[r-1]
  var v=g.prog.get_visual(car_id,key)
  match r-1:
   0:return g.Progression.SPOILER_NAMES[v]
   1:return g.Progression.RIM_STYLE_NAMES[v]
   2:return g.Progression.RIM_COLOR_NAMES[v]
   3:return g.Progression.STANCE_NAMES[v]
   4:return g.Progression.FINISH_NAMES[v]
   5:return g.Progression.NEON_NAMES[v]
 var tkey=g.Progression.TUNING_KEYS[r-7]
 var tv=g.prog.get_tuning(car_id,tkey)
 var tag="%+d"%tv if tv!=0 else "0 标准"
 if r==7:return ("偏抓地 " if tv<0 else ("偏漂移 " if tv>0 else ""))+tag
 if r==8:return ("偏加速 " if tv<0 else ("偏极速 " if tv>0 else ""))+tag
 return ("偏柔和 " if tv<0 else ("偏硬朗 " if tv>0 else ""))+tag

func garage():
 grad(0,0,704,720,Color("040c18ff"),Color("040c1800"))
 grad(0,430,1280,290,Color("030c1900"),Color("030c19e9"),true)
 heading("GARAGE     /     0%d    OF    06"%(g.show_model+1),"我的车库")
 draw_career_badge(938,44,296)
 var i=g.show_model
 var unlocked=g.prog.is_unlocked(i)
 var can_buy=g.prog.can_buy_car(i)

 # 3 Garage Tabs
 var tab_names=["1  选车与车漆","2  性能改装","3  外观与调校"]
 for ti in 3:
  var tx=52+ti*162
  var active=ti==g.garage_tab
  stripe(tx,152,154,36,ACCENT if active else Color("172a3ed0"),7)
  txt(tab_names[ti],tx+80,176,15,W if active else LABEL,UI,1)
  hit(tx,152,154,36,"gtab",ti)

 if g.garage_tab==0:
  txt(g.Drive.NAMES[i],51,244,54,W,D)
  txt(g.Drive.TAGS[i],55,274,17,SKY)
  if unlocked:
   var st_txt="沙盒模式可用" if (g.prog.sandbox and not g.prog.owned[i]) else "已拥有"
   txt(st_txt,385,274,15,MINT if g.prog.owned[i] else SKY,UI,2)
  else:
   var lv_ok=g.prog.level>=g.Progression.CAR_REQ_LV[i]
   var lock_txt="售价 %d CR  ·  需要 Lv.%d"%[g.Progression.CAR_PRICES[i],g.Progression.CAR_REQ_LV[i]]
   txt(lock_txt,55,298,15,GOLD if lv_ok else RED_WARN)
  draw_stat_bars(i,55,334 if not unlocked else 318,340,false)
  for j in g.PAINTS.size():
   var px=58+j*42
   if j==g.show_paint:draw_rect(Rect2(px-4,442,38,38),W,false,2.)
   rect(px,446,30,30,Color(g.PAINTS[j]))
   hit(px-4,442,39,39,"paint",j)
  var btn_col=ACCENT if (unlocked or can_buy) else Color("2b3c4ed0")
  var btn_lbl="驾驶此车" if unlocked else ("购入车辆  %d CR"%g.Progression.CAR_PRICES[i] if can_buy else ("需要 Lv.%d 解锁"%g.Progression.CAR_REQ_LV[i] if g.prog.level<g.Progression.CAR_REQ_LV[i] else "金币不足  %d CR"%g.Progression.CAR_PRICES[i]))
  stripe(55,500,330,52,btn_col)
  txt(btn_lbl,82,534,19,W if (unlocked or can_buy) else LABEL)
  if unlocked or can_buy:txt("ENTER",362,534,17,W,B,2)
  hit(55,500,336,52,"go",0)
 elif g.garage_tab==1:
  # Right side live performance summary
  stripe(902,114,332,148,GLASS,8)
  txt(g.Drive.NAMES[i],922,146,24,W,D)
  txt("性能实时对比",1218,144,14,SKY,UI,2)
  draw_stat_bars(i,922,178,296,true)
  # Left side 6 upgrade parts (+ optional sandbox max all)
  var count=7 if g.prog.sandbox else 6
  for r in count:
   var y=206+r*47
   var focus=r==g.garage_row
   if g.prog.sandbox and r==6:
    stripe(52,y,452,40,SKY if focus else Color("173245d8"),7)
    txt("沙盒快捷：当前车辆一键满级",78,y+26,16,DARK if focus else SKY)
    hit(52,y,452,40,"gupg",r)
    continue
   var key=g.Progression.UPGRADE_KEYS[r]
   var lv=g.prog.get_upgrade(i,key)
   var cost=g.prog.upgrade_cost(i,key)
   var buyable=g.prog.can_buy_upgrade(i,key)
   stripe(52,y,452,40,ACCENT if focus else Color("15283cd4"),7)
   txt(g.Progression.UPGRADE_NAMES[r],74,y+26,17,W)
   for pip in 3:
    rect(210+pip*24,y+13,18,13,MINT if pip<lv else Color("34495e"))
   var cost_txt="已满级" if cost<0 else ("免费升级" if cost==0 else "%d CR"%cost)
   var cost_col=MINT if cost<0 else (W if focus else (GOLD if buyable else LABEL))
   txt(cost_txt,488,y+26,16,cost_col,UI,2)
   hit(52,y,452,40,"gupg",r)
  if not unlocked:
   txt("此车尚未购入，请先切回「选车与车漆」页购入",55,546,15,GOLD)
  elif unlocked:
   stripe(55,536 if not g.prog.sandbox else 538,240,34,Color("1b344bd8"),6)
   txt("点击驾驶当前车辆  →",74,559,15,MINT)
   hit(55,536,245,36,"go",0)
 else:
  # Right side live performance summary
  stripe(902,114,332,148,GLASS,8)
  txt(g.Drive.NAMES[i],922,146,24,W,D)
  txt("调校实时影响",1218,144,14,SKY,UI,2)
  draw_stat_bars(i,922,178,296,true)
  # Left side 10 customization + tuning rows
  var labels=["车身车漆"]+g.Progression.VISUAL_NAMES+g.Progression.TUNING_NAMES
  for r in 10:
   var y=200+r*36
   var focus=r==g.garage_row
   var is_tune=r>=7
   stripe(52,y,462,31,ACCENT if focus else (Color("182d44d8") if is_tune else Color("132436d4")),6)
   if is_tune:rect(54,y+4,3,23,SKY)
   txt(labels[r],72,y+22,15,W)
   txt("<",252,y+22,18,W,B)
   if r==0:
    rect(282,y+7,22,17,Color(g.PAINTS[g.show_paint]))
    txt(custom_value_label(i,r),386,y+22,15,W,UI,1)
   else:
    txt(custom_value_label(i,r),372,y+22,15,W if focus else (SKY if is_tune else LABEL),UI,1)
   txt(">",490,y+22,18,W,B)
   hit(236,y,56,32,"gcust_l",r)
   hit(52,y,462,32,"gcust_r",r)

 # Bottom 6-car strip (always clickable)
 for j in 6:
  var x=50+196*j
  var j_unlocked=g.prog.is_unlocked(j)
  var bg=Color("f7faff") if i==j else (GLASS if j_unlocked else Color("07101aa8"))
  stripe(x,580,186,53,bg)
  rect(x+16,598,6,18,Color(g.PAINTS[g.paints[j]]) if j_unlocked else Color("546476"))
  txt(g.Drive.NAMES[j],x+34,608,22,DARK if i==j else (W if j_unlocked else LABEL),D)
  var sub_lbl="已拥有" if g.prog.owned[j] else ("沙盒" if g.prog.sandbox else "%d CR"%g.Progression.CAR_PRICES[j])
  txt(sub_lbl,x+34,626,12,DARK if i==j else (MINT if g.prog.owned[j] else (SKY if g.prog.sandbox else GOLD)))
  hit(x,580,191,54,"car",j)

 if g.msgtime>0.:
  var mw=clampf(UI.get_string_size(g.text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+60,160.,620.)
  stripe(640-mw*.5,112,mw,42,GLASS,8)
  txt(g.text,640,139,18,MINT,UI,1)

 if g.garage_tab==0:
  footer("TAB / Q E  切页      左右  换车      上下  车漆      ENTER  驾驶/购买")
 elif g.garage_tab==1:
  footer("TAB / Q E  切页      上下  选部件      ENTER / 右键  升级改装")
 else:
  footer("TAB / Q E  切页      上下  选项目      左右  实时预览外观与调校")

func settings():
 heading("PREFERENCES","游戏设置")
 var labels=items()
 var values=[
  g.QUALITY[g.quality],
  g.ASSIST[g.assist],
  g.FEEL[g.feel],
  g.GEAR_MODES[int(g.manual_gear)],
  g.SPEED_FEEL[g.speed_feel],
  g.TRAFFIC_DENSITY[g.traffic_density],
  g.TIME_MODES[g.time_mode],
  g.CAM_MODES[g.cam_mode],
  str(g.volume*10)+"%",
  ["休闲","标准","挑战"][g.skill],
  "开" if g.fullscreen else "关",
  "开启" if g.prog.sandbox else "关闭",
  ""
 ]
 for i in labels.size():
  var y=150+37*i
  stripe(52,y,526,33,ACCENT if i==g.row else Color("1a3044cb"),7)
  txt(labels[i],76,y+23,16,W)
  if i<12:
   var val_col=W if i==g.row else (SKY if i==11 and g.prog.sandbox else W)
   txt(values[i],422,y+23,16,val_col,UI,1)
   txt("<",296,y+23,18,W,B)
   txt(">",548,y+23,18,W,B)
   hit(266,y,62,34,"set",i)
  hit(50,y,540,35,"row",i)
 txt("驾驶按键",666,139,24)
 var controls=[
  ["W  /  S","油门  /  刹车，停稳后按住倒车"],
  ["A  /  D","轻点微调，按住持续转向"],
  ["Q  /  E","手动挡降挡  /  升挡（MT）"],
  ["SHIFT","氮气加速，行驶和漂移自动充能"],
  ["SPACE","手刹漂移，配合反打保持漂移角"],
  ["C  /  R","切换 4 种视角  /  车辆复位"],
  ["T  /  Y","计时赛  /  五车电脑竞速"],
  ["G  /  M","车库改装  /  海岛地图传送"],
  ["F1  /  F2","画质循环  /  晴天·日落·夜晚"],
  ["F3  /  F4","驾驶辅助  /  静音切换"],
  ["F11  /  ESC","全屏  /  暂停与返回"]
 ]
 for i in controls.size():
  txt(controls[i][0],668,182+i*36,17,SKY,B)
  txt(controls[i][1],820,182+i*36,16,W)
 txt("对手难度下场生效  ·  开启沙盒不影响生涯存档",666,606,15,LABEL)
 footer("上下键  选择        左右键  调节        自动保存")

func worldpoint(p):
 return Vector2(938.,346.)+(p-Vector2(-500.,-492.))*.245

func _zone_polyline(road_id,start_d,end_d):
 var r=g.map.roads[road_id]
 var pts=PackedVector2Array()
 var steps=18
 for k in steps+1:
  var d=lerpf(start_d,end_d,float(k)/float(steps))
  pts.append(worldpoint(r.flat(d)))
 return pts

func _stars_for(val,thresholds):
 var s=0
 for th in thresholds:
  if val>=int(th):s+=1
 return s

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
  # Drift zones (magenta) & Speed zones (gold)
  for z in g.map.drift_zones:
   var ck="dz_"+str(z.id)
   if not cache.has(ck):cache[ck]=_zone_polyline(z.road,z.start_d,z.end_d)
   draw_polyline(cache[ck],MAGENTA,5.,true)
   var mid=cache[ck][cache[ck].size()/2]
   var best=int(g.prog.drift_best.get(z.id,0))
   var st=_stars_for(best,z.stars)
   if st>0:txt("★".repeat(st),mid.x,mid.y-9,13,GOLD,UI,1)
  for z in g.map.speed_zones:
   var ck="sz_"+str(z.id)
   if not cache.has(ck):cache[ck]=_zone_polyline(z.road,z.start_d,z.end_d)
   draw_polyline(cache[ck],GOLD,5.,true)
   var mid=cache[ck][cache[ck].size()/2]
   var best=int(g.prog.zone_best.get(z.id,0))
   var st=_stars_for(best,z.stars)
   if st>0:txt("★".repeat(st),mid.x,mid.y-9,13,GOLD,UI,1)
  for a in g.map.traps:
   var p=worldpoint(g.map.roads[a[0]].flat(a[1]))
   draw_circle(p,6,SKY)
  for i in g.map.destinations.size():
   var a=g.map.destinations[i]
   var p=worldpoint(g.map.roads[a[0]].flat(a[1]))
   draw_circle(p,13,ACCENT if g.row==i else DARK)
   txt(str(i+1),p.x,p.y+6,16,W,B,1)
  var me=worldpoint(g.c.pos)
  draw_arc(me,16,0,TAU,28,W,2.,true)
  # Legend
  draw_circle(Vector2(905,612),5,SKY)
  txt("测速门",916,618,14,SKY)
  draw_circle(Vector2(998,612),5,MAGENTA)
  txt("漂移区",1009,618,14,MAGENTA)
  draw_circle(Vector2(1091,612),5,GOLD)
  txt("极速区",1102,618,14,GOLD)

func destinations():
 heading("ISLAND   /   FAST TRAVEL","海岛地图")
 overview()
 for i in g.map.destinations.size():
  var y=166+i*58
  stripe(55,y,475,48,ACCENT if i==g.row else Color("1a3044cb"))
  txt("0"+str(i+1),80,y+32,22,W,D)
  txt(items()[i],148,y+32,20)
  if i==g.row:txt("传送  >",503,y+32,17,W,UI,2)
  hit(56,y,482,53,"row",i)
 # Challenge stars summary
 var dz_stars=0
 for z in g.map.drift_zones:dz_stars+=_stars_for(int(g.prog.drift_best.get(z.id,0)),z.stars)
 var sz_stars=0
 for z in g.map.speed_zones:sz_stars+=_stars_for(int(g.prog.zone_best.get(z.id,0)),z.stars)
 var trap_stars=0
 for j in g.map.traps.size():
  var a=g.map.traps[j]
  trap_stars+=_stars_for(int(g.cfg.get_value("traps",str(j),0)),[a[2],a[3],a[4]])
 txt("挑战星级   测速门 %d/9   ·   漂移区 %d/9   ·   极速区 %d/6"%[trap_stars,dz_stars,sz_stars],57,548,15,GOLD)
 txt("确认传送会结束当前比赛" if g.event>=0 else "白圈为当前位置，各色路段为自由探索挑战区",57,580,15,LABEL)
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

 # Rewards & Progression panel
 var rw=g.last_reward
 if rw is Dictionary and not rw.is_empty():
  stripe(585,176,580,292,GLASS,10)
  stripe(585,176,6,292,GOLD if not g.prog.sandbox else SKY,10)
  txt("赛事结算奖励",614,214,22,W)
  if g.prog.sandbox:
   txt("沙盒模式运行中",614,264,20,SKY)
   txt("沙盒状态下不累计生涯金币与声望，关闭沙盒即可继续生涯进度",614,298,15,LABEL)
  else:
   var cr_g=int(rw.get("cr",0))
   var rep_g=int(rw.get("rep",0))
   var pb_cr=int(rw.get("pb_bonus_cr",0))
   txt("+%d CR"%cr_g,614,274,46,GOLD,D)
   txt("+%d REP"%rep_g,880,274,46,SKY,D)
   var sub_r="完赛奖励 +%d CR"%int(rw.get("base_cr",0))
   if pb_cr>0:sub_r+="   ·   新纪录加成 +%d CR"%pb_cr
   txt(sub_r,614,306,15,LABEL)
   # Level progress
   txt("LV.%d"%g.prog.level,614,344,24,SKY,D)
   txt("余额 %d CR"%g.prog.cr,1142,344,18,GOLD,UI,2)
   rect(688,332,330,8,Color("26394c"))
   rect(688,332,330*g.prog.level_progress(),8,MINT)
   var extra_y=378
   if bool(rw.get("leveled_up",false)):
    txt("声望升级！达到 LV.%d"%int(rw.get("new_level",g.prog.level)),614,extra_y,18,GOLD)
    extra_y+=28
    var ul=rw.get("unlocked_cars",[])
    if ul is Array and not ul.is_empty():
     var names_u=PackedStringArray()
     for cid in ul:names_u.append(str(g.Drive.NAMES[int(cid)]))
     txt("新车解锁购买："+"、".join(names_u),614,extra_y,15,MINT)
     extra_y+=24
   var ms=rw.get("milestones",[])
   if ms is Array and not ms.is_empty():
    for m in ms:
     if extra_y>456:break
     txt("达成里程碑：%s  (+%d CR)"%[str(m.title),int(m.cr)],614,extra_y,15,SKY)
     extra_y+=24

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

 # Manual transmission shift-light outer arc
 if g.manual_gear and c.rpm>=6800.:
  var opt=c.rpm>=7500. and c.rpm<=8300.
  var over=c.rpm>8300.
  var blink=.65+.35*sin(g.t*38.) if over else 1.
  var sl_col=Color(RED_WARN.r,RED_WARN.g,RED_WARN.b,blink) if over else (MINT if opt else Color(SKY.r,SKY.g,SKY.b,.65))
  draw_arc(center,118.,start+span*.72,start+span,24,sl_col,4.,true)

 # Turbo boost mini-arc when turbo upgrade is installed
 if c.turbo_lvl>0:
  var spool=clampf((c.rpm-2500.)/5500.,0.,1.)*clampf(.28+.72*c.throttle+.25*c.boost,0.,1.)
  var t_start=146.*DEG
  var t_span=72.*DEG
  draw_arc(center,80.,t_start,t_start+t_span,24,Color("24435488"),5.,true)
  if spool>.02:
   draw_arc(center,80.,t_start,t_start+t_span*spool,24,SKY,5.,true)
  txt("TURBO",1054,536,11,SKY,B,1)

 for i in 41:
  var v=Vector2.from_angle(start+span*i/40.)
  draw_line(center+v*(86. if i%5==0 else 91.),center+v*95.,W,2. if i%5==0 else 1.,true)
 var rpm=Vector2.from_angle(start+span*rev)
 draw_line(center+rpm*82,center+rpm*113,ACCENT,4.,true)
 txt("%03d"%roundi(absf(c.v)*3.6),1120,584,86,W,D,1)
 txt("KM/H",1120,608,16,LABEL,B,1)
 stripe(1100,492,30,29,ACCENT,5)
 txt("R" if c.v<-.1 else str(c.gear),1118,515,25,W,D,1)
 # AT / MT badge beside gear
 stripe(1138,497,30,20,Color("1b394ed8") if g.manual_gear else Color("1a2838c0"),4)
 txt("MT" if g.manual_gear else "AT",1155,512,13,SKY if g.manual_gear else LABEL,B,1)
 for j in 15:
  var lit=j<roundi(c.nitro*15)
  var ncol=Color("8af7ff") if (lit and c.boost>.1) else (SKY if lit else Color("476271"))
  stripe(1041+j*10,634,8,10,ncol,3)
 txt("NITRO",1120,664,14,SKY if c.boost>.1 else W,B,1)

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
  for z in g.map.drift_zones:
   for d_pt in [z.start_d,z.end_d]:
    var delta=(g.map.roads[z.road].flat(d_pt)-c.pos).rotated(rot)*k
    if delta.length()<99.:draw_circle(p+delta,4.5,MAGENTA)
  for z in g.map.speed_zones:
   for d_pt in [z.start_d,z.end_d]:
    var delta=(g.map.roads[z.road].flat(d_pt)-c.pos).rotated(rot)*k
    if delta.length()<99.:draw_circle(p+delta,4.5,GOLD)
 var north=p+Vector2.UP.rotated(rot)*101.
 draw_circle(north,11,DARK)
 txt("N",north.x,north.y+5,14,W,B,1)
 for i in [1.22,1.]:
  draw_colored_polygon(PackedVector2Array([p+Vector2(0,-15)*i,p+Vector2(10,11)*i,p+Vector2(0,6)*i,p+Vector2(-10,11)*i]),DARK if i>1. else SKY)

func _tag_color(kind):
 match kind:
  "drift":return MAGENTA
  "near_miss":return SKY
  "speed":return GOLD
  "wrong_way":return ACCENT
  "air":return MINT
  "draft":return SKY
  "shift":return MINT
 return W

func _draw_skill_hud():
 var sk=g.skills
 var y_cursor=28
 # Active Drift Zone / Speed Zone card (free drive)
 if g.event<0 and not sk.active_zone.is_empty():
  var z=sk.active_zone
  var is_drift=z.type=="drift"
  var zcol=MAGENTA if is_drift else GOLD
  stripe(438,24,404,70,GLASS,10)
  stripe(438,24,6,70,zcol,10)
  txt("漂移区" if is_drift else "极速区",460,48,14,zcol)
  txt(str(z.name),520,48,17,W)
  var val_i=roundi(float(z.value))
  var val_str=("%d 分"%val_i) if is_drift else ("%d km/h"%val_i)
  txt(val_str,460,80,28,W,UI)
  var st=_stars_for(val_i,z.stars)
  var star_s="★".repeat(st)+"☆".repeat(3-st)
  txt(star_s,824,52,20,GOLD,UI,2)
  var nxt_idx=mini(st,2)
  var nxt_lbl="目标 %d"%int(z.stars[nxt_idx]) if st<3 else "三星达成！"
  txt(nxt_lbl,824,78,14,MINT if st>=3 else LABEL,UI,2)
  rect(448,88,384,4,Color("2b3c4e"))
  rect(448,88,384*clampf(float(z.progress),0.,1.),4,zcol)
  y_cursor=104
 elif g.event>=0:
  y_cursor=94

 # Live Skill Chain widget
 if sk.chain_score>0.:
  var cy=y_cursor
  stripe(484,cy,312,56,GLASS,10)
  var mcol=GOLD if sk.chain_mult>=3. else MINT
  txt("%d"%roundi(sk.chain_score),568,cy+38,34,W,D,2)
  txt("× %.1f"%sk.chain_mult,578,cy+37,24,mcol,UI,0)
  txt("= %d"%roundi(sk.chain_score*sk.chain_mult),776,cy+36,18,LABEL,D,2)
  var frac=clampf(sk.chain_timer/maxf(.1,sk.chain_max_time),0.,1.)
  var bar_col=ACCENT if frac<.30 else (GOLD if sk.chain_mult>=3. else SKY)
  rect(492,cy+49,296,4,Color("26394c"))
  rect(492,cy+49,296*frac,4,bar_col)
  # Recent action pills below chain box
  if not sk.recent_tags.is_empty():
   var px=640.
   var pill_w=[]
   var total_w=0.
   for tag in sk.recent_tags:
    var s="%s +%d"%[str(tag.label),int(tag.points)]
    var tw=UI.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+22.
    pill_w.append([s,tw,_tag_color(str(tag.kind)),clampf(float(tag.ttl)/.6,0.,1.)])
    total_w+=tw+8.
   px=640.-(total_w-8.)*.5
   for pw in pill_w:
    var a=float(pw[3])
    var bg=Color(.03,.08,.14,.80*a)
    var tc:Color=pw[2]
    tc.a=a
    stripe(px,cy+61,float(pw[1]),24,bg,5)
    txt(str(pw[0]),px+float(pw[1])*.5+2.,cy+78,13,tc,UI,1)
    px+=float(pw[1])+8.
  y_cursor=cy+92

 # Animated Bank / Break / Zone / Milestone / Level banner
 if sk.banner_time>0. and sk.banner_text!="":
  var alpha=clampf(sk.banner_time/.45,0.,1.)
  var bcol=MINT
  match sk.banner_kind:
   "break":bcol=RED_WARN
   "zone":bcol=GOLD
   "milestone":bcol=SKY
   "level":bcol=GOLD
   _:bcol=MINT
  var by=maxi(y_cursor,104)
  var bw=clampf(maxf(UI.get_string_size(sk.banner_text,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x,UI.get_string_size(sk.banner_sub,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+72.,240.,640.)
  var bg=Color(.03,.08,.14,.88*alpha)
  var ac=Color(bcol.r,bcol.g,bcol.b,alpha)
  var wc=Color(W.r,W.g,W.b,alpha)
  stripe(640.-bw*.5,by,bw,62,bg,10)
  stripe(640.-bw*.5,by,6,62,ac,10)
  txt(sk.banner_text,640,by+31,21,ac,UI,1)
  if sk.banner_sub!="":
   txt(sk.banner_sub,640,by+53,15,wc,UI,1)
  y_cursor=by+72

 return y_cursor

func driving():
 var c=g.c
 var speed=absf(c.v)
 var sf=[.65,1.,1.38][clampi(g.speed_feel,0,2)]
 var drag=clampf(((speed-35.)*.015+c.boost*.58)*sf,0.,1.25)
 var drag_c=clampf(drag,0.,1.)

 # Subtle dark-edge speed vignette at high speed
 if drag_c>.08:
  var va=clampf((drag_c-.08)*.36,0.,.32)
  var vdark=Color(.01,.03,.06,va)
  var vzero=Color(.01,.03,.06,0.)
  grad(0,0,160,720,vdark,vzero)
  grad(1120,0,160,720,vzero,vdark)

 # Enhanced radial speed lines
 if drag_c>.02:
  var line_n=int(lerpf(20.,44.,drag_c))
  for i in line_n:
   var a=Vector2.from_angle(i*2.39996)
   var r=fposmod(g.t*(2.1+drag*1.65)+i*.731,1.)
   var q=a*Vector2(690.,420.)
   var p=Vector2(640,332)+q*(.60+r*.52)
   var lcol=Color(.40,.92,1.,.26*drag_c*r) if c.boost>.12 else Color(.86,.95,1.,.20*drag_c*r)
   draw_line(p,p+q*(.055+.26*drag_c),lcol,1.65 if c.boost>.12 else 1.4,true)

 # Nitro cyan edge glow
 if c.boost>.05:
  var na=clampf(c.boost*.28*sf,0.,.34)
  var nc=Color(.12,.86,1.,na)
  var nz=Color(.12,.86,1.,0.)
  grad(0,0,130,720,nc,nz)
  grad(1150,0,130,720,nz,nc)
  grad(0,0,1280,75,nc,nz,true)

 grad(0,0,1280,133,Color("02091589"),Color("02091500"),true)
 grad(0,545,1280,175,Color("02091500"),Color("02091591"),true)

 # Top-left mode & road card
 stripe(33,31,246,64,GLASS)
 stripe(28,31,5,64,ACCENT)
 txt("FREE DRIVE" if g.event<0 else "GRID RACE" if g.contest else "TIME TRIAL",56,56,16,SKY,B)
 if g.event<0 and g.time_mode==2:
  txt("夜驾 6x",260,55,13,GOLD,UI,2)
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
  # Top-right Free Drive card: Car name + FPS + CR + Lv + XP bar
  stripe(956,28,290,74,GLASS,8)
  stripe(951,28,5,74,SKY if g.prog.sandbox else GOLD,8)
  txt(g.Drive.NAMES[g.model],974,55,21,W,D)
  txt("%d FPS"%Engine.get_frames_per_second(),1232,54,14,SKY,B,2)
  if g.prog.sandbox:
   txt("沙盒模式",974,84,14,SKY)
   txt("全车与改装解锁",1232,84,13,LABEL,UI,2)
  else:
   txt("LV.%d"%g.prog.level,974,84,18,SKY,D)
   txt("%d CR"%g.prog.cr,1232,84,18,GOLD,D,2)
   rect(974,92,258,4,Color("26394c"))
   rect(974,92,258*g.prog.level_progress(),4,MINT)

  if g.trap_i>=0 and g.msgtime<=0 and g.skills.active_zone.is_empty() and g.skills.chain_score<=0. and g.skills.banner_time<=0.:
   var a=g.map.traps[g.trap_i]
   stripe(460,32,360,44,GLASS)
   txt("测速门   %d m      目标   %d km/h"%[ceili(g.trap_dist),a[2]],640,61,17,SKY,UI,1)

 var next_y=_draw_skill_hud()

 if c.advice<64. and c.v>maxf(c.advice-9.,9.) and g.event!=0 and g.count<=0:
  stripe(37,108,232,40,GLASS)
  txt(("辅助制动" if c.assisted else "右弯  >" if c.next_bend>0 else "<  左弯")+"     %d km/h"%int(c.advice*3.6),155,135,17,Color("ff9658") if c.v>c.advice else W,UI,1)
 if g.msgtime>0. and not g.wrong:
  var w=clampf(UI.get_string_size(g.text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+65,132.,754.)
  var my=maxi(113,next_y)
  stripe(633-w*.5,my,w,48,GLASS)
  txt(g.text,640,my+32,20,MINT,UI,1)

 if g.touch_ui:
  draw_set_transform(Vector2(6.88,-160.24),0.,Vector2(.72,.72))
  minimap(c)
  draw_set_transform(Vector2(358.88,-181.36),0.,Vector2(.72,.72))
  gauge(c)
  draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
  _draw_touch_controls()
 else:
  minimap(c)
  gauge(c)
  if g.remind>0. and g.event<0 and speed<25.:
   var hint="W/S 油门刹车   A/D 转向   Shift 氮气   C 视角   G 车库   M 地图   ESC 暂停"
   if g.manual_gear:hint="W/S 油门刹车   Q/E 换挡   Shift 氮气   C 视角   G 车库   ESC 暂停"
   stripe(270,635,740,43,GLASS)
   txt(hint,640,663,16,W,UI,1)
  elif g.event<0:
   var bar="Q/E 换挡   ·   C 视角   ·   F2 时段   ·   G 车库   ·   M 地图   ·   T/Y 赛事" if g.manual_gear else "C 视角   ·   F2 时段   ·   G 车库   ·   M 地图   ·   T/Y 赛事"
   txt(bar,640,687,14,LABEL,UI,1)

func touch_hold_zones()->Dictionary:
 return {
  "left":Rect2(40,526,152,136),
  "right":Rect2(208,526,152,136),
  "gas":Rect2(1078,514,158,152),
  "brake":Rect2(916,548,144,118),
  "hand":Rect2(916,422,144,108),
  "nos":Rect2(1078,392,158,106),
 }

func touch_tap_zones()->Dictionary:
 var out:Dictionary={
  "pause":Rect2(394,654,66,42),
  "cam":Rect2(468,654,66,42),
  "time":Rect2(542,654,66,42),
  "reset":Rect2(616,654,66,42),
 }
 if g.event<0:
  out["garage"]=Rect2(690,654,66,42)
  out["map"]=Rect2(764,654,66,42)
  out["events"]=Rect2(838,654,66,42)
 if g.manual_gear:
  out["shift_up"]=Rect2(792,422,106,108)
  out["shift_down"]=Rect2(792,548,106,118)
 return out

func _draw_touch_pad(r:Rect2,label:String,sub:String,active:bool,accent:Color):
 var bg=Color(accent.r,accent.g,accent.b,.42) if active else Color(.03,.08,.15,.68)
 var border=Color(accent.r,accent.g,accent.b,.96) if active else Color(accent.r,accent.g,accent.b,.52)
 rect(r.position.x,r.position.y,r.size.x,r.size.y,bg)
 draw_rect(r,border,false,3. if active else 2.)
 var cx=r.position.x+r.size.x*.5
 var cy=r.position.y+r.size.y*.5
 if sub!="":
  txt(label,cx,cy-2.,24,W,UI,1)
  txt(sub,cx,cy+26.,14,W if active else accent,B,1)
 else:
  txt(label,cx,cy+9.,24,W,UI,1)

func _draw_touch_controls():
 var hz=touch_hold_zones()
 _draw_touch_pad(hz["left"],"左转","<",g._touch_steer<-.1,SKY)
 _draw_touch_pad(hz["right"],"右转",">",g._touch_steer>.1,SKY)
 _draw_touch_pad(hz["gas"],"油门","GAS",g._touch_gas,MINT)
 _draw_touch_pad(hz["brake"],"刹车","BRK",g._touch_brake,RED_WARN)
 _draw_touch_pad(hz["hand"],"漂移","DRIFT",g._touch_hand,ACCENT)
 var nos_col=SKY if g.c.nitro>.05 else Color("4a5a6a")
 _draw_touch_pad(hz["nos"],"氮气","NITRO",g._touch_nos,nos_col)
 var tz=touch_tap_zones()
 if tz.has("shift_up"):
  _draw_touch_pad(tz["shift_up"],"升挡","+",false,MINT)
  _draw_touch_pad(tz["shift_down"],"降挡","-",false,LABEL)
 var labels={"pause":"暂停","cam":"视角","time":"时段","reset":"复位","garage":"车库","map":"地图","events":"赛事"}
 for k in ["pause","cam","time","reset","garage","map","events"]:
  if not tz.has(k):continue
  var r:Rect2=tz[k]
  rect(r.position.x,r.position.y,r.size.x,r.size.y,Color(.04,.10,.18,.78))
  draw_rect(r,Color(.62,.78,.92,.45),false,1.5)
  txt(labels[k],r.position.x+r.size.x*.5,r.position.y+27.,15,W,UI,1)

func _draw():
 targets.clear()
 match g.state:
  "home","pause":main_menu()
  "starter":starter()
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
