extends "res://dock_combat.gd"

signal chilled
signal arena_hit(at: Vector2, power: int)
signal arena_part_hit(part: int, at: Vector2, power: int)
signal emp_interrupted
signal relay_hit

const GUARD := preload("res://art/journey/EN_GUARD.png")
const DIVER := preload("res://art/journey/EN_DIVER.png")
const PIRATE := preload("res://art/journey/EN_PIRATE.png")
const CRYO := preload("res://art/journey/EN_CRYO.png")
const GEAR := [
	[preload("res://art/journey/gear_scatter.png"), Color("#62e9c8"), .45],
	[preload("res://art/journey/gear_rail.png"), Color("#86c6ff"), .60],
	[preload("res://art/journey/gear_emp.png"), Color("#c78fff"), .43],
	[preload("res://art/journey/gear_mortar.png"), Color("#ffc85c"), .74],
]
const GEAR_KEYS := ["GEAR_PULSE", "GEAR_SCATTER", "GEAR_RAIL", "GEAR_EMP", "GEAR_MORTAR"]
const GEAR_RECT := Rect2(-31, -49, 78, 78)
const GEAR_S2 := [
	preload("res://art/journey/gear_scatter_s2.png"), preload("res://art/journey/gear_rail_s2.png"),
	preload("res://art/journey/gear_emp_s2.png"), preload("res://art/journey/gear_mortar_s2.png"),
]
const GEAR_S3 := [
	preload("res://art/journey/gear_scatter_s3.png"), preload("res://art/journey/gear_rail_s3.png"),
	preload("res://art/journey/gear_emp_s3.png"), preload("res://art/journey/gear_mortar_s3.png"),
]
const GEAR_TUNED := [
	preload("res://art/journey/gear_scatter_tuned.png"), preload("res://art/journey/gear_rail_tuned.png"),
	preload("res://art/journey/gear_emp_tuned.png"), preload("res://art/journey/gear_mortar_tuned.png"),
]
const SCATTER_RANGE := [285.0, 385.0]
const RAIL_LIMIT := [2, 3]
const EMP_DURATION := [1.42, 2.20]
const MORTAR_RADIUS := [90.0, 119.0]
const TUNING_COST := 5
# Sprite, body center, attack range, windup and repeat times, readable attack hue.
const KINDS := {
	&"guard": [GUARD, 541.0, 440.0, .58, 2.65, Color("#ff9b62")],
	&"diver_drone": [DRONE, 510.0, 295.0, .82, 3.23, Color("#ffc66e")],
	&"deep_diver": [DIVER, 531.0, 490.0, .76, 3.1, Color("#70e8bc")],
	&"pressure_turret": [TURRET, 542.0, 520.0, .98, 3.36, Color("#78e7fb")],
	&"cargo_turret": [TURRET, 424.0, 490.0, .97, 3.57, Color("#ffb571")],
	&"scatter_pirate": [PIRATE, 543.0, 405.0, .68, 2.91, Color("#ffa0c6")],
	&"boarding_raider": [PIRATE, 542.0, 236.0, .72, 2.92, Color("#ff8852")],
	&"frost_guard": [CRYO, 543.0, 426.0, .85, 3.32, Color("#b7dfff")],
	&"relay_pod": [DRONE, 514.0, 503.0, .69, 2.89, Color("#d9afff")],
	&"shield_guard": [GUARD, 541.0, 443.0, .82, 3.52, Color("#ff796e")],
	&"torpedo_drone": [preload("res://art/journey/foe_torpedo.png"), 538.0, 515.0, .79, 3.75, Color("#59eacc")],
	&"rail_gunner": [preload("res://art/journey/foe_gunner.png"), 547.0, 570.0, 1.03, 3.74, Color("#ffba65")],
	&"prism_sentry": [preload("res://art/journey/foe_prism.png"), 511.0, 490.0, .76, 3.31, Color("#d39fff")],
	&"repair_crawler": [preload("res://art/journey/foe_welder.png"), 552.0, 410.0, .95, 3.62, Color("#88def9")],
	&"rift_lancer": [preload("res://art/journey/foe_lancer.png"), 514.0, 565.0, 1.09, 3.8, Color("#ff747b")],
}
const FROST_SECTOR := 223.0
const AIRBORNE := [&"diver_drone", &"deep_diver", &"relay_pod", &"prism_sentry", &"rift_lancer"]
var arena_target := Rect2()
var arena_parts: Array[Rect2] = []
var relay_target := Rect2()
var loadout := 0
var tuned_modules := 0
var convoy_blocker_x := -1.0
var field_right := 1600.0
var crossfire_turrets: Dictionary[Vector2, Dictionary] = {}
var defeated_ids := PackedStringArray()
var track_defeats := false
var separate_health_bars := false
var health_bar_rects: Array[Rect2] = []


func deploy(group: Array, required := false, wave := 0) -> void:
	for placement: Array in group:
		var kind: StringName = placement[0]
		var x: float = placement[1]
		var id := "%d/%s/%s" % [wave, kind, x]
		if defeated_ids.has(id):
			continue
		var home := Vector2(x, KINDS[kind][1])
		enemies.append({"id": id, "wave": wave, "kind": kind, "pos": home, "home": home, "start": home,
			"target": home, "swing": float(placement[2]), "max_hp": int(placement[3]),
			"hp": int(placement[3]), "clock": -fposmod(x * .037, .53), "flash": 0.0,
			"side": -1.0, "volley": 0, "turret": kind in [&"pressure_turret", &"cargo_turret"],
			"required": required, "stun": 0.0, "weapon": int(placement[4]) if placement.size() > 4 else 0})


func is_convoy_blocker(enemy: Dictionary) -> bool:
	return (enemy.get("wave", 0) == 2 and enemy["kind"] == &"repair_crawler"
		and is_equal_approx(enemy["home"].x, convoy_blocker_x))


func deploy_crossfire(muzzle: Vector2, floor_y: float, high: bool) -> void:
	var side := 1.0 if high else -1.0
	var housing := muzzle - Vector2(side * 28, 0)
	var hp := 18 if high else 14
	var id := "crossfire/%s/%s" % [muzzle.x, muzzle.y]
	var head := Rect2(minf(housing.x - 16, muzzle.x - 4), housing.y - 12, 48, 24)
	var post := Rect2(housing.x - 9, housing.y, 18, floor_y - housing.y)
	var cleared := defeated_ids.has(id)
	var enemy := {"id": id, "kind": &"crossfire_turret", "pos": housing, "hp": 0 if cleared else hp, "max_hp": hp,
		"required": false, "flash": 0.0, "stun": 0.0, "hitboxes": [head, post]}
	crossfire_turrets[muzzle] = enemy
	if not cleared:
		enemies.append(enemy)


func cut_pump_power(wave: int, turret_x: float) -> void:
	for enemy in enemies:
		if enemy.get("wave", -1) != wave:
			continue
		enemy["required"] = false
		if enemy.get("turret", false) and is_equal_approx(enemy["home"].x, turret_x):
			power_down(enemy)


func power_down(enemy: Dictionary) -> void:
	enemy["offline"] = true
	burst(enemy["pos"], CYAN, 21, 158)
	pulse_ring(enemy["pos"], CYAN, 42.0)
	for bolt in bolts.duplicate():
		if bolt.get("source", "") == enemy["id"]:
			bolt["life"] = 0.0
			bolts.erase(bolt)


func required_enemies() -> int:
	var count := 0
	for enemy in enemies:
		if enemy["required"]:
			count += 1
	return count


func disperse() -> void:
	for enemy in enemies:
		enemy["retreat"] = true
		enemy["clock"] = 0.0
	for bolt in bolts.duplicate():
		if not bolt["friendly"]:
			bolts.erase(bolt)


func _tick_enemies(delta: float) -> void:
	skirmish_time = maxf(0.0, skirmish_time - delta)
	var player_center := pilot.hurt_box().get_center()
	for enemy in enemies.duplicate():
		if enemy.get("offline", false):
			continue
		var kind: StringName = enemy["kind"]
		enemy["flash"] = maxf(0.0, enemy["flash"] - delta)
		if kind == &"crossfire_turret":
			enemy["stun"] = maxf(0.0, enemy["stun"] - delta)
			continue
		var spec: Array = KINDS[kind]
		var home: Vector2 = enemy["home"]
		var time: float = enemy["clock"]
		var windup: float = spec[3]
		var pos: Vector2 = enemy["pos"]
		var attack_delta := player_center - pos
		if enemy.get("retreat", false):
			enemy["side"] = 1.0
			pos.x += delta * 265
			enemy["pos"] = pos
			if pos.x >= field_right + 10.0:
				enemies.erase(enemy)
			continue
		if enemy["stun"] > 0.0:
			enemy["stun"] = maxf(0.0, enemy["stun"] - delta)
			continue
		if time <= 0.0:
			var attack_range := maxf(spec[2], 690.0 if enemy["weapon"] == 0 else 770.0)
			pos = _patrol_position(enemy, home, player_center, attack_range, delta)
			enemy["pos"] = pos
			attack_delta = player_center - pos
			if absf(attack_delta.x) > attack_range or absf(attack_delta.y) > 265.0:
				continue
			if not _wall_between(pos, player_center).is_empty() and not _wall_between(pos, pilot.position - Vector2(0, 18)).is_empty():
				continue
			enemy["side"] = -1.0 if attack_delta.x < 0 else 1.0
			enemy["target"] = player_center
			enemy["start"] = pos
			if enemy["weapon"] > 0:
				var muzzle := _elite_muzzle(enemy)
				var sight := muzzle + Vector2(enemy["side"] * 495, 0) if enemy["weapon"] == 2 else player_center
				var cover := _wall_between(muzzle, sight)
				enemy["gun_target"] = sight if cover.is_empty() else cover["position"]
			if kind == &"rail_gunner":
				enemy["locked_rail"] = _rail_lane(pos, enemy["side"])
		skirmish_time = .72
		enemy["clock"] = time + delta
		if time < windup and enemy["clock"] >= windup:
			_attack(enemy)
		var release := time - windup
		if release >= 0.0:
			if kind == &"guard" and enemy["weapon"] == 0 and release < .16 and release + delta >= .16:
				_shot(pos, pos.direction_to(enemy["target"]) * 429.0, kind)
			elif enemy.get("dash", false):
				_tick_lunge(enemy, release, delta)
			elif kind == &"rail_gunner" and enemy["weapon"] == 0 and release < .29 and release + delta >= .29:
				var muzzle := pos + Vector2(enemy["side"] * 34, 14)
				if _wall_between(pos, muzzle).is_empty():
					_shot(muzzle, Vector2(enemy["side"] * 680.0, 0), kind)
					bolts[-1]["pressure_shell"] = true
			elif kind == &"frost_guard" and release < .34 and _frost_area(pos, enemy["side"]).intersects(pilot.hurt_box()):
				chilled.emit()
				damaged.emit(1, &"")
			elif kind == &"rift_lancer" and release < .33 and _lance_zone(enemy).intersects(pilot.hurt_box()):
				damaged.emit(1, &"arc")
		if enemy["clock"] >= float(spec[4]):
			enemy["clock"] = -0.2


func _patrol_position(enemy: Dictionary, home: Vector2, target: Vector2, attack_range: float, delta: float) -> Vector2:
	var pos: Vector2 = enemy["pos"]
	var kind: StringName = enemy["kind"]
	var flying := kind in AIRBORNE
	var swing: float = enemy["swing"]
	var goal := home.x + sin(age * 1.65 + home.x * .01) * swing
	var separation := target.x - pos.x
	if not enemy["turret"] and absf(separation) < attack_range + 180 and absf(separation) > 325:
		goal = clampf(target.x - signf(separation) * 310, home.x - 235 - swing, home.x + 235 + swing)
	var next := Vector2(move_toward(pos.x, goal, delta * 164), home.y)
	if flying:
		next.y += sin(age * 2.8 + home.x) * 10.0
	if not _wall_between(pos, next).is_empty():
		return pos
	if not flying and absf(next.x - pos.x) > .1:
		var foot := Vector2(next.x, FLOOR)
		if _wall_between(foot - Vector2(0, 8), foot + Vector2(0, 13)).is_empty():
			return pos
	return next


func _lunges(kind: StringName) -> bool:
	return kind == &"diver_drone" or kind == &"boarding_raider"


func _tick_lunge(enemy: Dictionary, elapsed: float, delta: float) -> void:
	var kind: StringName = enemy["kind"]
	var origin: Vector2 = enemy["start"]
	var target := _lunge_target(enemy)
	var duration := .45 if kind == &"diver_drone" else .36
	var pos: Vector2 = enemy["pos"]
	if elapsed < duration:
		var next := origin.lerp(target, clampf((elapsed + delta) / duration, 0, 1))
		if _wall_between(pos, next).is_empty():
			enemy["pos"] = next
		var body := Rect2(Vector2(enemy["pos"]) - Vector2(25, 15), Vector2(50, 30))
		if body.intersects(pilot.hurt_box()):
			damaged.emit(1, &"")
	else:
		enemy["pos"] = pos.move_toward(origin, delta * 190)


func _lunge_target(enemy: Dictionary) -> Vector2:
	var origin: Vector2 = enemy["start"]
	var side: float = enemy["side"]
	if enemy["kind"] == &"boarding_raider":
		return Vector2(origin.x + side * 223, 558)
	var target: Vector2 = enemy["target"]
	return Vector2(clampf(target.x + side * 33, origin.x - 268, origin.x + 268), clampf(target.y + 10, 435, 555))


func _attack(enemy: Dictionary) -> void:
	var kind: StringName = enemy["kind"]
	var pos: Vector2 = enemy["pos"]
	var side: float = enemy["side"]
	var target: Vector2 = enemy["target"]
	var direction := pos.direction_to(target)
	if direction.is_zero_approx():
		direction = Vector2(side, 0)
	enemy["dash"] = _lunges(kind) and absf(target.x - pos.x) < 265.0 and enemy["weapon"] == 0
	if enemy["weapon"] > 0:
		_elite_attack(enemy, target)
		return
	match kind:
		&"guard":
			_shot(pos, direction * 460.0, kind)
		&"diver_drone", &"boarding_raider":
			if not enemy["dash"]:
				for angle in [-.075, .075]:
					_shot(pos, direction.rotated(angle) * 440.0, kind)
			pulse_ring(pos, KINDS[kind][5], 35.0)
		&"deep_diver":
			for speed in [200.0, 263.0]:
				_shot(pos, Vector2(side * speed, -158), kind, 1, 285.0)
		&"pressure_turret", &"cargo_turret":
			_shot(pos, direction * 480, kind, 2)
			bolts[-1]["source"] = enemy.get("id", "")
		&"scatter_pirate":
			for angle: float in [-.20, 0.0, .20]:
				_shot(pos, direction.rotated(angle) * 318, kind)
		&"relay_pod":
			var height := 517.0 if enemy["volley"] % 2 == 0 else 570.0
			_shot(Vector2(pos.x, height), Vector2(side * 445.0, 0), kind)
			enemy["volley"] += 1
		&"shield_guard":
			_shot(pos, direction * 410, kind, 2)
		&"torpedo_drone":
			_shot(Vector2(pos.x, 564), Vector2(side * 495, 0), kind, 2)
			bolts[-1]["pressure_shell"] = true
			_shot(pos, direction.rotated(-side * .18) * 520, kind)
			pulse_ring(pos, KINDS[kind][5], 37.0)
		&"rail_gunner":
			var rail := _rail_lane(pos, side)
			enemy["locked_rail"] = rail
			if rail.intersects(pilot.hurt_box()):
				damaged.emit(2, &"")
			laser_fired.emit(pos)
		&"prism_sentry":
			for slope in [-.23, .09, .36]:
				_shot(pos, Vector2(side * 332, 332 * slope), kind)
		&"repair_crawler":
			for target_enemy in enemies:
				if target_enemy != enemy and target_enemy["hp"] < target_enemy["max_hp"] and pos.distance_to(target_enemy["pos"]) < 205.0:
					target_enemy["hp"] = mini(target_enemy["hp"] + 4, target_enemy["max_hp"])
					burst(target_enemy["pos"], KINDS[kind][5], 9, 110)
			_shot(pos, direction * 510.0, kind)
			bolts[-1]["pressure_shell"] = true
			var hang := clampf(absf(target.x - pos.x) / 540.0, .54, 1.1)
			_shot(pos, (target - pos) / hang - Vector2(0, 420 * hang), kind, 2, 840)
			bolts[-1]["pressure_shell"] = true
			bolts[-1]["impact_radius"] = 58.0
			cannon_fired.emit(pos)
			pulse_ring(pos, KINDS[kind][5], 41.0)
		&"frost_guard":
			for angle in [-.13, .13]:
				_shot(pos, direction.rotated(angle) * 470.0, kind)
				bolts[-1]["chill"] = true
		_:
			burst(pos, KINDS[kind][5], 11, 177)
			laser_fired.emit(pos)


func _shot(pos: Vector2, velocity: Vector2, kind: StringName, damage := 1, gravity := 0.0) -> void:
	_spawn_bolt(pos, velocity, false, damage, &"", kind in [&"pressure_turret", &"torpedo_drone"])
	bolts[-1]["tint"] = KINDS[kind][5]
	bolts[-1]["gravity"] = gravity


func _elite_muzzle(enemy: Dictionary) -> Vector2:
	return Vector2(enemy["pos"]) + Vector2(enemy["side"] * 42.0, -8)


func _elite_attack(enemy: Dictionary, target: Vector2) -> void:
	var weapon_id: int = enemy["weapon"]
	var muzzle := _elite_muzzle(enemy)
	if not _wall_between(enemy["pos"], muzzle).is_empty():
		return
	var side: float = enemy["side"]
	var aim_point := target if weapon_id != 2 else muzzle + Vector2(side * 570, 0)
	var direction := muzzle.direction_to(aim_point)
	var tint: Color = GEAR[weapon_id - 1][1]
	if weapon_id == 1:
		for angle: float in [-.26, -.13, 0.0, .13, .26]:
			_spawn_bolt(muzzle, direction.rotated(angle) * 405.0, false, 1, &"", false, false)
			bolts[-1]["tint"] = tint
	elif weapon_id == 4:
		var flight_time := clampf(absf(target.x - muzzle.x) / 440.0, .42, .94)
		_spawn_bolt(muzzle, (target - muzzle) / flight_time - Vector2(0, 280 * flight_time),
			false, 2, &"", true, false)
		bolts[-1]["tint"] = tint
		bolts[-1]["gravity"] = 560.0
		bolts[-1]["impact_radius"] = 52.0
	else:
		_spawn_bolt(muzzle, direction * (660.0 if weapon_id == 2 else 430.0), false, 2, &"", false, false)
		bolts[-1]["tint"] = tint
		bolts[-1]["pressure_shell"] = true
	if weapon_id in [1, 4]:
		cannon_fired.emit(muzzle)
	else:
		laser_fired.emit(muzzle)
	burst(muzzle, tint, 17, 188)
	pulse_ring(muzzle, tint, 35.0 if weapon_id in [2, 4] else 25.0)


func _rail_lane(pos: Vector2, side: float) -> Rect2:
	var start := pos - Vector2(0, 25)
	var end := start + Vector2(side * 740, 0)
	var wall := _wall_between(start, end)
	if not wall.is_empty():
		end = wall["position"]
	return Rect2(minf(start.x, end.x), start.y - 7, absf(end.x - start.x), 14)


func _lance_zone(enemy: Dictionary) -> Rect2:
	var aim_point: Vector2 = enemy["target"]
	return Rect2(clampf(aim_point.x, 87, field_right - 90) - 51, FLOOR - 125, 102, 125)


func _fire(power: int) -> void:
	if loadout == 0:
		super._fire(power)
		return
	var origin := _weapon_position()
	var muzzle := _muzzle(origin, aim)
	var spec: Array = GEAR[loadout - 1]
	var tint: Color = spec[1]
	cooldown = spec[2]
	recoil = 1.0
	var wall := _wall_between(Vector2(pilot.position.x, origin.y), origin)
	if wall.is_empty():
		wall = _wall_between(origin, muzzle)
	if not wall.is_empty():
		burst(wall["position"], tint, 7, 108)
		return
	var extra := _take_charge(muzzle)
	var strength := module_power(loadout, power, extra)
	var tuned := (tuned_modules & (1 << loadout)) != 0
	if extra > 0:
		tint = tint.lightened(.32)
	match loadout:
		1:
			for angle: float in [-.26, -.13, 0.0, .13, .26]:
				var pellet := _gear_bolt(muzzle, aim.rotated(angle) * 710, strength, tint)
				pellet["full_range"] = SCATTER_RANGE[int(tuned)]
				_resolve_muzzle_hit(pellet, muzzle)
			cannon_fired.emit(muzzle)
		2:
			var rail := _gear_bolt(muzzle, aim * 1040, strength, tint)
			rail["pierced"] = []
			_resolve_muzzle_hit(rail, muzzle)
			laser_fired.emit(muzzle)
		3:
			_resolve_muzzle_hit(_gear_bolt(muzzle, aim * 759, strength, tint), muzzle)
			laser_fired.emit(muzzle)
		4:
			var mortar := _gear_bolt(muzzle, aim * 500 - Vector2(0, 180), strength, tint)
			mortar["gravity"] = 570.0
			_resolve_muzzle_hit(mortar, muzzle)
			cannon_fired.emit(muzzle)
	burst(muzzle, tint, 7 + power * 2, 126)


func _gear_bolt(at: Vector2, velocity: Vector2, strength: int, tint: Color) -> Dictionary:
	_spawn_bolt(at, velocity, true, strength, &"", loadout == 4, false)
	bolts[-1]["gear"] = loadout
	bolts[-1]["tint"] = tint
	bolts[-1]["tuned"] = (tuned_modules & (1 << loadout)) != 0
	return bolts[-1]


static func module_power(slot: int, level: int, overcharge := 0) -> int:
	if slot == 1:
		return level + 1 + floori(overcharge * .5)
	return PULSE_DAMAGE[level] + overcharge + [0, 0, 4, -1, 3][slot]


func _friendly_impact(bolt: Dictionary, at: Vector2) -> bool:
	if relay_target.has_point(at):
		relay_hit.emit()
		return true
	var gear: int = bolt.get("gear", 0)
	for part in arena_parts.size():
		if not arena_parts[part].has_point(at):
			continue
		if gear == 4:
			_mortar_burst(at, bolt["power"], bolt.get("tuned", false))
			return true
		var power: int = bolt["power"]
		if gear == 1 and at.distance_to(bolt.get("origin", at)) > float(bolt.get("full_range", INF)):
			power = maxi(1, power - 2)
		if gear == 2:
			var pierced: Array = bolt["pierced"]
			var part_id := "arm/%d" % part
			if part_id in pierced:
				return false
			pierced.append(part_id)
			arena_part_hit.emit(part, at, power)
			return pierced.size() >= RAIL_LIMIT[int(bolt.get("tuned", false))]
		arena_part_hit.emit(part, at, power)
		return true
	if gear == 1 and at.distance_to(bolt.get("origin", at)) > float(bolt.get("full_range", INF)):
		return _hit_enemy(at, maxi(1, bolt["power"] - 2))
	if gear < 2:
		return super._friendly_impact(bolt, at)
	for enemy in enemies:
		if not _enemy_contains(enemy, at):
			continue
		if gear == 4:
			_mortar_burst(at, bolt["power"], bolt.get("tuned", false))
			return true
		if gear == 3:
			var interrupted: bool = enemy["kind"] == &"shield_guard" and not _shield_open(enemy)
			if enemy.has("clock") and KINDS.has(enemy["kind"]):
				interrupted = interrupted or (enemy["clock"] > .07 and enemy["clock"] < KINDS[enemy["kind"]][3])
			enemy["stun"] = EMP_DURATION[int(bolt.get("tuned", false))]
			enemy["clock"] = -.24
			_damage_enemy(enemy, at, bolt["power"])
			pulse_ring(at, GEAR[2][1], 46.0)
			if interrupted:
				emp_interrupted.emit()
			return true
		var pierced: Array = bolt["pierced"]
		if enemy in pierced:
			continue
		pierced.append(enemy)
		_apply_enemy_hit(enemy, at, bolt["power"])
		pulse_ring(at, GEAR[1][1], 19.0)
		return pierced.size() >= RAIL_LIMIT[int(bolt.get("tuned", false))]
	if not arena_target.has_point(at):
		return false
	if gear == 4:
		_mortar_burst(at, bolt["power"], bolt.get("tuned", false))
	else:
		arena_hit.emit(at, bolt["power"])
	return true


func _chill_player() -> void:
	chilled.emit()


func _bolt_blocked(bolt: Dictionary, at: Vector2) -> void:
	var radius: float = bolt.get("impact_radius", 0.0)
	if radius > 0.0:
		var stamp := at - Vector2(0, 14)
		var box := pilot.hurt_box()
		burst(stamp, bolt["tint"], 37, 265)
		pulse_ring(stamp, bolt["tint"], radius)
		exploded.emit(stamp, false)
		if stamp.distance_to(stamp.clamp(box.position, box.end)) <= radius:
			damaged.emit(bolt["power"], &"")
		return
	if bolt.get("gear", 0) == 4:
		_mortar_burst(at, bolt["power"], bolt.get("tuned", false))
		return
	super._bolt_blocked(bolt, at)


func _mortar_burst(at: Vector2, strength: int, tuned := false) -> void:
	var epicenter := at - Vector2(0, 4)
	var radius: float = MORTAR_RADIUS[int(tuned)]
	burst(epicenter, GEAR[3][1], 26, 255)
	pulse_ring(epicenter, GEAR[3][1], radius)
	exploded.emit(epicenter, false)
	if relay_target.has_area():
		var relay := relay_target.get_center()
		if epicenter.distance_to(relay) <= radius and _wall_between(epicenter, relay).is_empty():
			relay_hit.emit()
	for enemy in enemies.duplicate():
		var target: Vector2 = enemy["pos"]
		if not enemy.get("offline", false) and epicenter.distance_to(target) <= radius and _wall_between(epicenter, target).is_empty():
			_damage_enemy(enemy, target, strength)
	for part in arena_parts.size():
		var frame := arena_parts[part]
		var nearest := epicenter.clamp(frame.position, frame.end)
		if frame.has_area() and nearest.distance_to(epicenter) <= radius and _wall_between(epicenter, nearest).is_empty():
			arena_part_hit.emit(part, nearest, strength)
	if arena_target.has_area():
		var core := epicenter.clamp(arena_target.position, arena_target.end)
		if epicenter.distance_to(core) <= radius and _wall_between(epicenter, core).is_empty():
			arena_hit.emit(core, strength)


func _draw_tool_sprite() -> void:
	if loadout == 0:
		super._draw_tool_sprite()
		return
	draw_texture_rect(gear_texture(loadout, weapon), GEAR_RECT, false, pilot.modulate)
	if tuned_modules & (1 << loadout):
		draw_texture_rect(GEAR_TUNED[loadout - 1], GEAR_RECT, false, pilot.modulate)
	_draw_charge_lamp(Vector2(-11, -25))


static func gear_texture(slot: int, power: int) -> Texture2D:
	if slot == 0:
		return PULSE_LEVELS[power - 1]
	match power:
		2: return GEAR_S2[slot - 1]
		3: return GEAR_S3[slot - 1]
		_: return GEAR[slot - 1][0]


func _frost_area(pos: Vector2, side: float) -> Rect2:
	return Rect2(Vector2(pos.x - (FROST_SECTOR if side < 0 else 0.0), pos.y - 28), Vector2(FROST_SECTOR, 56))


func _shield_open(enemy: Dictionary) -> bool:
	var elapsed: float = enemy["clock"]
	return enemy.get("stun", 0.0) > 0.0 or (elapsed >= KINDS[&"shield_guard"][3] and elapsed < 2.11)


func _boss_aim_box() -> Rect2:
	return arena_target


func _enemy_contains(enemy: Dictionary, at: Vector2) -> bool:
	return not enemy.get("offline", false) and super._enemy_contains(enemy, at)


func _damage_enemy(enemy: Dictionary, at: Vector2, power: int) -> void:
	if enemy.get("offline", false):
		return
	if track_defeats and enemy.has("id") and enemy["hp"] > 0 and enemy["hp"] <= power:
		defeated_ids.append(enemy["id"])
	super._damage_enemy(enemy, at, power)


func _apply_enemy_hit(enemy: Dictionary, at: Vector2, power: int) -> void:
	var pos: Vector2 = enemy["pos"]
	if enemy["kind"] == &"shield_guard" and not _shield_open(enemy) and (at.x - pos.x) * enemy["side"] > 0.0:
		burst(at, KINDS[&"shield_guard"][5], 8, 140)
	else:
		super._apply_enemy_hit(enemy, at, power)


func _hit_enemy(at: Vector2, power: int) -> bool:
	if super._hit_enemy(at, power):
		return true
	if arena_target.has_point(at):
		arena_hit.emit(at, power)
		return true
	return false


func _draw() -> void:
	health_bar_rects.clear()
	super._draw()


func _place_health_bar(bar: Rect2, required: bool) -> Rect2:
	if not separate_health_bars:
		return bar
	var occupied := bar.grow(2)
	if required:
		occupied.position.x -= 7
		occupied.size.x += 7
	var blocked := true
	while blocked:
		blocked = false
		for previous in health_bar_rects:
			if occupied.intersects(previous):
				occupied.position.y -= 10
				bar.position.y -= 10
				blocked = true
				break
	health_bar_rects.append(occupied)
	return bar


func _draw_enemy(enemy: Dictionary) -> void:
	var kind: StringName = enemy["kind"]
	if kind == &"crossfire_turret":
		return
	var spec: Array = KINDS[kind]
	var art: Texture2D = spec[0]
	var accent: Color = spec[5]
	var pos: Vector2 = enemy["pos"]
	var clock: float = enemy["clock"]
	var windup: float = spec[3]
	var side: float = enemy["side"]
	if enemy.get("offline", false):
		draw_texture_rect(art, Rect2(pos - Vector2(62, 69.44), Vector2(124, 124)), false, Color("#647584"))
		draw_line(pos + Vector2(-10, -16), pos + Vector2(10, 4), Color("#8eabb5"), 2.5, true)
		return
	var charged := clock > .07 and clock < windup
	var size := Vector2(106, 140) if art in [GUARD, DIVER, PIRATE, CRYO] else Vector2(124, 124)
	var weapon_id: int = enemy["weapon"]
	var blocker := is_convoy_blocker(enemy)
	var body_tint := Color("#7d8a9b") if blocker else Color.WHITE
	draw_set_transform(pos, 0.0, Vector2(side, 1))
	draw_texture_rect(art, Rect2(-size * Vector2(.5, .56), size), false,
		Color("#d9fbff") if enemy["flash"] > 0.0 else body_tint)
	if weapon_id > 0:
		draw_texture_rect(GEAR[weapon_id - 1][0], Rect2(-1, -36, 62, 62), false)
	draw_set_transform(Vector2.ZERO)
	if blocker:
		var mark := pos - Vector2(0, 52)
		draw_rect(Rect2(mark - Vector2(12, 6), Vector2(24, 12)), Color("#212b36"))
		draw_line(mark + Vector2(-7, 0), mark + Vector2(7, 0), Color("#ff947b"), 3, true)
	if charged and weapon_id > 0:
		var muzzle := _elite_muzzle(enemy)
		var tint: Color = GEAR[weapon_id - 1][1]
		var length := clampf(clock / windup, 0.0, 1.0)
		var aim_point: Vector2 = enemy.get("gun_target", enemy["target"])
		draw_dashed_line(muzzle, aim_point, Color(tint, .51), 2.1, 11, true)
		draw_circle(muzzle, 7 + length * 7, Color(tint, .27), true)
		draw_arc(muzzle, 10 + length * 5, -PI / 2, -PI / 2 + TAU * length, 28, tint, 2.0, true)
	if enemy["stun"] > 0.0:
		draw_arc(pos, 33, age * 6, age * 6 + 4.8, 28, Color("#d5a5ff"), 3, true)
	elif kind == &"rail_gunner" and clock > .08 and clock < windup + .19:
		var lane: Rect2 = enemy.get("locked_rail", Rect2())
		var line := Vector2(lane.position.x, lane.get_center().y)
		var end := Vector2(lane.end.x, line.y)
		if charged:
			draw_dashed_line(line, end, accent, 2, 10, true)
		else:
			draw_line(line, end, accent.lightened(.49), 5.5, true)
	elif kind == &"rift_lancer" and clock > .08 and clock < windup + .33:
		var lane := _lance_zone(enemy)
		HazardArt.strike_marker(self, lane, age, accent)
		if not charged:
			var x := lane.get_center().x
			draw_line(Vector2(x, lane.position.y), Vector2(x, FLOOR), Color(accent, .48), lane.size.x * .48, true)
			draw_line(Vector2(x, lane.position.y), Vector2(x, FLOOR), accent.lightened(.60), 7.5, true)
	elif charged and kind == &"torpedo_drone":
		draw_dashed_line(Vector2(pos.x, 564), Vector2(pos.x + side * 527, 564), accent, 2, 10, true)
	elif charged and kind == &"cargo_turret":
		draw_dashed_line(pos, enemy["target"], Color(accent, .80), 2, 10, true)
	if kind == &"shield_guard" and not _shield_open(enemy):
		var plate := pos + Vector2(side * 39, 1)
		draw_line(plate - Vector2(0, 30), plate + Vector2(0, 29), Color(accent, .22), 11, true)
		draw_line(plate - Vector2(0, 30), plate + Vector2(0, 29), accent, 2.5, true)
	if charged and _lunges(kind):
		draw_dashed_line(pos, _lunge_target(enemy), Color(accent, .83), 3, 10, true)
	elif charged and kind == &"relay_pod":
		var y := 517.0 if enemy["volley"] % 2 == 0 else 570.0
		draw_dashed_line(Vector2(pos.x, y), Vector2(pos.x + side * 440, y), Color(accent, .72), 2, 10, true)
	elif kind == &"frost_guard" and clock > .07 and clock < windup + .34:
		var rect := _frost_area(pos, side)
		var tip := pos + Vector2(side * 29, 4)
		var edge := pos.x + side * rect.size.x
		if charged:
			draw_dashed_line(tip, Vector2(edge, rect.position.y + 4), Color(accent, .56), 2, 9, true)
			draw_dashed_line(tip, Vector2(edge, rect.end.y - 4), Color(accent, .56), 2, 9, true)
		else:
			for i in range(19):
				var along := fposmod(i / 19.0 + (clock - windup) * 2.5, 1.0)
				var stream := tip.lerp(Vector2(edge, pos.y), along)
				stream.y += sin(i * 12.3 + age * 21) * lerpf(5, 22, along)
				draw_circle(stream, 4.0 + 10 * along, Color(accent, .34 - along * .26), true)
				draw_circle(stream, 1.7, Color(accent.lightened(.4), .78 - along * .58), true)
	elif charged and weapon_id == 0 and kind not in [&"rail_gunner", &"rift_lancer", &"torpedo_drone"]:
		var target: Vector2 = enemy["target"]
		var endpoint := pos + Vector2(side * 320, 0) if kind == &"guard" else target
		draw_dashed_line(pos, endpoint, Color(accent, .58), 2, 9, true)
	if charged:
		draw_arc(pos, 15.0, -PI / 2, -PI / 2 + TAU * clock / windup, 28, accent, 2.5, true)
	var bar := _place_health_bar(Rect2(pos + Vector2(-20, size.y * .44 + 4), Vector2(40, 5)), enemy["required"])
	draw_rect(bar.grow(2), Color("#101821"))
	if enemy["required"]:
		draw_circle(bar.position + Vector2(-6, 2.5), 3.0, Color("#ffc266"), true)
	bar.size.x *= float(enemy["hp"]) / enemy["max_hp"]
	draw_rect(bar, accent)
