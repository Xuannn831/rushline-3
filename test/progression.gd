extends SceneTree

const Roads = preload("res://roads.gd")
const Car = preload("res://dynamics.gd")
const Progression = preload("res://progression.gd")

var fail: int = 0

func _verify(cond: bool, label: String):
	if cond:
		print("OK ", label)
	else:
		print("FAIL ", label)
		fail += 1

func _init():
	var map = Roads.new()
	var prog = Progression.new()

	# 1. Fresh career start
	_verify(
		prog.cr == 0 and prog.rep == 0 and prog.level == 1 and not prog.starter_picked and not prog.sandbox,
		"fresh career defaults"
	)
	var any_unlocked: bool = false
	for i in Progression.CAR_COUNT:
		if prog.is_unlocked(i):
			any_unlocked = true
	_verify(not any_unlocked, "fresh career has no unlocked cars")

	# 2. Pick starter (RAIJIN R = 4)
	var picked: bool = prog.pick_starter(4)
	_verify(picked and prog.starter_picked and prog.is_unlocked(4) and prog.cr == 2500, "pick_starter(4) unlocks car 4 + 2500 CR")
	var picked_again: bool = prog.pick_starter(4)
	_verify(not picked_again and prog.cr == 2500, "repeat pick_starter(4) does not double-grant CR")

	# 3. Rewards & level-up math
	_verify(prog.xp_for_level(1) == 0 and prog.xp_for_level(2) == 460 and prog.xp_for_level(3) == 1140, "xp_for_level math")
	var rw1: Dictionary = prog.add_rewards(5000, 1200)
	_verify(
		int(rw1.cr) == 5000 and int(rw1.rep) == 1200 and bool(rw1.leveled_up) and prog.level == 3,
		"add_rewards levels up 1 -> 3"
	)
	var ul_arr: Array = rw1.unlocked_cars
	_verify(ul_arr.has(1), "level 3 unlocks car 1 (AURELIA GT) for purchase")
	var lp: float = prog.level_progress()
	_verify(lp >= 0.0 and lp <= 1.0, "level_progress in [0, 1]")

	# 4. Car unlock gating & buy_car
	_verify(not prog.can_buy_car(0), "cannot buy car 0 below Lv.10")
	_verify(not prog.can_buy_car(1), "cannot buy car 1 with insufficient CR (7500 < 25000)")
	prog.add_rewards(25000, 0) # cr = 32500
	_verify(prog.can_buy_car(1), "can buy car 1 once Lv>=3 and CR>=25000")
	var bought_car: bool = prog.buy_car(1)
	_verify(bought_car and prog.owned[1] and prog.is_unlocked(1) and prog.cr == 7500, "buy_car(1) succeeds and deducts 25000 CR")
	_verify(not prog.buy_car(1), "cannot buy already-owned car 1")

	# 5. Buy all 6 upgrades (Stage 0 -> 3) on starter car 4
	# Total cost per part = 3500 + 9500 + 22000 = 35000; 6 parts = 210000 CR
	prog.add_rewards(220000, 0)
	var cr_before_upg: int = prog.cr
	var all_upg_ok: bool = true
	for k in Progression.UPGRADE_KEYS:
		for stage in range(1, Progression.UPGRADE_MAX + 1):
			var expected_cost: int = Progression.UPGRADE_COSTS[stage]
			if prog.upgrade_cost(4, k) != expected_cost:
				all_upg_ok = false
			if not prog.buy_upgrade(4, k):
				all_upg_ok = false
			if prog.get_upgrade(4, k) != stage:
				all_upg_ok = false
		if prog.upgrade_cost(4, k) != -1 or prog.can_buy_upgrade(4, k):
			all_upg_ok = false
	_verify(all_upg_ok, "buy all 6 upgrades Stage 0 -> 3 on car 4")
	_verify(bool(prog.milestones.get("first_upgrade", false)), "first_upgrade milestone triggered")
	# first_upgrade milestone grants +2000 CR, so net CR delta = -210000 + 2000 = -208000
	_verify(prog.cr == cr_before_upg - 210000 + 2000, "upgrade costs + milestone CR accounted cleanly")

	# 6. Verify upgraded starter car beats stock in dynamics.gd (launch + top speed)
	var eff_upg: Dictionary = prog.effective_stats(4)
	_verify(float(eff_upg.top_speed) >= 355.0, "Stage 3 RAIJIN R nominal top speed >= 355 km/h")

	var stock_car = Car.new(map, 4)
	stock_car.apply_tune({})
	stock_car.reset(map.roads[0], map.START)
	var upg_car = Car.new(map, 4)
	upg_car.apply_tune(eff_upg)
	upg_car.reset(map.roads[0], map.START)

	var stock_v3: float = 0.0
	var upg_v3: float = 0.0
	var stock_peak: float = 0.0
	var upg_peak: float = 0.0
	for step_i in 2400: # 20 seconds on straightaway (road 0 -> bridge road 1)
		stock_car.step(1.0 / 120.0, 0.0, true, false, false, false, true)
		upg_car.step(1.0 / 120.0, 0.0, true, false, false, false, true)
		stock_peak = maxf(stock_peak, stock_car.v * 3.6)
		upg_peak = maxf(upg_peak, upg_car.v * 3.6)
		if step_i == 359: # 3.0s launch check
			stock_v3 = stock_car.v * 3.6
			upg_v3 = upg_car.v * 3.6
	print("stock 3s=%.1f peak=%.1f | upgraded 3s=%.1f peak=%.1f" % [stock_v3, stock_peak, upg_v3, upg_peak])
	_verify(upg_v3 > stock_v3 + 10.0, "upgraded starter car launches faster at 3s")
	_verify(upg_peak > stock_peak + 45.0, "upgraded starter car reaches significantly higher top speed")

	# 7. Tuning & Visuals setters + clamping
	prog.set_tuning(4, "drift_bias", 5)
	prog.set_tuning(4, "gear_ratio", -4)
	prog.set_tuning(4, "stiffness", 1)
	_verify(
		prog.get_tuning(4, "drift_bias") == 2 and prog.get_tuning(4, "gear_ratio") == -2 and prog.get_tuning(4, "stiffness") == 1,
		"set_tuning clamps to [-2, 2]"
	)
	prog.set_visual(4, "spoiler", 3)
	prog.set_visual(4, "rim_style", 3)
	prog.set_visual(4, "rim_color", 99)
	prog.set_visual(4, "stance", 2)
	prog.set_visual(4, "finish", 3)
	prog.set_visual(4, "neon", 5)
	var vcfg: Dictionary = prog.get_visual_cfg(4)
	_verify(
		int(vcfg.spoiler) == 3 and int(vcfg.rim_style) == 3 and int(vcfg.rim_color) == 4 and int(vcfg.stance) == 2 and int(vcfg.finish) == 3 and int(vcfg.neon) == 5,
		"set_visual & get_visual_cfg clamp and store all 6 channels"
	)

	# 8. ConfigFile save_to / load_from round-trip
	prog.drift_best["dz_mountain"] = 28500
	prog.zone_best["sz_coast"] = 228
	var tmp_path: String = "user://test_progression_roundtrip.ini"
	var cfg_out := ConfigFile.new()
	prog.save_to(cfg_out)
	var save_err: int = cfg_out.save(tmp_path)
	_verify(save_err == OK, "save_to temp ConfigFile")

	var cfg_in := ConfigFile.new()
	var load_err: int = cfg_in.load(tmp_path)
	var prog2 = Progression.new()
	prog2.load_from(cfg_in)
	_verify(
		load_err == OK
		and prog2.cr == prog.cr
		and prog2.rep == prog.rep
		and prog2.level == prog.level
		and prog2.starter_picked == prog.starter_picked
		and prog2.owned == prog.owned
		and prog2.get_upgrade(4, "engine") == 3
		and prog2.get_upgrade(4, "turbo") == 3
		and prog2.get_tuning(4, "gear_ratio") == -2
		and prog2.get_visual(4, "neon") == 5
		and int(prog2.drift_best.get("dz_mountain", 0)) == 28500
		and int(prog2.zone_best.get("sz_coast", 0)) == 228
		and bool(prog2.milestones.get("first_upgrade", false)),
		"load_from round-trip matches saved career data"
	)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))

	# 9. Sandbox mode unlocks all cars & free upgrades without mutating career cr/owned/upgrades
	var snap_cr: int = prog.cr
	var snap_rep: int = prog.rep
	var snap_owned: Array = prog.owned.duplicate()
	var snap_car5_eng: int = prog.get_upgrade(5, "engine")

	prog.sandbox = true
	var all_sb_unlocked: bool = true
	for i in Progression.CAR_COUNT:
		if not prog.is_unlocked(i):
			all_sb_unlocked = false
	_verify(all_sb_unlocked, "sandbox=true unlocks all 6 cars")
	_verify(prog.upgrade_cost(5, "engine") == 0, "sandbox=true makes upgrades free")
	prog.max_sandbox_car(5)
	_verify(prog.get_upgrade(5, "engine") == 3 and prog.get_upgrade(5, "turbo") == 3, "max_sandbox_car maxes car 5 in sandbox")
	var sb_rw: Dictionary = prog.add_rewards(99999, 99999)
	_verify(int(sb_rw.cr) == 0 and int(sb_rw.rep) == 0, "sandbox=true does not grant career rewards")
	_verify(not prog.buy_car(5), "sandbox=true does not spend CR in buy_car")

	prog.sandbox = false
	_verify(
		prog.cr == snap_cr and prog.rep == snap_rep and prog.owned == snap_owned and prog.get_upgrade(5, "engine") == snap_car5_eng and not prog.is_unlocked(5),
		"turning sandbox=false leaves career cr/rep/owned/upgrades untouched"
	)

	print("progression test failures: ", fail)
	quit(fail)
