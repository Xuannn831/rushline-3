extends Node3D

const Batch = preload("res://batch.gd")
const COACH_SHADER = preload("res://coach.gdshader")

const DENSITY_COUNTS := [0, 10, 18, 28]
const MAX_CARS := 28
const LANE_OFFSET := 3.35

# Coach shader material alpha bands (must match coach.gdshader):
# >0.95 paint, >0.79 glass, >0.65 red taillights, >0.54 headlights,
# >0.40 carbon, >0.26 tire/black, >0.15 exhaust, <=0.15 metal
const COL_BLACK := Color(0.035, 0.045, 0.062, 0.34)
const COL_GRILLE := Color(0.015, 0.018, 0.024, 0.33)
const COL_GLASS := Color(0.04, 0.09, 0.13, 0.88)
const COL_TRIM := Color(0.09, 0.10, 0.125, 0.49)
const COL_METAL := Color(0.45, 0.50, 0.56, 0.08)
const COL_LIGHT := Color(0.95, 0.99, 1.0, 0.59)
const COL_RED := Color(1.0, 0.02, 0.02, 0.72)
const COL_TIRE := Color(0.055, 0.060, 0.068, 0.33)

# Civilian paint palette (2 variants per silhouette = 6 shared meshes total)
const PALETTE := [
	Color("d8dfe6"), # 0: Sedan Pearl Silver
	Color("27446b"), # 1: Sedan Deep Navy
	Color("c92d39"), # 2: Coupe Crimson Red
	Color("2b7a9b"), # 3: Coupe Coastal Blue
	Color("eceae2"), # 4: SUV Warm White
	Color("39414d"), # 5: SUV Graphite
]

# Verified continuous road transitions from paths.gd
const NEXT_FWD := {
	0: [1, 5],
	1: [2],
	2: [3],
	3: [4, 6],
	4: [0],
	5: [3],
	6: [0],
}
const NEXT_REV := {
	0: [4, 6],
	1: [0],
	2: [1],
	3: [2, 5],
	4: [3],
	5: [0],
	6: [3],
}

# Dimensions per silhouette: [half_length, half_width, body_height]
const STYLE_DIMS := [
	[2.25, 0.92, 1.36], # 0: Sedan
	[2.18, 0.93, 1.24], # 1: Coupe
	[2.34, 0.98, 1.62], # 2: Sport SUV
]

var map
var pano
var light_mode: int = 1
var density: int = 2
var target_count: int = 18
var enabled: bool = true
var cars: Array = []

var _meshes: Array = [] # 6 cached ArrayMesh variants (3 silhouettes x 2 paints)
var _rng := RandomNumberGenerator.new()

func setup(map_ref, sky_tex = null):
	map = map_ref
	pano = sky_tex
	_rng.seed = 481516

	# Clear previous pool if setup() is called again
	for entry in cars:
		if entry.mesh and is_instance_valid(entry.mesh):
			entry.mesh.queue_free()
	cars.clear()
	_meshes.clear()

	# Build the 3 low-poly silhouettes (2 colors each) once and reuse across all pooled cars
	for style in 3:
		for v in 2:
			var col: Color = PALETTE[style * 2 + v]
			col.a = 1.0
			_meshes.append(_build_silhouette(style, col))

	# Pre-allocate full pool of MAX_CARS instances
	for i in MAX_CARS:
		var style := i % 3
		var variant := int(i / 3.0) % 2
		var mesh_idx := style * 2 + variant
		var mat := ShaderMaterial.new()
		mat.shader = COACH_SHADER
		if pano != null:
			mat.set_shader_parameter("pano", pano)
		mat.set_shader_parameter("brake", 0.0)
		mat.set_shader_parameter("boost", 0.0)
		mat.set_shader_parameter("night", 1.0 if light_mode == 2 else 0.0)

		var mi := MeshInstance3D.new()
		mi.mesh = _meshes[mesh_idx]
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 420.0
		mi.visibility_range_end_margin = 14.0
		mi.visible = false
		add_child(mi)

		var dims: Array = STYLE_DIMS[style]
		cars.append({
			"idx": i,
			"style": style,
			"mesh": mi,
			"mat": mat,
			"road_id": 0,
			"d": 0.0,
			"dir": 1,
			"v": 16.0,
			"base_v": 16.0,
			"lane_off": LANE_OFFSET,
			"bump_lat": 0.0,
			"braking": 0.0,
			"nm_cd": 0.0,
			"col_cd": 0.0,
			"pos": Vector2.ZERO,
			"vel": Vector2.ZERO,
			"fwd": Vector2.UP,
			"half_l": dims[0],
			"half_w": dims[1],
			"active": false,
		})

	set_density(density)
	reset_around(Vector2(0.0, -55.0))

func _build_silhouette(style: int, paint: Color) -> ArrayMesh:
	var b := Batch.new(null)
	var dims: Array = STYLE_DIMS[style]
	var hl: float = dims[0]
	var hw: float = dims[1]
	var w: float = hw * 2.0
	var l: float = hl * 2.0

	# Lower chassis & body proportions per style
	var belt_y := 0.80 if style == 0 else (0.76 if style == 1 else 0.94)
	var roof_y: float = dims[2]
	var sill_y := 0.24 if style != 2 else 0.30
	var body_h := belt_y - sill_y
	var body_cy := sill_y + body_h * 0.5

	# Main lower body + slightly tapered nose & tail bumpers
	b.box(Vector3(0.0, body_cy, 0.0), w * 0.96, body_h, l * 0.92, paint)
	# Front hood / nose cap
	b.box(Vector3(0.0, sill_y + body_h * 0.42, -hl + 0.26), w * 0.90, body_h * 0.80, 0.50, paint)
	# Rear deck / trunk cap
	b.box(Vector3(0.0, sill_y + body_h * 0.46, hl - 0.24), w * 0.92, body_h * 0.88, 0.48, paint)
	# Dark lower bumpers & side skirts
	b.box(Vector3(0.0, sill_y - 0.02, -hl + 0.04), w * 0.90, 0.16, 0.14, COL_TRIM)
	b.box(Vector3(0.0, sill_y - 0.02, hl - 0.04), w * 0.92, 0.17, 0.14, COL_TRIM)
	b.box(Vector3(0.0, sill_y - 0.01, 0.0), w * 0.94, 0.10, l * 0.82, COL_BLACK)

	# Cabin greenhouse (trapezoid / sloped windshield & rear window)
	var cab_front := -0.78 if style == 0 else (-0.64 if style == 1 else -0.76)
	var cab_rear := 1.18 if style == 0 else (1.32 if style == 1 else 1.72)
	var roof_front := -0.26 if style == 0 else (-0.06 if style == 1 else -0.30)
	var roof_rear := 0.68 if style == 0 else (0.58 if style == 1 else 1.48)
	var base_w := hw * 0.86
	var top_w := hw * (0.70 if style == 1 else 0.75)

	# Roof top panel
	b.q(
		Vector3(-top_w, roof_y, roof_front),
		Vector3(top_w, roof_y, roof_front),
		Vector3(top_w, roof_y, roof_rear),
		Vector3(-top_w, roof_y, roof_rear),
		paint
	)
	# Windshield (front glass)
	b.q(
		Vector3(-base_w, belt_y, cab_front),
		Vector3(base_w, belt_y, cab_front),
		Vector3(top_w, roof_y, roof_front),
		Vector3(-top_w, roof_y, roof_front),
		COL_GLASS
	)
	# Rear window (back glass)
	b.q(
		Vector3(base_w, belt_y, cab_rear),
		Vector3(-base_w, belt_y, cab_rear),
		Vector3(-top_w, roof_y, roof_rear),
		Vector3(top_w, roof_y, roof_rear),
		COL_GLASS
	)
	# Left & Right side windows + A/C pillars
	for s: float in [-1.0, 1.0]:
		var f0 := Vector3(s * base_w, belt_y, cab_front)
		var f1 := Vector3(s * top_w, roof_y, roof_front)
		var r1 := Vector3(s * top_w, roof_y, roof_rear)
		var r0 := Vector3(s * base_w, belt_y, cab_rear)
		if s > 0.0:
			b.q(f0, r0, r1, f1, COL_GLASS)
		else:
			b.q(r0, f0, f1, r1, COL_GLASS)
		# Crisp painted pillars
		b.rail(f0, f1, 0.065, 0.055, paint)
		b.rail(r0, r1, 0.085, 0.065, paint)
		b.rail(f1, r1, 0.065, 0.055, paint)
		# Sport SUV roof rails
		if style == 2:
			b.rail(Vector3(s * (top_w - 0.06), roof_y + 0.04, roof_front + 0.08), Vector3(s * (top_w - 0.06), roof_y + 0.04, roof_rear - 0.08), 0.045, 0.045, COL_METAL)
		# Side mirrors
		b.box(Vector3(s * (hw + 0.05), belt_y + 0.06, cab_front + 0.12), 0.14, 0.08, 0.11, paint)

	# Front grille & bright headlights
	b.box(Vector3(0.0, sill_y + body_h * 0.36, -hl - 0.01), w * 0.44, 0.18, 0.06, COL_GRILLE)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * hw * 0.68, sill_y + body_h * 0.62, -hl - 0.015), 0.36, 0.11, 0.06, COL_LIGHT)
		# Brake/tail lamps (reacts to shader `brake` & `night` uniforms)
		b.box(Vector3(s * hw * 0.66, sill_y + body_h * 0.68, hl + 0.015), 0.42, 0.12, 0.06, COL_RED)
	# SUV full-width tail light bar / Coupe subtle lip spoiler
	if style == 2:
		b.box(Vector3(0.0, sill_y + body_h * 0.68, hl + 0.016), w * 0.78, 0.055, 0.04, COL_RED)
	elif style == 1:
		b.box(Vector3(0.0, belt_y + 0.04, hl - 0.12), w * 0.76, 0.045, 0.14, COL_TRIM)

	# 4 clean octagonal low-poly wheels baked into the single mesh (1 draw call per car!)
	var axle := hl * 0.61
	var wr := 0.33 if style != 2 else 0.38
	var ww := 0.22
	var segs := 8
	for s: float in [-1.0, 1.0]:
		var wx: float = s * (hw - 0.08)
		for wz: float in [-axle, axle]:
			var center := Vector3(wx, wr, wz)
			var half_w := Vector3.RIGHT * (ww * 0.5)
			for j in segs:
				var a0 := TAU * j / segs
				var a1 := TAU * (j + 1) / segs
				var r0 := Vector3(0.0, cos(a0), sin(a0)) * wr
				var r1 := Vector3(0.0, cos(a1), sin(a1)) * wr
				# Tread
				b.q(center + r0 - half_w, center + r1 - half_w, center + r1 + half_w, center + r0 + half_w, COL_TIRE)
				# Outer hubcap / rim
				var out_face: Vector3 = center + Vector3.RIGHT * (s * ww * 0.51)
				if s > 0.0:
					b.tri(out_face, out_face + r1 * 0.96, out_face + r0 * 0.96, COL_TIRE)
					b.tri(out_face + Vector3.RIGHT * 0.008, out_face + Vector3.RIGHT * 0.008 + r1 * 0.58, out_face + Vector3.RIGHT * 0.008 + r0 * 0.58, COL_METAL)
				else:
					b.tri(out_face, out_face + r0 * 0.96, out_face + r1 * 0.96, COL_TIRE)
					b.tri(out_face - Vector3.RIGHT * 0.008, out_face - Vector3.RIGHT * 0.008 + r0 * 0.58, out_face - Vector3.RIGHT * 0.008 + r1 * 0.58, COL_METAL)

	var mesh := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.points
	arr[Mesh.ARRAY_COLOR] = b.colors
	arr[Mesh.ARRAY_NORMAL] = b.normals
	arr[Mesh.ARRAY_TEX_UV] = b.uv
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

func set_light(mode, sky_tex = null):
	if typeof(mode) == TYPE_BOOL:
		light_mode = 0 if mode else 1
	else:
		light_mode = clampi(int(mode), 0, 2)
	if sky_tex != null:
		pano = sky_tex
	var night_val := 1.0 if light_mode == 2 else 0.0
	for entry in cars:
		var mat: ShaderMaterial = entry.mat
		if pano != null:
			mat.set_shader_parameter("pano", pano)
		mat.set_shader_parameter("night", night_val)

func set_density(level: int):
	density = clampi(level, 0, 3)
	target_count = DENSITY_COUNTS[density]
	_refresh_visibility()

func set_active(is_enabled: bool):
	enabled = is_enabled
	_refresh_visibility()

func _refresh_visibility():
	for i in cars.size():
		var show := enabled and i < target_count
		cars[i].active = show
		if cars[i].mesh:
			cars[i].mesh.visible = show

func reset_around(player_pos: Vector2):
	if map == null or cars.is_empty():
		return
	# Compute cumulative road length weights so cars distribute evenly across the island
	var total_len := 0.0
	var road_lens: Array = []
	for r in map.roads:
		road_lens.append(r.total)
		total_len += r.total

	var n := maxi(1, target_count)
	for i in cars.size():
		var entry: Dictionary = cars[i]
		var frac := (float(i % n) + 0.35 + _rng.randf() * 0.3) / float(n)
		var accum := frac * total_len
		var rid := 0
		var d := 20.0
		for r_idx in road_lens.size():
			if accum <= road_lens[r_idx] or r_idx == road_lens.size() - 1:
				rid = r_idx
				d = clampf(accum, 18.0, maxf(18.0, road_lens[r_idx] - 18.0))
				break
			accum -= road_lens[r_idx]

		var dir := 1 if (i % 2 == 0) else -1
		var r = map.roads[rid]
		var p3: Vector3 = r.side(d, LANE_OFFSET * dir, 0.04)
		var p2 := Vector2(p3.x, p3.z)

		# Avoid spawning right on top of the player
		if p2.distance_squared_to(player_pos) < 65.0 * 65.0:
			d = fmod(d + maxf(95.0, r.total * 0.45), maxf(24.0, r.total - 16.0)) + 8.0
			d = clampf(d, 10.0, maxf(10.0, r.total - 10.0))

		entry.road_id = rid
		entry.d = d
		entry.dir = dir
		entry.lane_off = LANE_OFFSET * dir
		entry.bump_lat = 0.0
		entry.base_v = _rng.randf_range(15.5, 22.5)
		entry.v = minf(entry.base_v, r.speed_at(d) * 0.72)
		entry.braking = 0.0
		entry.nm_cd = 0.0
		entry.col_cd = 0.0
		_sync_car_transform(entry)

	_refresh_visibility()

func _sync_car_transform(entry: Dictionary):
	var r = map.roads[entry.road_id]
	var lat := clampf(float(entry.lane_off) + float(entry.bump_lat), -5.6, 5.6)
	var p3: Vector3 = r.side(entry.d, lat, 0.04)
	var t2: Vector2 = r.tangent(entry.d)
	var fwd: Vector2 = t2 * float(entry.dir)
	entry.fwd = fwd
	entry.pos = Vector2(p3.x, p3.z)
	entry.vel = fwd * float(entry.v)
	var mi: MeshInstance3D = entry.mesh
	if mi:
		mi.position = p3
		mi.rotation = Vector3(atan(r.slope(entry.d) * float(entry.dir)), -fwd.angle() - PI * 0.5, 0.0)
	var mat: ShaderMaterial = entry.mat
	if mat:
		mat.set_shader_parameter("brake", entry.braking)

func _advance_transition(entry: Dictionary):
	var r = map.roads[entry.road_id]
	if entry.dir > 0 and entry.d > r.total:
		var overflow: float = entry.d - r.total
		var options: Array = NEXT_FWD.get(entry.road_id, [0])
		var next_id: int = options[_rng.randi() % options.size()]
		entry.road_id = next_id
		entry.d = clampf(overflow, 0.0, maxf(0.1, map.roads[next_id].total - 0.5))
	elif entry.dir < 0 and entry.d < 0.0:
		var underflow: float = -entry.d
		var options: Array = NEXT_REV.get(entry.road_id, [0])
		var next_id: int = options[_rng.randi() % options.size()]
		entry.road_id = next_id
		entry.d = clampf(map.roads[next_id].total - underflow, 0.5, map.roads[next_id].total)

func step(dt: float, c, active: bool) -> Dictionary:
	var res := {
		"near_miss": false,
		"near_miss_speed": 0.0,
		"whoosh": 0.0,
		"drafting": false,
		"draft_boost": 0.0,
		"wrong_way": false,
		"collision": 0.0,
	}
	var run_active := active and enabled and target_count > 0 and map != null
	if not run_active:
		if cars.size() > 0 and cars[0].mesh and cars[0].mesh.visible:
			for entry in cars:
				if entry.mesh:
					entry.mesh.visible = false
		return res

	# Ensure active pool visibility matches target_count
	for i in cars.size():
		var show := i < target_count
		cars[i].active = show
		if cars[i].mesh and cars[i].mesh.visible != show:
			cars[i].mesh.visible = show

	# Player kinematic snapshot for interaction checks
	var has_player := (c != null)
	var p_pos := Vector2.ZERO
	var p_fwd := Vector2.UP
	var p_vel := Vector2.ZERO
	var p_speed := 0.0
	if has_player:
		p_pos = c.pos
		p_fwd = c.forward()
		var p_dir := 1.0 if c.v >= 0.0 else -1.0
		p_vel = Vector2.from_angle(c.heading - c.slide * p_dir) * c.v
		p_speed = absf(c.v)

		# Wrong-way detection: driving in oncoming right-hand lane at > 22 m/s
		if c.v > 22.0 and c.near is Array and c.near.size() >= 5:
			var road_dir: Vector2 = c.near[4]
			var foot2: Vector2 = c.near[2]
			var r2 := Vector2(-road_dir.y, road_dir.x)
			var p_lat: float = (p_pos - foot2).dot(r2)
			var p_align: float = p_fwd.dot(road_dir)
			if absf(p_align) > 0.42 and float(c.near[3]) < 6.45:
				if p_lat * signf(p_align) < -0.65:
					res.wrong_way = true

	# Step each active traffic vehicle
	for i in target_count:
		var car: Dictionary = cars[i]
		var r = map.roads[car.road_id]
		var desired_v: float = minf(float(car.base_v), float(r.speed_at(car.d)) * 0.72)

		# Slow down gently when approaching road junctions
		var dist_to_end: float = (r.total - float(car.d)) if int(car.dir) > 0 else float(car.d)
		if dist_to_end < 22.0 and (int(car.road_id) in [0, 3, 5, 6]):
			desired_v = minf(desired_v, 14.5)

		# Follow slower same-lane traffic car ahead cleanly
		for j in target_count:
			if i == j:
				continue
			var other: Dictionary = cars[j]
			if other.road_id == car.road_id and other.dir == car.dir:
				var gap := (float(other.d) - float(car.d)) * float(car.dir)
				if gap > 0.2 and gap < 28.0:
					if gap < 10.5:
						desired_v = minf(desired_v, maxf(1.5, float(other.v) * 0.80))
					else:
						desired_v = minf(desired_v, lerpf(float(other.v), desired_v, (gap - 10.5) / 17.5))

		# Mildly brake if player is directly in front in the same lane and slower
		if has_player:
			var car_pos0: Vector2 = car.pos
			var car_fwd0: Vector2 = car.fwd
			var to_p: Vector2 = p_pos - car_pos0
			if to_p.length_squared() < 22.0 * 22.0:
				var ahead: float = to_p.dot(car_fwd0)
				var side_d: float = absf(to_p.dot(Vector2(-car_fwd0.y, car_fwd0.x)))
				if ahead > 4.0 and ahead < 20.0 and side_d < 2.2:
					var p_along: float = p_vel.dot(car_fwd0)
					if p_along < float(car.v) - 1.5:
						desired_v = minf(desired_v, maxf(2.0, p_along))

		var need_brake: bool = float(car.v) > desired_v + 1.0
		car.v = move_toward(float(car.v), desired_v, dt * (10.5 if need_brake else 4.0))
		car.braking = lerpf(float(car.braking), 1.0 if need_brake else 0.0, minf(1.0, dt * 10.0))
		car.bump_lat = move_toward(float(car.bump_lat), 0.0, dt * 1.5)
		car.d = float(car.d) + float(car.v) * float(car.dir) * dt

		if float(car.d) > r.total or float(car.d) < 0.0:
			_advance_transition(car)
		_sync_car_transform(car)

		# Player proximity interactions (collision, near-miss, drafting)
		if not has_player:
			continue

		car.nm_cd = maxf(0.0, float(car.nm_cd) - dt)
		car.col_cd = maxf(0.0, float(car.col_cd) - dt)

		var car_pos: Vector2 = car.pos
		var car_fwd: Vector2 = car.fwd
		var car_vel: Vector2 = car.vel
		var diff: Vector2 = p_pos - car_pos
		var dist_sq := diff.length_squared()
		if dist_sq > 900.0: # > 30m
			continue

		var dist := sqrt(dist_sq)
		var right2 := Vector2(-car_fwd.y, car_fwd.x)
		var along: float = diff.dot(car_fwd)
		var across: float = diff.dot(right2)

		# 1. Car-to-Car Collision (2D OBB + radial fallback, 0.8s per-car cooldown)
		var obb_hit := absf(along) < (float(car.half_l) + 2.0) and absf(across) < (float(car.half_w) + 0.86)
		if obb_hit or dist < 1.75:
			if float(car.col_cd) <= 0.0:
				car.col_cd = 0.8
				car.nm_cd = maxf(float(car.nm_cd), 2.5)
				var impact_val := 0.35
				if c.has_method("apply_car_impact"):
					impact_val = float(c.apply_car_impact(car_pos, car_vel, 0.85))
				else:
					# Safe fallback if dynamics.gd doesn't expose apply_car_impact
					var rel_v: float = (p_vel - car_vel).length()
					impact_val = clampf(rel_v / 45.0, 0.15, 1.0)
					c.v *= maxf(0.35, 1.0 - impact_val * 0.45)
					c.contact = maxf(c.contact, 0.35)
				# Bump traffic car smoothly aside & slow it down
				var push_dir := -signf(across) if absf(across) > 0.15 else signf(float(car.lane_off))
				car.bump_lat = clampf(float(car.bump_lat) + push_dir * 1.15, -2.0, 2.0)
				car.v = maxf(3.0, float(car.v) * 0.62)
				res.collision = maxf(res.collision, impact_val)
			continue

		# 2. Near-Miss (player >= 25 m/s [90 km/h], closest pass < 2.9m, 2.5s cooldown)
		if float(car.nm_cd) <= 0.0 and float(car.col_cd) <= 0.0 and p_speed >= 25.0 and dist < 2.9:
			car.nm_cd = 2.5
			var rel_speed: float = (p_vel - car_vel).length()
			res.near_miss = true
			res.near_miss_speed = maxf(res.near_miss_speed, p_speed * 3.6)
			res.whoosh = maxf(res.whoosh, clampf(rel_speed / 75.0, 0.35, 1.0))

		# 3. Drafting / Slipstream (behind same-dir car 5..26m away, lateral < 1.9m, player > 28 m/s)
		if c.v > 28.0 and p_fwd.dot(car_fwd) > 0.82:
			if along <= -5.0 and along >= -26.0 and absf(across) < 1.9:
				var prox := 1.0 - clampf((absf(along) - 5.0) / 21.0, 0.0, 1.0)
				res.drafting = true
				res.draft_boost = maxf(res.draft_boost, 0.35 + 0.65 * prox)

	return res
