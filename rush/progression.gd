extends RefCounted

const Drive = preload("res://dynamics.gd")

const CAR_COUNT := 6
const CAR_PRICES := [85000, 25000, 48000, 12000, 12000, 150000]
const CAR_REQ_LV := [10, 3, 6, 1, 1, 15]
const STARTERS := [4, 3] # 4 = RAIJIN R (drift), 3 = TITAN RS (grip)

const UPGRADE_KEYS := ["engine", "turbo", "tires", "suspension", "nitro", "brakes"]
const UPGRADE_NAMES := ["引擎", "涡轮增压", "轮胎抓地", "悬挂底盘", "氮气系统", "刹车系统"]
const UPGRADE_COSTS := [0, 3500, 9500, 22000]
const UPGRADE_MAX := 3

const TUNING_KEYS := ["drift_bias", "gear_ratio", "stiffness"]
const TUNING_NAMES := ["漂移 / 抓地", "加速 / 极速", "悬挂软硬"]

const VISUAL_KEYS := ["spoiler", "rim_style", "rim_color", "stance", "finish", "neon"]
const VISUAL_NAMES := ["尾翼", "轮毂样式", "轮毂配色", "车身姿态", "漆面质感", "底盘霓虹"]
const VISUAL_MAX := {
	"spoiler": 3,
	"rim_style": 3,
	"rim_color": 4,
	"stance": 2,
	"finish": 3,
	"neon": 5,
}
const SPOILER_NAMES := ["无尾翼", "原厂尾翼", "GT 碳纤尾翼", "竞赛双层尾翼"]
const RIM_STYLE_NAMES := ["五辐运动", "七辐竞技", "十辐密辐", "十四辐网状"]
const RIM_COLOR_NAMES := ["亮银", "哑光黑", "赛道金", "古铜", "珍珠白"]
const STANCE_NAMES := ["原厂高度", "运动低趴", "竞技贴地"]
const FINISH_NAMES := ["亮光漆面", "金属珠光", "哑光隐形", "幻彩变色"]
const NEON_NAMES := ["关闭", "霓虹青", "烈焰橙", "洋红紫", "荧光绿", "冰川白"]

const MILESTONE_DEFS := [
	{
		"id": "first_bank",
		"title": "首次特技结算",
		"desc": "成功结算 1 次特技连击",
		"stat": "skill_banks",
		"target": 1,
		"cr": 1500,
		"rep": 200,
	},
	{
		"id": "combo_5000",
		"title": "单次连击破 5000",
		"desc": "单次特技连击总分达到 5000",
		"stat": "best_combo",
		"target": 5000,
		"cr": 3000,
		"rep": 400,
	},
	{
		"id": "near_miss_15",
		"title": "累计 15 次擦肩超车",
		"desc": "高速擦肩超越车流累计 15 次",
		"stat": "near_misses",
		"target": 15,
		"cr": 3500,
		"rep": 450,
	},
	{
		"id": "distance_10km",
		"title": "累计行驶 10 公里",
		"desc": "环岛累计行驶里程达到 10 公里",
		"stat": "distance_m",
		"target": 10000,
		"cr": 2500,
		"rep": 350,
	},
	{
		"id": "first_upgrade",
		"title": "首次改装升级",
		"desc": "为爱车安装 1 项性能改装部件",
		"stat": "upgrades_bought",
		"target": 1,
		"cr": 2000,
		"rep": 300,
	},
	{
		"id": "drift_zone_star",
		"title": "漂移区获星",
		"desc": "在任意山道漂移区获得星级评价",
		"stat": "drift_zone_stars",
		"target": 1,
		"cr": 3500,
		"rep": 450,
	},
	{
		"id": "speed_trap_star",
		"title": "测速门达标",
		"desc": "在测速门或极速区达成星级目标",
		"stat": "speed_stars",
		"target": 1,
		"cr": 3000,
		"rep": 400,
	},
	{
		"id": "race_win",
		"title": "竞速登顶",
		"desc": "在正赛中击败对手夺得第 1 名",
		"stat": "race_wins",
		"target": 1,
		"cr": 5000,
		"rep": 700,
	},
]

var cr: int = 0
var rep: int = 0
var level: int = 1
var starter_picked: bool = false
var sandbox: bool = false
var owned: Array = [false, false, false, false, false, false]
var upgrades: Array = []
var tuning: Array = []
var visuals: Array = []
var milestones: Dictionary = {}
var stats: Dictionary = {}
var drift_best: Dictionary = {}
var zone_best: Dictionary = {}

# Separate sandbox upgrade overrides so toggling sandbox never alters career data.
var _sandbox_upgrades: Array = []

func _init():
	_reset_defaults()

func _default_upgrades() -> Dictionary:
	var d := {}
	for k in UPGRADE_KEYS:
		d[k] = 0
	return d

func _default_tuning() -> Dictionary:
	var d := {}
	for k in TUNING_KEYS:
		d[k] = 0
	return d

func _default_visuals() -> Dictionary:
	return {
		"spoiler": 1,
		"rim_style": 0,
		"rim_color": 0,
		"stance": 0,
		"finish": 0,
		"neon": 0,
	}

func _reset_defaults():
	cr = 0
	rep = 0
	level = 1
	starter_picked = false
	sandbox = false
	owned = [false, false, false, false, false, false]
	upgrades = []
	_sandbox_upgrades = []
	tuning = []
	visuals = []
	for _i in CAR_COUNT:
		upgrades.append(_default_upgrades())
		_sandbox_upgrades.append(_default_upgrades())
		tuning.append(_default_tuning())
		visuals.append(_default_visuals())
	milestones = {}
	stats = {}
	drift_best = {}
	zone_best = {}

func _recalc_level():
	var lv := 1
	while rep >= xp_for_level(lv + 1):
		lv += 1
	level = maxi(1, lv)

func load_from(cfg: ConfigFile):
	_reset_defaults()
	if cfg == null or not cfg.has_section("career"):
		return
	cr = maxi(0, int(cfg.get_value("career", "cr", 0)))
	rep = maxi(0, int(cfg.get_value("career", "rep", 0)))
	level = maxi(1, int(cfg.get_value("career", "level", 1)))
	starter_picked = bool(cfg.get_value("career", "starter_picked", false))
	sandbox = bool(cfg.get_value("career", "sandbox", false))

	var loaded_owned = cfg.get_value("career", "owned", owned)
	if loaded_owned is Array:
		for i in mini(CAR_COUNT, loaded_owned.size()):
			owned[i] = bool(loaded_owned[i])

	var loaded_upg = cfg.get_value("career", "upgrades", null)
	if loaded_upg is Array:
		for i in mini(CAR_COUNT, loaded_upg.size()):
			if loaded_upg[i] is Dictionary:
				for k in UPGRADE_KEYS:
					upgrades[i][k] = clampi(int(loaded_upg[i].get(k, 0)), 0, UPGRADE_MAX)

	var loaded_tune = cfg.get_value("career", "tuning", null)
	if loaded_tune is Array:
		for i in mini(CAR_COUNT, loaded_tune.size()):
			if loaded_tune[i] is Dictionary:
				for k in TUNING_KEYS:
					tuning[i][k] = clampi(int(loaded_tune[i].get(k, 0)), -2, 2)

	var loaded_vis = cfg.get_value("career", "visuals", null)
	if loaded_vis is Array:
		for i in mini(CAR_COUNT, loaded_vis.size()):
			if loaded_vis[i] is Dictionary:
				var def_v := _default_visuals()
				for k in VISUAL_KEYS:
					var mx := int(VISUAL_MAX.get(k, 0))
					visuals[i][k] = clampi(int(loaded_vis[i].get(k, def_v[k])), 0, mx)

	var loaded_ms = cfg.get_value("career", "milestones", null)
	if loaded_ms is Dictionary:
		milestones = loaded_ms.duplicate(true)

	var loaded_stats = cfg.get_value("career", "stats", null)
	if loaded_stats is Dictionary:
		stats = loaded_stats.duplicate(true)

	var loaded_db = cfg.get_value("career", "drift_best", null)
	if loaded_db is Dictionary:
		drift_best = loaded_db.duplicate(true)

	var loaded_zb = cfg.get_value("career", "zone_best", null)
	if loaded_zb is Dictionary:
		zone_best = loaded_zb.duplicate(true)

	_recalc_level()

func save_to(cfg: ConfigFile):
	if cfg == null:
		return
	cfg.set_value("career", "cr", cr)
	cfg.set_value("career", "rep", rep)
	cfg.set_value("career", "level", level)
	cfg.set_value("career", "starter_picked", starter_picked)
	cfg.set_value("career", "sandbox", sandbox)
	cfg.set_value("career", "owned", owned.duplicate())
	cfg.set_value("career", "upgrades", upgrades.duplicate(true))
	cfg.set_value("career", "tuning", tuning.duplicate(true))
	cfg.set_value("career", "visuals", visuals.duplicate(true))
	cfg.set_value("career", "milestones", milestones.duplicate(true))
	cfg.set_value("career", "stats", stats.duplicate(true))
	cfg.set_value("career", "drift_best", drift_best.duplicate(true))
	cfg.set_value("career", "zone_best", zone_best.duplicate(true))

func pick_starter(id: int) -> bool:
	var car_id: int = id if (id >= 0 and id < CAR_COUNT) else STARTERS[0]
	if starter_picked and owned[car_id]:
		return false
	owned[car_id] = true
	if not starter_picked:
		cr += 2500
	starter_picked = true
	return true

func is_unlocked(id: int) -> bool:
	if id < 0 or id >= CAR_COUNT:
		return false
	return sandbox or bool(owned[id])

func can_buy_car(id: int) -> bool:
	if id < 0 or id >= CAR_COUNT:
		return false
	if sandbox or owned[id]:
		return false
	return level >= CAR_REQ_LV[id] and cr >= CAR_PRICES[id]

func buy_car(id: int) -> bool:
	if not can_buy_car(id):
		return false
	cr -= CAR_PRICES[id]
	owned[id] = true
	return true

func get_upgrade(car_id: int, key: String) -> int:
	if car_id < 0 or car_id >= CAR_COUNT or not UPGRADE_KEYS.has(key):
		return 0
	var base_lv := int(upgrades[car_id].get(key, 0))
	if sandbox:
		return maxi(base_lv, int(_sandbox_upgrades[car_id].get(key, 0)))
	return base_lv

func upgrade_cost(car_id: int, key: String) -> int:
	var lv := get_upgrade(car_id, key)
	if lv >= UPGRADE_MAX:
		return -1
	if sandbox:
		return 0
	return UPGRADE_COSTS[lv + 1]

func can_buy_upgrade(car_id: int, key: String) -> bool:
	if car_id < 0 or car_id >= CAR_COUNT or not UPGRADE_KEYS.has(key):
		return false
	if not is_unlocked(car_id):
		return false
	var lv := get_upgrade(car_id, key)
	if lv >= UPGRADE_MAX:
		return false
	if sandbox:
		return true
	return cr >= UPGRADE_COSTS[lv + 1]

func buy_upgrade(car_id: int, key: String) -> bool:
	if not can_buy_upgrade(car_id, key):
		return false
	var lv := get_upgrade(car_id, key)
	if sandbox:
		_sandbox_upgrades[car_id][key] = lv + 1
		return true
	var cost: int = UPGRADE_COSTS[lv + 1]
	cr -= cost
	upgrades[car_id][key] = lv + 1
	record_stat("upgrades_bought", 1.0)
	return true

func max_sandbox_car(car_id: int):
	if not sandbox or car_id < 0 or car_id >= CAR_COUNT:
		return
	for k in UPGRADE_KEYS:
		_sandbox_upgrades[car_id][k] = UPGRADE_MAX

func get_tuning(car_id: int, key: String) -> int:
	if car_id < 0 or car_id >= CAR_COUNT or not TUNING_KEYS.has(key):
		return 0
	return int(tuning[car_id].get(key, 0))

func set_tuning(car_id: int, key: String, val: int):
	if car_id < 0 or car_id >= CAR_COUNT or not TUNING_KEYS.has(key):
		return
	tuning[car_id][key] = clampi(val, -2, 2)

func get_visual(car_id: int, key: String) -> int:
	if car_id < 0 or car_id >= CAR_COUNT or not VISUAL_KEYS.has(key):
		return 0
	return int(visuals[car_id].get(key, 0))

func set_visual(car_id: int, key: String, val: int):
	if car_id < 0 or car_id >= CAR_COUNT or not VISUAL_KEYS.has(key):
		return
	var mx := int(VISUAL_MAX.get(key, 0))
	visuals[car_id][key] = clampi(val, 0, mx)

func get_visual_cfg(car_id: int) -> Dictionary:
	if car_id < 0 or car_id >= CAR_COUNT:
		return _default_visuals()
	return visuals[car_id].duplicate()

func effective_stats(car_id: int) -> Dictionary:
	var id := clampi(car_id, 0, CAR_COUNT - 1)
	var cfg: Array = Drive.SPEC[id]
	var eng := get_upgrade(id, "engine")
	var trb := get_upgrade(id, "turbo")
	var tir := get_upgrade(id, "tires")
	var sus := get_upgrade(id, "suspension")
	var nit := get_upgrade(id, "nitro")
	var brk := get_upgrade(id, "brakes")

	var db_raw := get_tuning(id, "drift_bias") # -2..2
	var gr_raw := get_tuning(id, "gear_ratio") # -2..2
	var st_raw := get_tuning(id, "stiffness")  # -2..2

	var drift_bias := float(db_raw) * 0.5 # -1.0..1.0 (+ = easier drift)
	var gear_ratio := float(gr_raw) * 0.5 # -1.0..1.0 (- = accel, + = top speed)
	var stiffness := float(st_raw) * 0.5  # -1.0..1.0

	# Upgrade multipliers (dynamics.gd applies gear_ratio & drift_bias on top directly)
	# Stage 3 starter (RAIJIN R 290 km/h) -> 290 * 1.231 = 357.0 km/h (374.8 km/h with gear_ratio +2)
	var vmax_mul := 1.0 + eng * 0.045 + trb * 0.032
	var power_mul := 1.0 + eng * 0.095 + trb * 0.085
	var launch_mul := 1.0 + eng * 0.045 + trb * 0.040 + tir * 0.035
	var grip_mul := 1.0 + tir * 0.055 + sus * 0.025
	var steer_mul := 1.0 + sus * 0.035 + tir * 0.015 + stiffness * 0.030
	var brake_mul := 1.0 + brk * 0.100 + tir * 0.020
	var nitro_cap := 1.0 + nit * 0.220
	var nitro_power := 1.0 + nit * 0.140
	var nitro_regen := 1.0 + nit * 0.180

	var ratio_accel := 1.0 - 0.08 * gear_ratio
	var top_speed := float(cfg[6]) * vmax_mul * (1.0 + 0.05 * gear_ratio)
	var launch_val := float(cfg[3]) * launch_mul * ratio_accel
	var grip_val := float(cfg[5]) * grip_mul * (1.0 - maxf(0.0, drift_bias) * 0.08)
	var power_val := float(cfg[4]) * power_mul * ratio_accel

	return {
		"launch_mul": launch_mul,
		"power_mul": power_mul,
		"grip_mul": grip_mul,
		"vmax_mul": vmax_mul,
		"steer_mul": steer_mul,
		"brake_mul": brake_mul,
		"nitro_cap": nitro_cap,
		"nitro_power": nitro_power,
		"nitro_regen": nitro_regen,
		"drift_bias": drift_bias,
		"gear_ratio": gear_ratio,
		"stiffness": stiffness,
		"turbo_lvl": trb,
		"engine_lvl": eng,
		"top_speed": top_speed,
		"launch": launch_val,
		"grip": grip_val,
		"power": power_val,
	}

func xp_for_level(lv: int) -> int:
	if lv <= 1:
		return 0
	var k := lv - 1
	return 350 * k + 110 * k * k

func level_progress() -> float:
	var cur := xp_for_level(level)
	var nxt := xp_for_level(level + 1)
	return clampf(float(rep - cur) / maxf(1.0, float(nxt - cur)), 0.0, 1.0)

func add_rewards(add_cr: int, add_rep: int) -> Dictionary:
	var old_lv := level
	if sandbox:
		return {
			"cr": 0,
			"rep": 0,
			"leveled_up": false,
			"old_level": old_lv,
			"new_level": old_lv,
			"unlocked_cars": [],
		}
	var cr_gain := maxi(0, add_cr)
	var rep_gain := maxi(0, add_rep)
	cr += cr_gain
	rep += rep_gain
	_recalc_level()
	var unlocked_cars: Array = []
	if level > old_lv:
		for i in CAR_COUNT:
			if CAR_REQ_LV[i] > old_lv and CAR_REQ_LV[i] <= level:
				unlocked_cars.append(i)
	return {
		"cr": cr_gain,
		"rep": rep_gain,
		"leveled_up": level > old_lv,
		"old_level": old_lv,
		"new_level": level,
		"unlocked_cars": unlocked_cars,
	}

func record_stat(key: String, delta: float, is_max: bool = false) -> Array:
	if sandbox:
		return []
	if is_max:
		stats[key] = maxf(float(stats.get(key, 0.0)), delta)
	else:
		stats[key] = float(stats.get(key, 0.0)) + delta
	return check_milestones()

func check_milestones() -> Array:
	var newly_unlocked: Array = []
	if sandbox:
		return newly_unlocked
	for m in MILESTONE_DEFS:
		var mid: String = m.id
		if bool(milestones.get(mid, false)):
			continue
		var cur_val := float(stats.get(m.stat, 0.0))
		if cur_val >= float(m.target):
			milestones[mid] = true
			add_rewards(int(m.cr), int(m.rep))
			newly_unlocked.append(m)
	return newly_unlocked

func race_reward(event_idx: int, contest: bool, rank_pos: int, is_pb: bool, skill_level: int) -> Dictionary:
	var idx := clampi(event_idx, 0, 2)
	var base_cr_arr := [2400, 3200, 5200]
	var base_rep_arr := [320, 420, 680]
	var base_cr := float(base_cr_arr[idx])
	var base_rep := float(base_rep_arr[idx])

	var mult := 0.85
	if contest:
		var rank_mults := [1.50, 1.15, 0.90, 0.70, 0.55]
		var r_idx := clampi(rank_pos - 1, 0, rank_mults.size() - 1)
		var ai_mults := [0.90, 1.00, 1.25]
		var s_idx := clampi(skill_level, 0, ai_mults.size() - 1)
		mult = rank_mults[r_idx] * ai_mults[s_idx]

	var finish_cr := roundi(base_cr * mult)
	var finish_rep := roundi(base_rep * mult)
	var pb_cr := roundi(base_cr * 0.35) if is_pb else 0
	var pb_rep := roundi(base_rep * 0.30) if is_pb else 0

	var reward := add_rewards(finish_cr + pb_cr, finish_rep + pb_rep)
	var ms: Array = []
	if contest and rank_pos == 1:
		ms = record_stat("race_wins", 1.0)
	reward["base_cr"] = finish_cr
	reward["pb_bonus_cr"] = pb_cr
	reward["milestones"] = ms
	return reward
