extends RefCounted

var map
var prog

# Exposed HUD state
var chain_score: float = 0.0
var chain_mult: float = 1.0
var chain_timer: float = 0.0
var chain_max_time: float = 3.5
var recent_tags: Array = [] # Array of {"label": String, "points": int, "kind": String, "ttl": float}
var banner_text: String = ""
var banner_sub: String = ""
var banner_kind: String = "" # "", "bank", "break", "zone", "milestone", "level"
var banner_time: float = 0.0
var active_zone: Dictionary = {}
var pending_audio: Array = []

# Internal trackers
var _mult_progress: float = 0.0
var _last_impact_seq: int = 0
var _last_shift_seq: int = 0
var _last_air_val: float = 0.0
var _was_airborne: bool = false
var _air_cd: float = 0.0

var _drift_accum: float = 0.0
var _drift_tag_cd: float = 0.0
var _speed_accum: float = 0.0
var _speed_tag_cd: float = 0.0
var _wrong_accum: float = 0.0
var _wrong_tag_cd: float = 0.0
var _draft_accum: float = 0.0
var _draft_tag_cd: float = 0.0

var _dist_accum: float = 0.0
var _prev_road_id: int = -1
var _prev_d: float = 0.0
var _zone_cd: float = 0.0

func setup(map_ref, prog_ref):
	map = map_ref
	prog = prog_ref
	reset_chain()
	banner_text = ""
	banner_sub = ""
	banner_kind = ""
	banner_time = 0.0
	pending_audio.clear()
	_last_impact_seq = 0
	_last_shift_seq = 0
	_last_air_val = 0.0
	_was_airborne = false
	_air_cd = 0.0
	_dist_accum = 0.0

func reset_chain():
	chain_score = 0.0
	chain_mult = 1.0
	chain_timer = 0.0
	_mult_progress = 0.0
	recent_tags.clear()
	_drift_accum = 0.0
	_drift_tag_cd = 0.0
	_speed_accum = 0.0
	_speed_tag_cd = 0.0
	_wrong_accum = 0.0
	_wrong_tag_cd = 0.0
	_draft_accum = 0.0
	_draft_tag_cd = 0.0
	active_zone = {}
	_prev_road_id = -1
	_prev_d = 0.0
	_zone_cd = 0.0

func pop_audio() -> Array:
	if pending_audio.is_empty():
		return []
	var out := pending_audio.duplicate()
	pending_audio.clear()
	return out

func _prop(obj, key: String, fallback):
	if obj == null:
		return fallback
	var v = obj.get(key)
	return fallback if v == null else v

func _set_banner(title: String, sub: String, kind: String, duration: float):
	banner_text = title
	banner_sub = sub
	banner_kind = kind
	banner_time = duration

func _push_tag(label: String, points: int, kind: String):
	if points <= 0:
		return
	# Merge with matching newest tag if very fresh to keep HUD crisp
	if not recent_tags.is_empty():
		var last: Dictionary = recent_tags[-1]
		if last.kind == kind and last.label == label and float(last.ttl) > 1.5:
			last.points = int(last.points) + points
			last.ttl = 2.4
			return
	recent_tags.append({
		"label": label,
		"points": points,
		"kind": kind,
		"ttl": 2.4,
	})
	while recent_tags.size() > 4:
		recent_tags.pop_front()

func _add_skill_points(pts: float, mult_bump: float, max_mult: float):
	if pts <= 0.0:
		return
	chain_score += pts
	chain_timer = chain_max_time
	_mult_progress += mult_bump + pts / 1400.0
	chain_mult = clampf(1.0 + floorf(_mult_progress * 2.0) * 0.5, 1.0, max_mult)

func _record_stat_and_notify(key: String, delta: float, is_max: bool, res: Dictionary):
	if prog == null:
		return
	var unlocked: Array = prog.record_stat(key, delta, is_max)
	if not unlocked.is_empty():
		for m in unlocked:
			res.milestones.append(m)
		var first: Dictionary = unlocked[0]
		if banner_time <= 0.5 or banner_kind != "zone":
			_set_banner("生涯里程碑  /  " + str(first.title), "+%d CR   +%d REP" % [int(first.cr), int(first.rep)], "milestone", 3.0)
		pending_audio.append("bank")

func _clear_active_chain_only():
	chain_score = 0.0
	chain_mult = 1.0
	chain_timer = 0.0
	_mult_progress = 0.0
	recent_tags.clear()
	_drift_accum = 0.0
	_speed_accum = 0.0
	_wrong_accum = 0.0
	_draft_accum = 0.0

func step(dt: float, c, traffic_res: Dictionary, prev_pos: Vector2, is_night: bool, in_event: bool) -> Dictionary:
	var res := {
		"banked": false,
		"banked_total": 0,
		"cr_gain": 0,
		"rep_gain": 0,
		"broken": false,
		"lost": 0,
		"leveled_up": false,
		"new_level": prog.level if prog != null else 1,
		"zone_completed": {},
		"milestones": [],
	}

	# Decay banner & recent tags
	if banner_time > 0.0:
		banner_time = maxf(0.0, banner_time - dt)
		if banner_time <= 0.0:
			banner_text = ""
			banner_sub = ""
			banner_kind = ""

	var kept_tags: Array = []
	for tag in recent_tags:
		tag.ttl = float(tag.ttl) - dt
		if float(tag.ttl) > 0.0:
			kept_tags.append(tag)
	recent_tags = kept_tags

	_air_cd = maxf(0.0, _air_cd - dt)
	_zone_cd = maxf(0.0, _zone_cd - dt)
	_drift_tag_cd = maxf(0.0, _drift_tag_cd - dt)
	_speed_tag_cd = maxf(0.0, _speed_tag_cd - dt)
	_wrong_tag_cd = maxf(0.0, _wrong_tag_cd - dt)
	_draft_tag_cd = maxf(0.0, _draft_tag_cd - dt)

	if c == null:
		return res

	# Distance stat accumulation (ignore large teleports/resets)
	var moved: float = prev_pos.distance_to(c.pos)
	if moved > 0.0 and moved < 30.0:
		_dist_accum += moved
		if _dist_accum >= 50.0:
			_record_stat_and_notify("distance_m", _dist_accum, false, res)
			_dist_accum = 0.0

	var max_mult := 6.0 if is_night else 5.0
	var earned_this_frame := false

	# 1. Heavy collision breaks active chain
	var imp_seq := int(_prop(c, "impact_seq", 0))
	if imp_seq < _last_impact_seq:
		_last_impact_seq = imp_seq
	elif imp_seq != _last_impact_seq:
		_last_impact_seq = imp_seq
		var imp_str := float(_prop(c, "impact_strength", 0.0))
		if imp_str >= 0.42 and chain_score > 0.0:
			var lost := int(roundf(chain_score * chain_mult))
			res.broken = true
			res.lost = lost
			_set_banner("连击中断", "损失 %d 特技分" % lost, "break", 2.2)
			pending_audio.append("break")
			_clear_active_chain_only()

	# 2. Track skill triggers (skip adding points on the exact frame a heavy collision broke the chain)
	if not res.broken:
		var speed_mps := absf(float(c.v))
		var speed_kmh := speed_mps * 3.6
		var slide_abs := absf(float(c.slide))

		# Drift
		if slide_abs > 0.12 and speed_mps > 12.0:
			var drift_rate := (180.0 + slide_abs * 520.0) * clampf(speed_kmh / 120.0, 0.7, 2.2)
			var pts := drift_rate * dt
			_add_skill_points(pts, 0.0, max_mult)
			_drift_accum += pts
			earned_this_frame = true
			if _drift_tag_cd <= 0.0 and _drift_accum >= 120.0:
				_push_tag("漂移横滑", roundi(_drift_accum), "drift")
				_drift_accum = 0.0
				_drift_tag_cd = 0.9
		elif _drift_accum >= 70.0:
			_push_tag("漂移横滑", roundi(_drift_accum), "drift")
			_drift_accum = 0.0

		# Near-Miss
		if bool(traffic_res.get("near_miss", false)):
			var nm_kmh := float(traffic_res.get("near_miss_speed", speed_kmh))
			var nm_pts := 450.0 + clampf(nm_kmh - 90.0, 0.0, 220.0) * 2.5
			_add_skill_points(nm_pts, 0.45, max_mult)
			_push_tag("擦肩超车", roundi(nm_pts), "near_miss")
			earned_this_frame = true
			_record_stat_and_notify("near_misses", 1.0, false, res)

		# High Speed (>= 200 km/h)
		if speed_kmh >= 200.0:
			var hs_pts := (110.0 + (speed_kmh - 200.0) * 2.2) * dt
			_add_skill_points(hs_pts, 0.0, max_mult)
			_speed_accum += hs_pts
			earned_this_frame = true
			if _speed_tag_cd <= 0.0 and _speed_accum >= 180.0:
				_push_tag("超音速巡航" if speed_kmh >= 300.0 else "极速狂飙", roundi(_speed_accum), "speed")
				_speed_accum = 0.0
				_speed_tag_cd = 1.5
		elif _speed_accum >= 120.0:
			_push_tag("极速狂飙", roundi(_speed_accum), "speed")
			_speed_accum = 0.0

		# Oncoming / Wrong-Way
		if bool(traffic_res.get("wrong_way", false)):
			var ww_pts := 240.0 * dt
			_add_skill_points(ww_pts, 0.0, max_mult)
			_wrong_accum += ww_pts
			earned_this_frame = true
			if _wrong_tag_cd <= 0.0 and _wrong_accum >= 220.0:
				_push_tag("逆行险道", roundi(_wrong_accum), "wrong_way")
				_wrong_accum = 0.0
				_wrong_tag_cd = 1.4
		elif _wrong_accum >= 120.0:
			_push_tag("逆行险道", roundi(_wrong_accum), "wrong_way")
			_wrong_accum = 0.0

		# Airtime
		var air_t := float(_prop(c, "last_air_time", 0.0))
		var is_air := bool(_prop(c, "airborne", false))
		var just_landed := _was_airborne and not is_air
		_was_airborne = is_air
		if air_t <= 0.01:
			_last_air_val = 0.0
		elif not is_air and _air_cd <= 0.0 and air_t > 0.18 and (just_landed or absf(air_t - _last_air_val) > 0.0001):
			_last_air_val = air_t
			_air_cd = 0.75
			var air_pts := 350.0 + air_t * 600.0
			_add_skill_points(air_pts, 0.45, max_mult)
			_push_tag("腾空飞跃", roundi(air_pts), "air")
			earned_this_frame = true

		# Drafting / Slipstream
		if bool(traffic_res.get("drafting", false)):
			var df_pts := 185.0 * dt
			_add_skill_points(df_pts, 0.0, max_mult)
			_draft_accum += df_pts
			earned_this_frame = true
			if _draft_tag_cd <= 0.0 and _draft_accum >= 180.0:
				_push_tag("尾流跟车", roundi(_draft_accum), "draft")
				_draft_accum = 0.0
				_draft_tag_cd = 1.3
		elif _draft_accum >= 100.0:
			_push_tag("尾流跟车", roundi(_draft_accum), "draft")
			_draft_accum = 0.0

		# Perfect Shift
		var ps_seq := int(_prop(c, "perfect_shift_seq", 0))
		if ps_seq < _last_shift_seq:
			_last_shift_seq = ps_seq
		elif ps_seq != _last_shift_seq:
			_last_shift_seq = ps_seq
			var ps_pts := 320.0
			_add_skill_points(ps_pts, 0.45, max_mult)
			_push_tag("完美换挡", roundi(ps_pts), "shift")
			earned_this_frame = true

	# 3. Chain countdown & banking
	if not earned_this_frame and chain_score > 0.0:
		chain_timer -= dt
		if chain_timer <= 0.0:
			var total := int(roundf(chain_score * chain_mult))
			var cr_gain := maxi(25, int(total * 0.25))
			var rep_gain := maxi(15, int(total * 0.12))
			var rw := {"leveled_up": false, "new_level": 1}
			if prog != null:
				rw = prog.add_rewards(cr_gain, rep_gain)
			res.banked = true
			res.banked_total = total
			res.cr_gain = cr_gain
			res.rep_gain = rep_gain
			res.leveled_up = bool(rw.get("leveled_up", false))
			res.new_level = int(rw.get("new_level", 1))
			if res.leveled_up:
				_set_banner("声望升级  LV.%d" % res.new_level, "特技结算 +%d   (+%d CR)" % [total, cr_gain], "level", 3.2)
			else:
				_set_banner("特技结算  +%d" % total, "+%d CR   +%d REP" % [cr_gain, rep_gain], "bank", 2.5)
			pending_audio.append("bank")
			_clear_active_chain_only()
			_record_stat_and_notify("skill_banks", 1.0, false, res)
			_record_stat_and_notify("best_combo", float(total), true, res)

	# 4. Drift Zones & Speed Zones (free drive only)
	if in_event or map == null:
		if not active_zone.is_empty():
			active_zone = {}
		_prev_road_id = -1
		return res

	_step_zones(dt, c, prev_pos, res)
	return res

func _step_zones(dt: float, c, prev_pos: Vector2, res: Dictionary):
	if not (c.near is Array) or c.near.size() < 5:
		return
	var road = c.near[0]
	var rid: int = road.id
	var d: float = float(c.near[1])
	var sep: float = float(c.near[3])

	if active_zone.is_empty():
		if _zone_cd <= 0.0 and sep < 9.5:
			var found := _try_enter_zone(road, rid, d, prev_pos, c.pos)
			if not found.is_empty():
				active_zone = found
				var kind_label := "漂移区开始" if found.type == "drift" else "测速区开始"
				_set_banner(str(found.name), kind_label, "zone", 1.6)
	else:
		if rid != int(active_zone.road) or sep > 14.0:
			active_zone = {}
			_zone_cd = 1.0
		else:
			var start_d: float = float(active_zone.start_d)
			var end_d: float = float(active_zone.end_d)
			var zdir: int = int(active_zone.dir)
			var span := maxf(1.0, end_d - start_d)
			var prog_frac := (d - start_d) / span if zdir > 0 else (end_d - d) / span
			active_zone.progress = clampf(prog_frac, 0.0, 1.0)
			active_zone.time = float(active_zone.time) + dt

			var speed_mps := absf(float(c.v))
			var speed_kmh := speed_mps * 3.6
			if active_zone.type == "drift":
				var slide_abs := absf(float(c.slide))
				if slide_abs > 0.10 and speed_mps > 8.0:
					var z_rate := (900.0 + slide_abs * 3200.0) * clampf(speed_kmh / 90.0, 0.5, 2.2)
					active_zone.value = float(active_zone.value) + z_rate * dt
			else:
				active_zone.speed_sum = float(active_zone.speed_sum) + speed_kmh * dt
				active_zone.value = float(active_zone.speed_sum) / maxf(0.001, float(active_zone.time))

			var completed := (zdir > 0 and d >= end_d) or (zdir < 0 and d <= start_d)
			var backed_out := (zdir > 0 and d < start_d - 12.0) or (zdir < 0 and d > end_d + 12.0)
			if backed_out:
				active_zone = {}
				_zone_cd = 1.0
			elif completed:
				_finish_zone(res)

	_prev_road_id = rid
	_prev_d = d

func _try_enter_zone(road, rid: int, d: float, prev_pos: Vector2, cur_pos: Vector2) -> Dictionary:
	for pair in [[map.drift_zones, "drift"], [map.speed_zones, "speed"]]:
		var list: Array = pair[0]
		var ztype: String = pair[1]
		for z in list:
			if int(z.road) != rid:
				continue
			var sd: float = float(z.start_d)
			var ed: float = float(z.end_d)
			var entered_fwd: bool = (d >= sd and d <= sd + 28.0 and ((_prev_road_id == rid and _prev_d < sd) or bool(road.passed(sd, prev_pos, cur_pos))))
			var entered_rev: bool = (d <= ed and d >= ed - 28.0 and ((_prev_road_id == rid and _prev_d > ed) or bool(road.passed(ed, cur_pos, prev_pos))))
			if entered_fwd or entered_rev:
				return {
					"type": ztype,
					"id": str(z.id),
					"name": str(z.name),
					"road": rid,
					"start_d": sd,
					"end_d": ed,
					"stars": z.stars,
					"dir": 1 if entered_fwd else -1,
					"progress": 0.0,
					"value": 0.0,
					"time": 0.0,
					"speed_sum": 0.0,
				}
	return {}

func _finish_zone(res: Dictionary):
	var z := active_zone
	var final_val := roundi(float(z.value))
	var stars := 0
	for threshold in z.stars:
		if final_val >= int(threshold):
			stars += 1

	var is_pb := false
	if prog != null:
		var best_dict: Dictionary = prog.drift_best if z.type == "drift" else prog.zone_best
		var prev_best := int(best_dict.get(z.id, 0))
		is_pb = final_val > prev_best
		if is_pb and not prog.sandbox:
			best_dict[z.id] = final_val

	var z_cr: int = [300, 1400, 2800, 4800][stars] + (600 if (is_pb and stars > 0) else 0)
	var z_rep: int = [60, 220, 420, 700][stars] + (100 if (is_pb and stars > 0) else 0)
	if prog != null:
		var rw: Dictionary = prog.add_rewards(z_cr, z_rep)
		if bool(rw.get("leveled_up", false)):
			res.leveled_up = true
			res.new_level = int(rw.get("new_level", prog.level))

	var star_str := "★".repeat(stars) + "☆".repeat(3 - stars)
	var metric := ("%d 分" % final_val) if z.type == "drift" else ("%d km/h" % final_val)
	var sub := metric + ("   新纪录！" if is_pb else "") + "   +%d CR" % z_cr
	_set_banner("%s   %s" % [str(z.name), star_str], sub, "zone", 3.2)
	if stars > 0:
		pending_audio.append("bank")
		_record_stat_and_notify("drift_zone_stars" if z.type == "drift" else "speed_stars", float(stars), false, res)

	res.zone_completed = {
		"type": z.type,
		"id": z.id,
		"name": z.name,
		"value": final_val,
		"stars": stars,
		"is_pb": is_pb,
		"cr": z_cr,
		"rep": z_rep,
	}
	active_zone = {}
	_zone_cd = 1.5

func record_speed_trap(trap_idx: int, speed_kmh: int) -> Dictionary:
	var out := {"stars": 0, "cr": 0, "rep": 0, "milestones": []}
	if map == null or trap_idx < 0 or trap_idx >= map.traps.size():
		return out
	var a: Array = map.traps[trap_idx]
	var stars := 0
	for i in range(2, mini(5, a.size())):
		if speed_kmh >= int(a[i]):
			stars += 1
	var t_cr: int = [200, 900, 1800, 3200][stars]
	var t_rep: int = [40, 150, 280, 480][stars]
	if prog != null:
		prog.add_rewards(t_cr, t_rep)
		if stars > 0:
			out.milestones = prog.record_stat("speed_stars", float(stars))
	if stars > 0:
		pending_audio.append("bank")
	var star_str := "★".repeat(stars) + "☆".repeat(3 - stars)
	_set_banner("测速门  %d km/h  %s" % [speed_kmh, star_str], "+%d CR   +%d REP" % [t_cr, t_rep], "zone", 2.8)
	out.stars = stars
	out.cr = t_cr
	out.rep = t_rep
	return out
