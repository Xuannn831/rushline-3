extends SceneTree

const Roads = preload("res://roads.gd")
const Car = preload("res://dynamics.gd")
const Progression = preload("res://progression.gd")
const Traffic = preload("res://traffic.gd")
const Skills = preload("res://skills.gd")

var fail: int = 0

func _verify(cond: bool, label: String):
	if cond:
		print("OK ", label)
	else:
		print("FAIL ", label)
		fail += 1

func _place_car_on_road(c, map, road_id: int, d: float, lat: float, speed: float, dir: int = 1):
	var r = map.roads[road_id]
	var p3: Vector3 = r.side(d, lat, 0.0)
	c.pos = Vector2(p3.x, p3.z)
	c.height = p3.y
	var t2: Vector2 = r.tangent(d) * float(dir)
	c.heading = t2.angle()
	c.v = speed
	c.slide = 0.0
	c.yaw = 0.0
	c.near = map.nearest(c.pos)

func _initialize():
	call_deferred("_run")

func _run():
	var map = Roads.new()
	var prog = Progression.new()
	prog.pick_starter(4)
	var c = Car.new(map, 4)

	# 1. Traffic setup, density, spawning & movement
	var traffic = Traffic.new()
	root.add_child(traffic)
	traffic.setup(map, null)
	traffic.set_density(3)
	_verify(traffic.cars.size() == 28 and traffic.target_count == 28, "traffic pool 28 at density 3")
	traffic.set_density(2)
	_verify(traffic.target_count == 18, "traffic target_count 18 at density 2")
	traffic.set_active(true)
	traffic.reset_around(c.pos)

	var init_d0: float = float(traffic.cars[0].d)
	var init_r0: int = int(traffic.cars[0].road_id)
	var init_pos0: Vector2 = traffic.cars[0].pos
	for _step in 60:
		traffic.step(1.0 / 60.0, null, true)
	var moved0: bool = (int(traffic.cars[0].road_id) != init_r0) or absf(float(traffic.cars[0].d) - init_d0) > 5.0 or traffic.cars[0].pos.distance_to(init_pos0) > 5.0
	_verify(moved0, "traffic cars move smoothly along roads")

	# 2. Controlled Traffic interaction tests: Drafting, Near-Miss, Wrong-Way, Car-to-Car Impact
	traffic.set_density(1) # 10 cars
	# Park other traffic cars far away on road 3 so car 0 is isolated on bridge road 1
	for i in range(1, traffic.cars.size()):
		var tc: Dictionary = traffic.cars[i]
		tc.road_id = 3
		tc.d = 100.0 + float(i) * 40.0
		tc.dir = 1
		tc.lane_off = Traffic.LANE_OFFSET
		tc.v = 16.0
		tc.nm_cd = 0.0
		tc.col_cd = 0.0
		traffic._sync_car_transform(tc)

	var lead: Dictionary = traffic.cars[0]
	lead.road_id = 1
	lead.d = 400.0
	lead.dir = 1
	lead.lane_off = Traffic.LANE_OFFSET
	lead.bump_lat = 0.0
	lead.v = 18.0
	lead.base_v = 18.0
	lead.nm_cd = 0.0
	lead.col_cd = 0.0
	traffic._sync_car_transform(lead)

	# 2a. Drafting (12m behind same-direction car in same lane, > 28 m/s)
	_place_car_on_road(c, map, 1, 388.0, Traffic.LANE_OFFSET, 38.0, 1)
	var draft_res: Dictionary = traffic.step(1.0 / 60.0, c, true)
	_verify(bool(draft_res.drafting) and float(draft_res.draft_boost) > 0.3, "traffic drafting/slipstream detection")

	# 2b. Near-Miss (adjacent pass ~2.35m lateral offset at 42 m/s, outside OBB & < 2.9m)
	lead.d = 400.0
	lead.nm_cd = 0.0
	lead.col_cd = 0.0
	lead.bump_lat = 0.0
	traffic._sync_car_transform(lead)
	_place_car_on_road(c, map, 1, 400.3, Traffic.LANE_OFFSET - 2.35, 42.0, 1)
	var nm_res: Dictionary = traffic.step(1.0 / 60.0, c, true)
	_verify(bool(nm_res.near_miss) and float(nm_res.whoosh) > 0.1 and float(nm_res.collision) == 0.0, "traffic near-miss & whoosh detection")

	# 2c. Wrong-Way (driving forward on oncoming left lane at > 22 m/s)
	_place_car_on_road(c, map, 1, 520.0, -Traffic.LANE_OFFSET, 30.0, 1)
	var ww_res: Dictionary = traffic.step(1.0 / 60.0, c, true)
	_verify(bool(ww_res.wrong_way), "traffic wrong-way detection")

	# 2d. Car-to-Car Impact (rebound + impact_seq + hitstop_req)
	lead.d = 400.0
	lead.v = 15.0
	lead.col_cd = 0.0
	lead.bump_lat = 0.0
	traffic._sync_car_transform(lead)
	_place_car_on_road(c, map, 1, 399.5, Traffic.LANE_OFFSET - 0.4, 58.0, 1)
	var prev_seq: int = c.impact_seq
	var prev_v: float = c.v
	c.hitstop_req = 0.0
	var col_res: Dictionary = traffic.step(1.0 / 60.0, c, true)
	_verify(
		float(col_res.collision) >= 0.45 and c.impact_seq == prev_seq + 1 and c.hitstop_req > 0.0 and c.v < prev_v,
		"car-to-car apply_car_impact rebound & hitstop"
	)
	c.hitstop_req = 0.0

	# 3. Skills Chain accumulation (Drift, Near-Miss, Airtime, Perfect Shift) & Safe Banking
	var skills = Skills.new()
	skills.setup(map, prog)
	var cr_before_bank: int = prog.cr
	var rep_before_bank: int = prog.rep

	# 3a. Drift accumulation
	_place_car_on_road(c, map, 0, 60.0, 0.0, 28.0, 1)
	c.slide = 0.36
	var empty_t := {"near_miss": false, "near_miss_speed": 0.0, "whoosh": 0.0, "drafting": false, "draft_boost": 0.0, "wrong_way": false, "collision": 0.0}
	for _k in 20:
		skills.step(0.05, c, empty_t, c.pos, false, false)
	var score_after_drift: float = skills.chain_score
	_verify(score_after_drift > 250.0, "skills drift accumulation")

	# 3b. Near-Miss accumulation
	c.slide = 0.0
	var nm_t := {"near_miss": true, "near_miss_speed": 185.0, "whoosh": 0.7, "drafting": false, "draft_boost": 0.0, "wrong_way": false, "collision": 0.0}
	skills.step(0.05, c, nm_t, c.pos, false, false)
	var score_after_nm: float = skills.chain_score
	_verify(score_after_nm > score_after_drift + 500.0 and skills.chain_mult > 1.0, "skills near-miss adds points & ramps multiplier")

	# 3c. Airtime accumulation
	c.airborne = true
	skills.step(0.05, c, empty_t, c.pos, false, false)
	c.airborne = false
	c.last_air_time = 0.34
	skills.step(0.05, c, empty_t, c.pos, false, false)
	var score_after_air: float = skills.chain_score
	_verify(score_after_air > score_after_nm + 400.0, "skills airtime landing awards points")

	# 3d. Perfect Shift accumulation
	c.manual_gear = true
	c.gear = 2
	c.rpm = 7950.0
	c.throttle = 1.0
	c.shift = 0.0
	var shifted: bool = c.shift_up()
	_verify(shifted and c.perfect_shift_seq > 0, "manual perfect shift triggers perfect_shift_seq")
	skills.step(0.05, c, empty_t, c.pos, false, false)
	_verify(skills.chain_score > score_after_air + 250.0, "skills perfect shift awards points")

	# 3e. Safe banking into Progression CR/REP
	c.v = 12.0
	c.slide = 0.0
	var banked_res: Dictionary = {}
	for _k in 90: # 4.5s > chain_max_time (3.5s)
		var r_step: Dictionary = skills.step(0.05, c, empty_t, c.pos, false, false)
		if bool(r_step.banked):
			banked_res = r_step
			break
	var bank_audio: Array = skills.pop_audio()
	_verify(
		not banked_res.is_empty() and int(banked_res.cr_gain) > 0 and int(banked_res.rep_gain) > 0 and prog.cr > cr_before_bank and prog.rep > rep_before_bank and bank_audio.has("bank"),
		"skills safe banking awards CR/REP & bank audio"
	)
	_verify(bool(prog.milestones.get("first_bank", false)), "first_bank milestone unlocked on banking")

	# 4. Heavy-impact chain break
	skills.step(0.05, c, nm_t, c.pos, false, false)
	_verify(skills.chain_score > 0.0, "active chain started before heavy impact")
	c.impact_seq += 1
	c.impact_strength = 0.72
	var brk_res: Dictionary = skills.step(0.05, c, empty_t, c.pos, false, false)
	var brk_audio: Array = skills.pop_audio()
	_verify(
		bool(brk_res.broken) and int(brk_res.lost) > 0 and skills.chain_score == 0.0 and brk_audio.has("break"),
		"heavy impact breaks active skill chain & emits break audio"
	)

	# 5. Drift Zone completion with star rewards (dz_mountain: road 2, 520..1020)
	skills.reset_chain()
	var cr_before_dz: int = prog.cr
	_place_car_on_road(c, map, 2, 514.0, 0.0, 30.0, 1)
	var prev_p: Vector2 = c.pos
	skills.step(0.05, c, empty_t, prev_p, false, false)
	var entered_dz: bool = false
	var dz_done: Dictionary = {}
	var d_cur: float = 514.0
	while d_cur < 1030.0:
		prev_p = c.pos
		d_cur += 3.0
		_place_car_on_road(c, map, 2, minf(d_cur, map.roads[2].total - 2.0), 0.0, 32.0, 1)
		c.slide = 0.48
		var r_dz: Dictionary = skills.step(0.10, c, empty_t, prev_p, false, false)
		if not skills.active_zone.is_empty() and str(skills.active_zone.type) == "drift":
			entered_dz = true
		if not r_dz.zone_completed.is_empty():
			dz_done = r_dz.zone_completed
			break
	_verify(
		entered_dz and not dz_done.is_empty() and str(dz_done.id) == "dz_mountain" and int(dz_done.stars) >= 1 and int(prog.drift_best.get("dz_mountain", 0)) > 0 and prog.cr > cr_before_dz,
		"drift zone completion awards stars, best score & CR"
	)
	_verify(bool(prog.milestones.get("drift_zone_star", false)), "drift_zone_star milestone unlocked")

	# 6. Speed Zone completion with 3-star rewards (sz_coast: road 0, 75..240, stars [150, 195, 240])
	skills.reset_chain()
	var cr_before_sz: int = prog.cr
	_place_car_on_road(c, map, 0, 70.0, 0.0, 72.0, 1) # ~259 km/h -> 3 stars
	prev_p = c.pos
	skills.step(0.05, c, empty_t, prev_p, false, false)
	var entered_sz: bool = false
	var sz_done: Dictionary = {}
	var sd_cur: float = 70.0
	while sd_cur < 248.0:
		prev_p = c.pos
		sd_cur += 4.0
		_place_car_on_road(c, map, 0, minf(sd_cur, map.roads[0].total - 2.0), 0.0, 72.0, 1)
		var r_sz: Dictionary = skills.step(0.06, c, empty_t, prev_p, false, false)
		if not skills.active_zone.is_empty() and str(skills.active_zone.type) == "speed":
			entered_sz = true
		if not r_sz.zone_completed.is_empty():
			sz_done = r_sz.zone_completed
			break
	_verify(
		entered_sz and not sz_done.is_empty() and str(sz_done.id) == "sz_coast" and int(sz_done.stars) == 3 and int(prog.zone_best.get("sz_coast", 0)) >= 240 and prog.cr > cr_before_sz,
		"speed zone completion awards 3 stars, best avg speed & CR"
	)
	_verify(bool(prog.milestones.get("speed_stars", false)) or bool(prog.milestones.get("speed_trap_star", false)), "speed_trap_star milestone unlocked")

	traffic.queue_free()
	print("skills_traffic test failures: ", fail)
	quit(fail)
