extends Node2D

signal damaged(amount: int, trap: StringName)
signal salvaged
signal enemy_defeated
signal repaired
signal boss_defeated
signal pulse_fired
signal laser_fired(at: Vector2)
signal cannon_fired(at: Vector2)
signal drill_sound(at: Vector2, cue: StringName)
signal exploded(at: Vector2, heavy: bool)

const Pilot = preload("res://player.gd")
const Wreck = preload("res://drill_aftermath.gd")
const HazardArt = preload("res://hazard_art.gd")
const BossArt = preload("res://boss_machine_art.gd")
enum Supply { PART, REPAIR, CHARGE }
const SUPPLY_COLORS := [Color("#ffcc76"), Color("#85efb4"), Color("#8bdfff")]
const SCRAP_ART := preload("res://art/IT_SCRAP.png")
const DRONE := preload("res://art/EN_DRONE.png")
const TURRET := preload("res://art/EN_TURRET.png")
const TURRET_HOUSING := Rect2(31, 30, 137, 91)
const PULSE := preload("res://art/WP_PULSE.png")
const PULSE_DAMAGE := [0, 4, 7, 10]
const PULSE_LEVELS := [PULSE, preload("res://art/journey/pulse_s2.png"), preload("res://art/journey/pulse_s3.png")]
const PACK_LEVELS := [null, preload("res://art/journey/pulse_pack_s2.png"), preload("res://art/journey/pulse_pack_s3.png")]
const PULSE_RECT := Rect2(-14.4, -35.0, 59.0, 59.0)
const MUZZLE_FORWARD := 39.5
const MUZZLE_RISE := 16.5
# Coordinates inside each of the two prone frames, measured on the rendered glove.
const PRONE_GRIP_PIXEL := Vector2(220, 266)
const PRONE_GLOVE_REGION := Rect2(208, 255, 23, 22)
const CYAN := Color("#65f4ee")
const ORANGE := Color("#ff9a58")
const RED := Color("#ff654c")
const FLOOR := 590.0
const BOSS_HOME := Vector2(7750, FLOOR)
const BOSS_ENTRY_X := 8370.0
const BOSS_ENTRY_TIME := 1.12
const BOSS_SECOND_SHOCK := 1.30
const BOSS_HEALTH_PER_PHASE := 72
const BOSS_HEALTH := BOSS_HEALTH_PER_PHASE * 3
# x center, distance travelled during patrol, durability, stationary
const GROUPS := {
	1: [Vector4(1682, 35, 12, 0), Vector4(1750, 18, 12, 0)],
	3: [Vector4(2620, 90, 16, 0), Vector4(2840, 85, 20, 0), Vector4(3040, 0, 20, 1), Vector4(3190, 95, 18, 0), Vector4(3340, 23, 15, 0)],
	4: [Vector4(4100, 85, 20, 0), Vector4(4370, 80, 22, 0), Vector4(4710, 0, 22, 1), Vector4(4835, 65, 26, 0), Vector4(4950, 22, 17, 0)],
	5: [Vector4(5430, 105, 20, 0), Vector4(5790, 80, 24, 0), Vector4(5980, 85, 24, 0), Vector4(6150, 0, 28, 1),
		Vector4(6255, 26, 17, 0), Vector4(6350, 45, 26, 0)],
}
const CEILING_CANNONS := {3: Vector3(3300, 222, 20), 5: Vector3(6420, 222, 28)}
const GANTRY_ARCS := {4: Rect2(4210, 386, 154, 18), 5: Rect2(6055, 419, 105, 18)}
const CANNON_LOCK := 0.58
const CANNON_FIRE := 1.46
const CANNON_CYCLE := 3.65
const CANNON_MUZZLE := 53.0
const ARC_PERIOD := 3.7
const ARC_WARN := 1.50
const ARC_FIRE := 2.35
const ARC_CLEAR := 3.07
const JET_WARNING := 1.35
const JET_START := 2.10
const JET_STOP := 2.95
const SPIKES := [Vector2(1000, 62), Vector2(2480, 74), Vector2(3150, 80), Vector2(3710, 88),
	Vector2(4310, 76), Vector2(4940, 78), Vector2(5550, 82), Vector2(6220, 88)]
# Nozzle x, cycle offset, and mounting y for an overhead jet.
const JETS := [Vector3(1390, 1.0, 0), Vector3(2320, .7, 242), Vector3(2890, 1.7, 0),
	Vector3(3820, 0.0, 0), Vector3(3915, 1.0, 0), Vector3(4160, .3, 235), Vector3(4470, 2.3, 0),
	Vector3(4680, 1.8, 0), Vector3(5650, .5, 0), Vector3(6010, 2.1, 0), Vector3(6505, 1.15, 233), Vector3(6735, 1.0, 0)]

var pilot: Pilot
var dock_hazards := true
var boss_chassis := Node2D.new()
var enemies: Array[Dictionary] = []
var wave_stage := 0
var overhead_power := true
var disabled_cannon := Vector2.ZERO
var skirmish_time := 0.0
var bolts: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var supplies: Array[Dictionary] = []
var impact_rings: Array[Dictionary] = []
var defeated_count := 0
var charge_shots := 0
var can_repair := false
var age := 0.0
var cooldown := 0.0
var recoil := 0.0
var aim := Vector2.RIGHT
var shake := 0.0
var weapon := 0
var boss_hp := BOSS_HEALTH
var boss_clock := 0.0
var boss_entry := 0.0
var boss_phase := 0
var boss_impact := 0.0
var boss_x := BOSS_ENTRY_X
var boss_charge_x := BOSS_HOME.x
var boss_side := -1.0
var boss_playing := false
var boss_gone := false
var wreck_time := -1.0
var boss_hit := 0.0
var active_volley := -1
var strike_x := 0.0


func _ready() -> void:
	# Keep the machine behind the pilot, with attack effects and the held tool in front.
	boss_chassis.z_index = -1
	add_child(boss_chassis)
	boss_chassis.draw.connect(_draw_boss_chassis)
	if is_instance_valid(pilot):
		var pack := Node2D.new()
		pack.z_index = -1
		pilot.add_child(pack)
		pack.draw.connect(_draw_power_pack.bind(pack))
		draw.connect(pack.queue_redraw)


func reset(stage: int) -> void:
	enemies.clear()
	bolts.clear()
	sparks.clear()
	supplies.clear()
	impact_rings.clear()
	defeated_count = 0
	charge_shots = 0
	cooldown = 0.0
	recoil = 0.0
	shake = 0.0
	boss_hp = BOSS_HEALTH
	boss_clock = 0.0
	boss_entry = 0.0
	boss_phase = 0
	boss_impact = 0.0
	boss_x = BOSS_HOME.x if stage > 6 else BOSS_ENTRY_X
	boss_charge_x = BOSS_HOME.x
	boss_side = -1.0
	boss_gone = stage > 6
	boss_playing = boss_gone
	wreck_time = Wreck.RESTED if boss_gone else -1.0
	boss_hit = 0.0
	active_volley = -1
	load_wave(stage)


func load_wave(stage: int) -> void:
	enemies.clear()
	bolts.clear()
	skirmish_time = 0.0
	wave_stage = stage
	overhead_power = true
	disabled_cannon = Vector2.ZERO
	load_patrols(GROUPS.get(stage, []))
	if CEILING_CANNONS.has(stage):
		var cannon: Vector3 = CEILING_CANNONS[stage]
		var position := Vector2(cannon.x, cannon.y)
		enemies.append({"ceiling": true, "pos": position, "target": position + Vector2(-160, 100),
			"hp": int(cannon.z), "max_hp": int(cannon.z), "clock": 0.0, "flash": 0.0})


func load_patrols(patrols: Array) -> void:
	for spec: Vector4 in patrols:
		var y := 526.0 if spec.w == 0.0 else 541.0
		enemies.append({"home": spec.x, "swing": spec.y, "hp": int(spec.z),
			"max_hp": int(spec.z), "turret": spec.w != 0.0, "pos": Vector2(spec.x, y),
			"clock": 0.0, "offset": fmod(spec.x * .013, TAU), "flash": 0.0})

func restore_overhead_services() -> void:
	overhead_power = false
	if wave_stage != 3:
		return
	for enemy in enemies:
		if enemy.get("ceiling", false):
			disabled_cannon = enemy["pos"]
			enemies.erase(enemy)
			burst(disabled_cannon, CYAN, 22, 170.0)
			break


func tick(delta: float, level_stage: int, power: int) -> void:
	weapon = power
	age += delta
	cooldown = maxf(0.0, cooldown - delta)
	recoil = maxf(0.0, recoil - delta * 6.0)
	shake = maxf(0.0, shake - delta * 26.0)
	boss_hit = maxf(0.0, boss_hit - delta)
	boss_impact = maxf(0.0, boss_impact - delta)
	_tick_wreck(delta)
	if power > 0:
		pilot.update_aim_facing(Input.get_axis("move_left", "move_right"))
		aim = _aim_direction()
	if power > 0 and Input.is_action_pressed("fire") and cooldown <= 0.0:
		_fire(power)
	if dock_hazards:
		_tick_hazards()
	_tick_enemies(delta)
	if level_stage == 6:
		_tick_boss(delta)
	_tick_bolts(delta)
	_tick_supplies(delta)
	for ring in impact_rings.duplicate():
		ring["time"] += delta
		if ring["time"] >= .38:
			impact_rings.erase(ring)
	for fx in sparks.duplicate():
		fx["life"] -= delta
		fx["pos"] += fx["velocity"] * delta
		fx["velocity"].y += 410.0 * delta
		if fx["life"] <= 0.0:
			sparks.erase(fx)
	queue_redraw()
	boss_chassis.queue_redraw()


func _tick_hazards() -> void:
	for spike in SPIKES:
		if absf(pilot.position.x - spike.x) < spike.y * 0.5 + 11.0 and pilot.position.y > FLOOR - 22.0:
			damaged.emit(1, &"spikes")
	for jet in JETS:
		var phase := fposmod(age + jet.y, 3.5)
		if phase >= JET_START and phase < JET_STOP and _jet_rect(jet).intersects(pilot.hurt_box()):
			damaged.emit(1, &"flame")
	if overhead_power and GANTRY_ARCS.has(wave_stage):
		var arc: Rect2 = GANTRY_ARCS[wave_stage]
		var phase := fposmod(age, ARC_PERIOD)
		if phase >= ARC_FIRE and phase < ARC_CLEAR and arc.intersects(pilot.hurt_box()):
			damaged.emit(1, &"arc")


func _tick_enemies(delta: float) -> void:
	skirmish_time = maxf(0.0, skirmish_time - delta)
	for enemy in enemies:
		enemy["flash"] = maxf(0.0, enemy["flash"] - delta)
		if enemy.get("ceiling", false):
			_tick_ceiling_cannon(enemy, delta)
			continue
		var movement := age * 1.65 + float(enemy["offset"])
		var vertical := 541.0 if enemy["turret"] else 526.0 + 18.0 * sin(movement * 1.29)
		var pos := Vector2(enemy["home"] + sin(movement) * enemy["swing"], vertical)
		enemy["pos"] = pos
		if absf(pilot.position.x - pos.x) >= 540.0:
			enemy["clock"] = 0.0
			continue
		skirmish_time = 0.85
		enemy["clock"] += delta
		if enemy["clock"] >= (2.0 if enemy["turret"] else 2.55):
			enemy["clock"] = 0.0
			var direction := signf(pilot.position.x - pos.x)
			_spawn_bolt(pos, Vector2(direction * 285.0, 0), false, 1)
		if pilot.hurt_box().grow(16.0).has_point(pos):
			damaged.emit(1, &"")


func _tick_ceiling_cannon(enemy: Dictionary, delta: float) -> void:
	var pos: Vector2 = enemy["pos"]
	var clock: float = enemy["clock"]
	if clock < CANNON_LOCK:
		var center := pilot.hurt_box().get_center()
		if center.distance_to(pos) > 545.0 or not _wall_between(pos, center).is_empty():
			enemy["clock"] = 0.0
			return
		enemy["target"] = center
	skirmish_time = 0.85
	enemy["clock"] = clock + delta
	if clock < CANNON_FIRE and enemy["clock"] >= CANNON_FIRE:
		var direction := pos.direction_to(enemy["target"])
		var muzzle := pos + direction * CANNON_MUZZLE
		# A deck plate can stop a shot between the cannon's pivot and muzzle.
		if _wall_between(pos, muzzle).is_empty():
			_spawn_bolt(muzzle, direction * 515.0, false, 2, &"", true)
		burst(muzzle, ORANGE, 15, 225.0)
		shake = maxf(shake, 3.5)
	elif enemy["clock"] >= CANNON_CYCLE:
		enemy["clock"] = 0.0


func _weapon_position() -> Vector2:
	var facing := -1.0 if pilot.portrait.flip_h else 1.0
	var lowering := 1.0 - smoothstep(0.0, 0.145, pilot.drop_time) if pilot.prone else 0.0
	var grip := Vector2(16.0, -39.5).lerp(_character_pixel_offset(PRONE_GRIP_PIXEL), lowering)
	return pilot.position + Vector2(facing * grip.x, grip.y)

func _character_pixel_offset(pixel: Vector2) -> Vector2:
	var unscaled := pixel - Vector2(Pilot.CELL) * 0.5 + pilot.portrait.offset
	return unscaled * pilot.portrait.scale


func _muzzle(grip: Vector2, direction: Vector2) -> Vector2:
	var side := 1.0 if direction.x >= 0.0 else -1.0
	var down := Vector2(-direction.y, direction.x) * side
	return grip + direction * MUZZLE_FORWARD - down * MUZZLE_RISE

func _aim_direction() -> Vector2:
	var facing := -1.0 if pilot.portrait.flip_h else 1.0
	var straight := Vector2(facing, 0.0)
	var tilt := Input.get_axis("aim_up", "aim_down")
	if not is_zero_approx(tilt):
		return Vector2(facing, tilt * (.32 if pilot.prone else 1.0)).normalized()
	if pilot.aim_locked:
		return straight
	var origin := _weapon_position()
	var barrel_y := origin.y - MUZZLE_RISE
	var targets: Array[Vector2] = []
	for enemy in enemies:
		if enemy.get("offline", false):
			continue
		var center: Vector2 = enemy["pos"]
		var low_target := center.y >= FLOOR - 45.0 or enemy.has("hitboxes")
		if (pilot.prone or low_target and absf(center.y - barrel_y) <= 48.0
				or enemy.get("ceiling", false) and pilot.position.y < 525.0):
			targets.append(center)
	var boss := _boss_aim_box()
	if pilot.prone and boss.has_area():
		targets.append(Vector2(boss.get_center().x, clampf(barrel_y, boss.position.y + 5, boss.end.y - 5)))
	var closest := 560.0
	var max_slope := 0.80 if pilot.prone else 2.4
	for target in targets:
		var offset := target - origin
		var distance := offset.length()
		if offset.x * facing < MUZZLE_FORWARD or distance >= closest or absf(offset.y) > absf(offset.x) * max_slope:
			continue
		var shot := Vector2.from_angle(offset.angle() + asin(MUZZLE_RISE * facing / distance))
		var muzzle := _muzzle(origin, shot)
		if _wall_between(origin, muzzle).is_empty() and _wall_between(muzzle, target).is_empty():
			closest = distance
			straight = shot
	return straight


func _boss_aim_box() -> Rect2:
	return _dock_boss_box()


func _dock_boss_box() -> Rect2:
	return Rect2(boss_x - 99.0, 406.0, 198.0, FLOOR - 406.0) if boss_playing and not boss_gone else Rect2()


func _wall_between(from: Vector2, to: Vector2) -> Dictionary:
	var ray := PhysicsRayQueryParameters2D.create(from, to, Pilot.TERRAIN_MASK, [pilot.get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(ray)

func _fire(power: int) -> void:
	var origin := _weapon_position()
	var muzzle := _muzzle(origin, aim)
	cooldown = 0.28 if power == 1 else 0.23
	recoil = 1.0
	var shoulder := Vector2(pilot.position.x, origin.y)
	var wall := _wall_between(shoulder, origin)
	if wall.is_empty():
		wall = _wall_between(origin, muzzle)
	if not wall.is_empty():
		burst(wall["position"], CYAN, 5, 100.0)
		return
	var extra := _take_charge(muzzle)
	_spawn_bolt(muzzle, aim * 810.0, true, PULSE_DAMAGE[power] + extra)
	if extra > 0:
		bolts.back()["tint"] = SUPPLY_COLORS[Supply.CHARGE]
	elif power > 1:
		bolts.back()["tint"] = CYAN.lerp(Color("#83bcff"), (power - 1) * .27)
	_resolve_muzzle_hit(bolts.back(), muzzle)
	burst(muzzle, CYAN, 5 + power * 2, 100.0)


func _spawn_bolt(pos: Vector2, velocity: Vector2, friendly: bool, power: int, boss_cue := &"", shell := false,
		play_cue := true) -> void:
	var visible_span := get_viewport_rect().size.length() / maxf(.1, get_canvas_transform().x.length())
	var life := (visible_span + 60) / maxf(velocity.length(), 200.0)
	bolts.append({"pos": pos, "velocity": velocity, "friendly": friendly, "power": power,
		"origin": pos, "life": life if friendly else maxf(3.3, life), "shell": shell})
	if not play_cue:
		return
	if friendly:
		pulse_fired.emit()
	elif boss_cue != &"":
		drill_sound.emit(pos, boss_cue)
	elif shell:
		cannon_fired.emit(pos)
	else:
		laser_fired.emit(pos)


func _tick_bolts(delta: float) -> void:
	for bolt in bolts.duplicate():
		bolt["life"] -= delta
		if bolt["life"] <= 0.0:
			bolts.erase(bolt)
			continue
		var from: Vector2 = bolt["pos"]
		var speed: Vector2 = bolt["velocity"]
		var to := from + speed * delta
		bolt["velocity"] = speed + Vector2(0, float(bolt.get("gravity", 0.0)) * delta)
		var wall := _wall_between(from, to)
		var reach := to if wall.is_empty() else Vector2(wall["position"]).move_toward(from, .1)
		if bolt["friendly"]:
			if _friendly_travel(bolt, from, reach):
				bolts.erase(bolt)
				continue
		else:
			var hit := _player_impact(bolt, from, reach)
			if hit != Vector2.INF:
				bolts.erase(bolt)
				if bolt.get("impact_radius", 0.0) > 0.0:
					_bolt_blocked(bolt, hit)
				else:
					if bolt.get("chill", false):
						_chill_player()
					damaged.emit(bolt["power"], &"")
				continue
		if not wall.is_empty():
			var normal: Vector2 = wall["normal"]
			var at: Vector2 = wall["position"]
			if bolt.get("reflections", 0) > 0 and normal.y < -.9:
				bolt["reflections"] -= 1
				bolt["velocity"] = speed.bounce(normal)
				bolt["pos"] = at + normal * 1.5
				bolt["tint"] = Color("#ff8eb6")
				burst(at, bolt["tint"], 21, 235.0)
				continue
			_bolt_blocked(bolt, at)
			bolts.erase(bolt)
			continue
		bolt["pos"] = to


func _player_impact(bolt: Dictionary, from: Vector2, to: Vector2) -> Vector2:
	var box := pilot.hurt_box().grow(7.0 if bolt["shell"] else 3.0)
	var steps := maxi(1, ceili(from.distance_to(to) / 8.0))
	for step in range(steps + 1):
		var sample := from.lerp(to, float(step) / steps)
		if box.has_point(sample):
			return sample
	return Vector2.INF


func _chill_player() -> void:
	pass


func _resolve_muzzle_hit(bolt: Dictionary, muzzle: Vector2) -> void:
	var start := Vector2(pilot.position.x, _weapon_position().y)
	if _friendly_travel(bolt, start, muzzle):
		bolts.erase(bolt)


func _friendly_travel(bolt: Dictionary, from: Vector2, to: Vector2) -> bool:
	var steps := maxi(1, ceili(from.distance_to(to) / 8.0))
	for step in range(steps):
		if _friendly_impact(bolt, from.lerp(to, float(step + 1) / steps)):
			return true
	return false


func _bolt_blocked(bolt: Dictionary, at: Vector2) -> void:
	burst(at, CYAN if bolt["friendly"] else ORANGE, 18 if bolt["shell"] else 5, 180.0 if bolt["shell"] else 100.0)


func _friendly_impact(bolt: Dictionary, at: Vector2) -> bool:
	return _hit_enemy(at, bolt["power"])


func _enemy_contains(enemy: Dictionary, at: Vector2) -> bool:
	if enemy.has("hitboxes"):
		for box: Rect2 in enemy["hitboxes"]:
			if box.has_point(at):
				return true
		return false
	return at.distance_squared_to(enemy["pos"]) <= 41.0 * 41.0


func _hit_enemy(at: Vector2, power: int) -> bool:
	for enemy in enemies:
		if not _enemy_contains(enemy, at):
			continue
		_apply_enemy_hit(enemy, at, power)
		return true
	if _dock_boss_box().has_point(at):
		var open := boss_open()
		burst(at, CYAN if open else ORANGE, 12, 160.0)
		pulse_ring(at, CYAN if open else ORANGE, 37.0)
		if open:
			boss_hp = maxi(0, boss_hp - power)
			boss_hit = 0.13
			shake = 3.5
			if boss_phase == 0 and boss_hp <= BOSS_HEALTH_PER_PHASE * 2:
				_start_boss_phase(1)
			elif boss_phase == 1 and boss_hp <= BOSS_HEALTH_PER_PHASE:
				_start_boss_phase(2)
			elif boss_hp == 0:
				_destroy_boss()
		return true
	return false


func _apply_enemy_hit(enemy: Dictionary, at: Vector2, power: int) -> void:
	if enemy.get("ceiling", false) and enemy["clock"] < CANNON_FIRE:
		burst(at, ORANGE, 9, 128.0)
	else:
		_damage_enemy(enemy, at, power)


func _damage_enemy(enemy: Dictionary, at: Vector2, power: int) -> void:
	enemy["hp"] -= power
	enemy["flash"] = 0.12
	burst(at, CYAN, 10, 155.0)
	if enemy["hp"] <= 0:
		enemies.erase(enemy)
		if enemy.get("ceiling", false):
			disabled_cannon = enemy["pos"]
		shake = maxf(shake, 2.0)
		burst(enemy["pos"], ORANGE, 28, 245.0)
		pulse_ring(enemy["pos"], ORANGE, 47.0)
		exploded.emit(enemy["pos"], false)
		drop_supply(enemy["pos"], Supply.PART)
		defeated_count += 1
		if defeated_count % 4 == 2:
			drop_supply(Vector2(enemy["pos"]) + Vector2(27, -7), Supply.REPAIR)
		if defeated_count % 4 == 0 or enemy.get("weapon", 0) > 0:
			drop_supply(Vector2(enemy["pos"]) + Vector2(-27, -7), Supply.CHARGE)
		enemy_defeated.emit()


func drop_supply(at: Vector2, kind: int) -> void:
	var landing := at
	var floor_hit := _wall_between(at, Vector2(at.x, FLOOR + 18))
	if not floor_hit.is_empty():
		landing = Vector2(floor_hit["position"]) - Vector2(0, 20)
	else:
		landing.y = minf(at.y + 52, FLOOR - 20)
	supplies.append({"origin": at, "land": landing, "pos": at, "time": 0.0, "kind": kind})


func _tick_supplies(delta: float) -> void:
	var target := pilot.position - Vector2(0, 28)
	for item in supplies.duplicate():
		var before: float = item["time"]
		item["time"] += delta
		var pos: Vector2 = item["pos"]
		var kind: int = item["kind"]
		if before < .48:
			var t := minf(item["time"] / .48, 1.0)
			item["pos"] = Vector2(item["origin"]).lerp(item["land"], t) - Vector2(0, 37 * sin(t * PI))
			continue
		if (kind == Supply.REPAIR and not can_repair) or (kind == Supply.CHARGE and charge_shots == 12):
			continue
		if pos.distance_to(target) > 126.0 or not _wall_between(pos, target).is_empty():
			continue
		item["pos"] = pos.move_toward(target, delta * 540.0)
		if pos.distance_to(target) > 24.0:
			continue
		supplies.erase(item)
		match kind:
			Supply.PART:
				salvaged.emit()
			Supply.REPAIR:
				can_repair = false
				repaired.emit()
			Supply.CHARGE:
				charge_shots = mini(12, charge_shots + 6)
		burst(pos, SUPPLY_COLORS[kind], 8, 85.0)
		pulse_ring(pos, SUPPLY_COLORS[kind], 23.0)


func recover_parts() -> void:
	for item in supplies.duplicate():
		if item["kind"] == Supply.PART:
			supplies.erase(item)
			salvaged.emit()


func _take_charge(muzzle: Vector2) -> int:
	if charge_shots <= 0:
		return 0
	charge_shots -= 1
	pulse_ring(muzzle, SUPPLY_COLORS[Supply.CHARGE], 24.0)
	return 2


func pulse_ring(at: Vector2, color: Color, radius: float) -> void:
	impact_rings.append({"pos": at, "color": color, "radius": radius, "time": 0.0})


func boss_open() -> bool:
	return boss_clock >= 3.6


func _boss_point(forward: float, height: float) -> Vector2:
	return Vector2(boss_x + boss_side * forward, FLOOR - height)


func _second_column_x() -> float:
	return lerpf(BOSS_HOME.x, boss_charge_x, .69)


func _tick_boss(delta: float) -> void:
	if boss_gone or pilot.position.x < 7070.0 and not boss_playing:
		return
	boss_playing = true
	if boss_entry < BOSS_ENTRY_TIME:
		boss_entry = minf(BOSS_ENTRY_TIME, boss_entry + delta)
		boss_x = lerpf(BOSS_ENTRY_X, BOSS_HOME.x, smoothstep(0.0, BOSS_ENTRY_TIME, boss_entry))
		return
	var phase := boss_phase
	var cycle := 7.0 - phase * 0.42
	var previous_clock := boss_clock
	boss_clock = fposmod(boss_clock + delta, cycle)
	if boss_clock < 0.4:
		active_volley = -1
	if previous_clock < .45 and boss_clock >= .45:
		var offset := pilot.position.x - BOSS_HOME.x
		boss_side = signf(offset) if absf(offset) >= 34.0 else -boss_side
		var reach := clampf(offset * boss_side - 56.0, 205.0, 282.0 if boss_side > 0.0 else 360.0 + phase * 35.0)
		boss_charge_x = BOSS_HOME.x + boss_side * reach
		drill_sound.emit(Vector2(boss_x, 520.0), &"windup")
	var charge := smoothstep(1.02, 2.02, boss_clock) * (1.0 - smoothstep(2.03, 3.57, boss_clock))
	boss_x = lerpf(BOSS_HOME.x, boss_charge_x, charge)
	if previous_clock < 1.02 and boss_clock >= 1.02:
		drill_sound.emit(_boss_point(105.0, 30.0), &"ram")
	var impact := Rect2(_boss_point(33, 76) - Vector2(106, 0), Vector2(212, 76))
	if boss_clock >= 1.02 and boss_clock < 2.20 and impact.intersects(pilot.hurt_box()):
		damaged.emit(2, &"")
	if phase > 0 and previous_clock < 1.40 and boss_clock >= 1.40:
		strike_x = clampf(pilot.position.x, 7150.0, 8150.0)
	if phase > 0 and boss_clock >= 2.18 and boss_clock < 2.82:
		if previous_clock < 2.18:
			drill_sound.emit(Vector2(strike_x, 447.0), &"column")
		if absf(pilot.position.x - strike_x) < 37 or absf(pilot.position.x - _second_column_x()) < 37:
			damaged.emit(1, &"")
	var shot := 0 if boss_clock >= 0.99 and boss_clock < 2.8 else 1
	if phase == 2 and boss_clock >= 0.99 and boss_clock < 3.55 and active_volley != shot:
		active_volley = shot
		_spawn_bolt(_boss_point(145, 17 if shot == 0 else 141), Vector2(boss_side * (455 if shot == 0 else 370), 0), false, 1,
			&"low" if shot == 0 else &"high")
		if shot == 0:
			bolts.back()["ground_shock"] = true
		shake = 5.0
	if phase == 2 and previous_clock < BOSS_SECOND_SHOCK and boss_clock >= BOSS_SECOND_SHOCK:
		var nozzle := _boss_point(145, 17)
		_spawn_bolt(nozzle, Vector2(boss_side * 540, 0), false, 1, &"", false, false)
		bolts.back()["ground_shock"] = true
		bolts.back()["tint"] = Color("#ffc36d")
		burst(nozzle, ORANGE, 24, 315)
		shake = 8.5
	if boss_clock > 0.9 and boss_clock < 1.5:
		shake = maxf(shake, 2.0)


func _start_boss_phase(next_phase: int) -> void:
	boss_hp = BOSS_HEALTH - BOSS_HEALTH_PER_PHASE * next_phase
	boss_phase = next_phase
	boss_clock = 0.0
	active_volley = -1
	boss_impact = 0.58
	shake = 12.0
	burst(Vector2(boss_x, 498), ORANGE, 34, 310.0)
	pulse_ring(Vector2(boss_x, 498), ORANGE, 143.0)


func _destroy_boss() -> void:
	boss_gone = true
	wreck_time = 0.0
	boss_impact = 0.0
	bolts.clear()
	shake = 18.0
	burst(_boss_point(14, 113), ORANGE, 46, 415.0)
	burst(_boss_point(-5, 93), Color("#ffe7a5"), 22, 340.0)
	pulse_ring(Vector2(boss_x, 498), ORANGE.lightened(.32), 188.0)
	exploded.emit(Vector2(boss_x, 498), true)


func _tick_wreck(delta: float) -> void:
	if not boss_gone or wreck_time >= Wreck.RESTED:
		return
	var previous := wreck_time
	wreck_time = minf(Wreck.RESTED, wreck_time + delta)
	if previous < .19 and wreck_time >= .19:
		burst(_boss_point(122, 84), ORANGE, 31, 315.0)
		shake = maxf(shake, 12.5)
	if previous < .37 and wreck_time >= .37:
		burst(_boss_point(-68, 111), Color("#ffbd68"), 24, 280.0)
		shake = maxf(shake, 9.0)
	if previous < Wreck.CLEARANCE and wreck_time >= Wreck.CLEARANCE:
		boss_defeated.emit()


func burst(at: Vector2, tint: Color, count: int, speed: float) -> void:
	for index in range(count):
		var direction := Vector2.from_angle(index * TAU / count + age * 6.2)
		var intensity := .25 + fposmod(index * .618, .75)
		sparks.append({"pos": at, "velocity": direction * speed * intensity,
			"life": .18 + intensity * .42, "tint": tint})


func _draw() -> void:
	if dock_hazards:
		for spike in SPIKES:
			for offset in range(0, roundi(spike.y), 15):
				var x: float = spike.x - spike.y * 0.5 + offset
				draw_colored_polygon(PackedVector2Array([Vector2(x, FLOOR), Vector2(x + 6, FLOOR - 22),
					Vector2(x + 13, FLOOR)]), Color("#cc805e"))
		for jet in JETS:
			HazardArt.flame_jet(self, _jet_rect(jet), fposmod(age + jet.y, 3.5), age,
				JET_WARNING, JET_START, JET_STOP, jet.z > 0.0)
		if GANTRY_ARCS.has(wave_stage):
			_draw_gantry_arc(GANTRY_ARCS[wave_stage])
		if disabled_cannon != Vector2.ZERO:
			_draw_cannon(disabled_cannon, Vector2(-.56, .82), Color("#738594"), 0.0)
	for enemy in enemies:
		_draw_enemy(enemy)
	if boss_playing:
		_draw_boss()
	_draw_supplies()
	for ring in impact_rings:
		var t: float = ring["time"] / .38
		var radius: float = ring["radius"] * (.22 + .78 * t)
		draw_arc(ring["pos"], radius, 0, TAU, 32, Color(ring["color"], .73 * (1.0 - t)), 3.0 - 2.0 * t, true)
	for bolt in bolts:
		var pos: Vector2 = bolt["pos"]
		var velocity: Vector2 = bolt["velocity"]
		var shell: bool = bolt["shell"]
		var tint: Color = bolt.get("tint", CYAN if bolt["friendly"] else ORANGE)
		if bolt.get("ground_shock", false):
			HazardArt.dust_wave(self, Rect2(pos - Vector2(45, 14), Vector2(90, 31)), age, tint, signf(velocity.x))
			draw_circle(pos, 7, tint.lightened(.68), true)
			draw_arc(pos, 18, PI, TAU, 16, tint.lightened(.25), 3, true)
			continue
		if bolt.get("tidal_wave", false):
			var trail := Rect2(pos - Vector2(48, 15), Vector2(96, 38))
			HazardArt.dust_wave(self, trail, age * 1.63, tint, signf(velocity.x))
			for crest in range(3):
				var edge := pos - Vector2(signf(velocity.x) * crest * 14, 0)
				draw_arc(edge, 14.0 + crest * 5.0, -PI, 0, 22, Color(tint, .76 - crest * .18), 3.5, true)
			draw_circle(pos, 6, tint.lightened(.56), true)
			continue
		if bolt.get("disc", false):
			draw_circle(pos, 13, Color("#56483a"), true)
			draw_arc(pos, 12, 0, TAU, 18, tint, 3.0, true)
			for tooth in range(6):
				var edge := Vector2.from_angle(age * 18 * signf(velocity.x) + tooth * TAU / 6)
				draw_line(pos + edge * 5, pos + edge * 16, tint, 4, true)
			continue
		if bolt.get("pressure_shell", false):
			var heading := velocity.normalized()
			draw_line(pos - heading * 46, pos, Color(tint, .36), 12, true)
			draw_circle(pos, 10, Color(tint, .38), true)
			draw_arc(pos, 8, 0, TAU, 20, tint, 2.7, true)
			draw_circle(pos + heading * 3, 3.5, Color("#e3fff9"), true)
			continue
		if bolt.get("hydra_shell", false):
			_draw_hydra_shell(pos, velocity.normalized(), tint)
			continue
		var tail := pos - velocity.normalized() * (39 if shell else (30 if bolt["friendly"] else 20))
		draw_line(tail, pos, Color(tint, 0.28), 23.0 if shell else 12.0, true)
		draw_line(tail, pos, tint, 7.0 if shell else 3.0, true)
		draw_circle(pos, 7.5 if shell else 4.5, Color.WHITE, true)
	if weapon > 0 and is_instance_valid(pilot) and not pilot.locked:
		_draw_held_tool()
	for fx in sparks:
		var pos: Vector2 = fx["pos"]
		var v: Vector2 = fx["velocity"]
		var tint: Color = fx["tint"]
		draw_line(pos, pos - v * .030, Color(tint, minf(1.0, fx["life"] * 4.0)), 2.0, true)


func _draw_supplies() -> void:
	for item in supplies:
		var kind: int = item["kind"]
		var pos: Vector2 = item["pos"] + Vector2(0, 2.5 * sin(age * 5.2 + item["land"].x * .06))
		var tint: Color = SUPPLY_COLORS[kind]
		draw_circle(pos, 18 + 2 * sin(age * 5.2), Color(tint, .19), true)
		if kind == Supply.PART:
			draw_texture_rect(SCRAP_ART, Rect2(pos - Vector2(23, 23), Vector2(46, 46)), false)
		else:
			var case_size := Vector2(28, 20 if kind == Supply.REPAIR else 16)
			var outline := Rect2(pos - case_size * .5, case_size)
			draw_rect(outline, tint.darkened(.35))
			draw_rect(outline.grow(-2), Color("#1c2a35"))
			if kind == Supply.REPAIR:
				draw_rect(Rect2(pos - Vector2(7, 2), Vector2(14, 4)), tint)
				draw_rect(Rect2(pos - Vector2(2, 7), Vector2(4, 14)), tint)
			else:
				for cell in range(3):
					draw_rect(Rect2(pos + Vector2(-9 + cell * 7, -4), Vector2(4, 8)), tint)


func _draw_hydra_shell(pos: Vector2, direction: Vector2, tint: Color) -> void:
	var wake := pos - direction * 105.0
	var normal := direction.orthogonal()
	draw_colored_polygon(PackedVector2Array([wake, pos - normal * 10.0,
		pos + direction * 8.0, pos + normal * 10.0]), Color(tint, .24))
	draw_line(pos - direction * 61.0, pos, Color(tint, .56), 10.0, true)
	draw_line(pos - direction * 42.0, pos, tint.lightened(.52), 4.0, true)
	draw_circle(pos, 13.0, Color(tint, .32), true)
	draw_circle(pos, 7.0, tint.lightened(.67), true)
	draw_circle(pos + direction * 2.0, 3.6, Color("#fff9ee"), true)
	for i in range(3):
		var drift := fposmod(age * 11.0 + i / 3.0, 1.0)
		var ember := pos - direction * (16 + drift * 80)
		ember += normal * sin(i * 4.3 + drift * 3.4) * (6 + drift * 13)
		draw_circle(ember, 2.8 - drift, Color(tint, .74 * (1.0 - drift)), true)


func _draw_held_tool() -> void:
	var facing := -1.0 if pilot.portrait.flip_h else 1.0
	var kick := 0.0 if pilot.prone else recoil * 8.0
	draw_set_transform(_weapon_position() - aim * kick, aim.angle(), Vector2(1, facing))
	_draw_tool_sprite()
	if pilot.portrait.animation == &"prone":
		# Redraw that frame's glove in front of the weapon so the fingers cover the grip.
		var frame: AtlasTexture = pilot.portrait.sprite_frames.get_frame_texture(&"prone", pilot.portrait.frame)
		var source := Rect2(frame.region.position + PRONE_GLOVE_REGION.position, PRONE_GLOVE_REGION.size)
		var target := Rect2(_character_pixel_offset(PRONE_GLOVE_REGION.position),
			PRONE_GLOVE_REGION.size * pilot.portrait.scale)
		draw_set_transform(pilot.position, 0.0, Vector2(facing, 1.0))
		draw_texture_rect_region(frame.atlas, target, source, pilot.modulate, false, true)
	draw_set_transform(Vector2.ZERO)
	if pilot.aim_locked:
		var muzzle := _muzzle(_weapon_position(), aim)
		var sight := muzzle + aim * 22.0
		var cross := aim.orthogonal() * 5.0
		draw_line(sight - cross, sight + cross, CYAN, 1.5, true)
		draw_circle(sight, 2.0, CYAN, true)


func _draw_tool_sprite() -> void:
	draw_texture_rect(PULSE_LEVELS[clampi(weapon - 1, 0, 2)], PULSE_RECT, false, pilot.modulate)
	_draw_charge_lamp(Vector2(0, -24))


func _draw_charge_lamp(at: Vector2) -> void:
	if charge_shots > 0:
		var lamp := Color(SUPPLY_COLORS[Supply.CHARGE], .64 + .24 * sin(age * 13.0))
		draw_rect(Rect2(at, Vector2(16, 5)), Color("#28475c"))
		for cell in range(3):
			draw_rect(Rect2(at + Vector2(2 + cell * 5, 1), Vector2(3, 3)), lamp)


func _draw_power_pack(pack: Node2D) -> void:
	if weapon < 2:
		return
	var facing := -1.0 if pilot.portrait.flip_h else 1.0
	var prone_pose := pilot.portrait.animation == &"prone"
	var mount := Vector2(-24, -68) if not prone_pose else Vector2(-18, -24)
	pack.draw_set_transform(Vector2(mount.x * facing, mount.y), -0.11 * facing if prone_pose else 0.0, Vector2(facing, 1))
	var art: Texture2D = PACK_LEVELS[weapon - 1]
	pack.draw_texture_rect(art, Rect2(-20, -20, 40, 40), false, pilot.modulate)
	if recoil > 0.0:
		pack.draw_circle(Vector2(-5, -3), 5, Color(CYAN, recoil * .23 * pilot.modulate.a), true)
	pack.draw_set_transform(Vector2.ZERO)


func _jet_rect(jet: Vector3) -> Rect2:
	return Rect2(jet.x - 32, jet.z if jet.z > 0.0 else FLOOR - HazardArt.JET_HEIGHT,
		64, 304.0 if jet.z > 0.0 else HazardArt.JET_HEIGHT)


func _draw_enemy(enemy: Dictionary) -> void:
	var pos: Vector2 = enemy["pos"]
	if enemy.get("ceiling", false):
		var clock: float = enemy["clock"]
		var target: Vector2 = enemy["target"]
		var charging := clock >= CANNON_LOCK and clock < CANNON_FIRE
		var color := CYAN if clock >= CANNON_FIRE else (ORANGE if charging else RED)
		if charging:
			draw_dashed_line(pos, target, Color(ORANGE, .70), 2.0, 11.0, true, true)
			draw_arc(target, 15.0, 0, TAU, 24, ORANGE, 1.8, true)
		var recoil_amount := 1.0 - clampf((clock - CANNON_FIRE) * 7.0, 0.0, 1.0) if clock >= CANNON_FIRE else 0.0
		_draw_cannon(pos, pos.direction_to(target), color, recoil_amount)
		draw_rect(Rect2(pos.x - 23, pos.y + 24, 46, 4), Color("#101821"))
		draw_rect(Rect2(pos.x - 23, pos.y + 24, 46.0 * enemy["hp"] / enemy["max_hp"], 4), color)
		return
	var art := TURRET if enemy["turret"] else DRONE
	var size := 119.0 if enemy["turret"] else 128.0
	var tint := Color("#ddffff") if enemy["flash"] > 0 else Color.WHITE
	draw_texture_rect(art, Rect2(pos - Vector2(size * 0.5, size * 0.55), Vector2.ONE * size), false, tint)
	if enemy["clock"] >= (1.25 if enemy["turret"] else 1.82):
		var direction := signf(pilot.position.x - pos.x)
		draw_line(pos, pos + Vector2(direction * 295.0, 0), Color(1.0, 0.54, .37, .45), 2.0, true)
		draw_circle(pos, 9 + 3 * sin(age * 24.0), RED, true)
	draw_rect(Rect2(pos.x - 22, pos.y - 40, 44, 4), Color("#101821"))
	draw_rect(Rect2(pos.x - 22, pos.y - 40, 44.0 * enemy["hp"] / enemy["max_hp"], 4), RED)


func _draw_cannon(pos: Vector2, direction: Vector2, core: Color, recoil_amount: float) -> void:
	draw_rect(Rect2(pos + Vector2(-49, -45), Vector2(98, 11)), Color("#617783"))
	draw_rect(Rect2(pos + Vector2(-16, -34), Vector2(32, 15)), Color("#35444e"))
	draw_line(pos + Vector2(-11, -33), pos + Vector2(-11, -25), Color("#617783"), 3.0)
	draw_texture_rect_region(TURRET, Rect2(pos - Vector2(38, 24), Vector2(76, 49)), TURRET_HOUSING)
	draw_set_transform(pos - direction * (8.0 * recoil_amount), direction.angle())
	draw_rect(Rect2(5, -8, 48, 16), Color("#465662"))
	draw_rect(Rect2(31, -9, CANNON_MUZZLE - 31.0, 18), Color("#293944"))
	draw_line(Vector2(49, -6), Vector2(49, 6), core, 3, true)
	draw_set_transform(Vector2.ZERO)
	draw_circle(pos, 16.0, Color("#29313d"), true)
	draw_circle(pos, 12.0, Color(core, .25), true)
	draw_circle(pos, 5.0, core, true)


func _draw_gantry_arc(arc: Rect2) -> void:
	var phase := fposmod(age, ARC_PERIOD)
	HazardArt.electrodes(self, arc, age, overhead_power and phase >= ARC_WARN and phase < ARC_FIRE,
		overhead_power and phase >= ARC_FIRE and phase < ARC_CLEAR, Color("#a396ff"))


func _draw_boss_chassis() -> void:
	if not boss_playing:
		return
	if boss_gone:
		Wreck.draw_chassis(boss_chassis, Vector2(boss_x, FLOOR), wreck_time, age, boss_side > 0.0)
		return
	var foot := Vector2(boss_x, FLOOR)
	boss_chassis.draw_set_transform(foot, 0.0, Vector2(-boss_side, 1.0))
	var tint := Color("#b0ffff") if boss_hit > 0.0 else Color.WHITE
	boss_chassis.draw_texture_rect(BossArt.HULLS[&"drill"], BossArt.hull_rect(&"drill"), false, tint)
	boss_chassis.draw_set_transform(Vector2.ZERO)
	var charge := smoothstep(.43, 1.02, boss_clock) * (1.0 - smoothstep(2.08, 3.05, boss_clock))
	BossArt.draw_systems(boss_chassis, &"drill", foot, age, charge, charge > .7, true, boss_side > 0.0)


func _draw_boss() -> void:
	if boss_gone:
		Wreck.draw_flash(self, Vector2(boss_x, FLOOR), wreck_time, boss_side > 0.0)
		return
	if boss_entry < BOSS_ENTRY_TIME:
		HazardArt.dust_wave(self, Rect2(boss_x + 33, FLOOR - 24, 150, 24), age, ORANGE, -1.0)
	if boss_impact > 0:
		var expansion := 1.0 - boss_impact / .64
		var pulse := Vector2(boss_x, 495)
		draw_circle(pulse, 38.0 + expansion * 155.0, Color(1.0, .65, .36, boss_impact * .22), true)
		draw_arc(pulse, 35.0 + expansion * 224.0, 0.0, TAU, 36, Color(1, .78, .46, boss_impact), 4, true)
	if boss_clock >= .45 and boss_clock < 1.02:
		for step in range(68, int(absf(boss_charge_x - BOSS_HOME.x)) + 80, 76):
			var tip := Vector2(BOSS_HOME.x + boss_side * step, 576)
			var tail := tip - Vector2(boss_side * 16.0, 0)
			draw_polyline(PackedVector2Array([tail - Vector2(0, 7), tip, tail + Vector2(0, 7)]), ORANGE, 3.0, true)
	if boss_phase > 0 and boss_clock >= 1.40 and boss_clock < 2.82:
		for x: float in [strike_x, _second_column_x()]:
			var plume := Rect2(x - 37.0, 170.0, 74.0, 420.0)
			if boss_clock >= 2.18:
				HazardArt.flame_plume(self, plume, boss_clock - 2.18, age)
			else:
				HazardArt.strike_marker(self, plume, age, ORANGE)
	if boss_clock >= 1.02 and boss_clock < 2.20:
		HazardArt.dust_wave(self, Rect2(_boss_point(72, 36) - Vector2(99, 0), Vector2(198, 36)), age, Color("#ffb17a"), boss_side)
	if boss_phase == 2 and boss_clock >= .45 and boss_clock < 1.73:
		var bit := _boss_point(176, 72)
		var power := smoothstep(.45, .99, boss_clock) * (1.0 - smoothstep(1.40, 1.73, boss_clock))
		for i in range(3):
			var start := -age * (11 - i * 2) + i
			var radius := 21 + power * 18 + i * 9
			draw_arc(bit, radius, start, start + PI * 1.52, 28,
				Color("#ffd38b", power * (.8 - i * .14)), 3.0, true)
		for beat in [.99, BOSS_SECOND_SHOCK]:
			var elapsed: float = boss_clock - beat
			if elapsed >= 0.0 and elapsed < .36:
				var turn := PI if boss_side > 0.0 else 0.0
				draw_arc(bit, 32 + elapsed * 174, PI * .54 + turn, PI * 1.46 + turn, 30,
					Color("#fff0bb", (1.0 - elapsed / .36) * .7), 4.3, true)
	var vent := _boss_point(13, 74)
	var shield := CYAN if boss_open() else Color("#ff9a42")
	draw_circle(vent, 14.0, Color(shield, .16), true)
	draw_arc(vent, 12.0, 0.0, TAU, 24, shield, 2.0, true)
	draw_circle(vent, 4.3 + 1.8 * sin(age * 19.0), shield, true)
