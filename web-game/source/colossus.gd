extends RefCounted

const HazardArt = preload("res://hazard_art.gd")
const PERIOD := 3.65
const RIFT_PAUSE := Vector2(.52, .66)
const RIFT_DURATION := 1.06
const MAW := preload("res://art/bosses/maw.png")
const FANG := preload("res://art/bosses/fang.png")
const HORN := preload("res://art/bosses/horn.png")
const VISOR := preload("res://art/bosses/visor.png")
enum HydraAttack { FAN, HIGH, RUSH, LOW }
const PATTERNS := {
	&"serpent": [&"fire", &"geyser", &"laser", &"undertow", &"rake"],
	&"twins": [&"mortar", &"ram", &"crossfire", &"pincer", &"railfan"],
	&"skull": [&"fire", &"embers", &"wave"],
	&"command": [&"shards", &"rift", &"laser"],
}
const COLORS := {
	&"fire": Color("#ff9545"), &"laser": Color("#ff5669"), &"frost": Color("#a5eaff"),
	&"mortar": Color("#ffd17c"), &"arc": Color("#b58cff"), &"wave": Color("#58decd"),
	&"embers": Color("#ff6360"), &"ram": Color("#ffc384"), &"shards": Color("#cfeb87"),
	&"crossfire": Color("#ffd28a"),
	&"undertow": Color("#72e8cd"), &"rift": Color("#c294ff"),
	&"geyser": Color("#80e5ff"), &"rake": Color("#ff7aa9"),
	&"pincer": Color("#b9a5ff"), &"railfan": Color("#ffc984"),
}
const HYDRA_HEADS := [
	Vector2(-375, -173), Vector2(-332, -280), Vector2(-232, -349),
	Vector2(-116, -297), Vector2(0, -372), Vector2(116, -297),
	Vector2(232, -349), Vector2(332, -280), Vector2(375, -173),
]
const TOOTH_HEADS := [FANG, MAW, HORN]
const HYDRA_LAMPS := [&"fire", &"laser", &"frost", &"mortar", &"arc", &"wave", &"embers", &"ram", &"shards"]
const HYDRA_HEAD_SIZE := 104.0
const HYDRA_BARREL := Vector2(44, 22)
const HYDRA_FAN_HEIGHTS := [18.0, 34.0, 284.0, 294.0, 305.0, 316.0, 277.0, 225.0, 180.0]
const HYDRA_FAN_ANGLES := [0.0, -.06, -.36, -.43, -.50, -.58, -.66, -.74, -.84]
const HYDRA_LOW_TINT := Color("#ffad66")
const HYDRA_HIGH_TINT := Color("#86d6ff")


static func available(kind: StringName) -> bool:
	return PATTERNS.has(kind)


static func slot(kind: StringName, age: float) -> int:
	var patterns: Array = PATTERNS[kind]
	return floori(age / PERIOD) % patterns.size()


static func move(kind: StringName, age: float) -> StringName:
	return PATTERNS[kind][slot(kind, age)]


static func side_for(target: float, x: float) -> float:
	return -1.0 if target < x else 1.0


static func twin_launcher(foot: Vector2, arm: int) -> Vector2:
	return foot + Vector2(-132.0 if arm == 0 else 132.0, -269)


static func lanes(attack: StringName, origin: Vector2, target: float, side: float, arena_width: float,
		travel: float) -> Array[Rect2]:
	var x := clampf(target, 170, arena_width - 170)
	var nozzle_x := origin.x + side * 194
	var end := nozzle_x + side * 475
	var width := absf(end - nozzle_x)
	var left := minf(end, nozzle_x)
	var floor_y := origin.y
	match attack:
		&"fire":
			return [Rect2(left, floor_y - 42, width, 42)]
		&"undertow":
			return [Rect2(left, floor_y - 67, width, 44)]
		&"geyser":
			return [Rect2(x - 199, floor_y - 284, 78, 284), Rect2(x - 39, floor_y - 338, 78, 338),
				Rect2(x + 121, floor_y - 284, 78, 284)]
		&"rake":
			return [Rect2(0, floor_y - lerpf(229, 77, travel), arena_width, 24)]
		&"laser":
			return [Rect2(0, floor_y - 83, arena_width, 24)]
		&"frost":
			var frost_left := nozzle_x if side > 0 else nozzle_x - width * .85
			return [Rect2(frost_left, floor_y - 75, width * .85, 36)]
		&"mortar":
			x = clampf(target, 275.0, arena_width - 275.0)
			return [Rect2(x - 154, floor_y - 173, 88, 173), Rect2(x + 66, floor_y - 173, 88, 173)]
		&"arc":
			return [Rect2(x - 52, floor_y - 153, 104, 153)]
		&"pincer":
			var distance := lerpf(245, 54, travel)
			return [Rect2(x - distance - 32, floor_y - 266, 64, 266),
				Rect2(x + distance - 32, floor_y - 266, 64, 266)]
		&"railfan":
			return [Rect2(x - 60, floor_y - 157, 120, 157)]
		&"wave":
			var waves: Array[Rect2] = []
			for direction in [side, -side]:
				var crest := clampf(origin.x + direction * lerpf(194, 950, travel), 6.0, arena_width - 6.0)
				waves.append(Rect2(crest - 67, floor_y - 49, 134, 49))
			return waves
		&"rift":
			x = clampf(target, 420.0, arena_width - 420.0)
			var elapsed := travel * RIFT_DURATION
			var second := elapsed >= RIFT_PAUSE.x
			if second:
				x = clampf(x + side * 112.0, 420.0, arena_width - 420.0)
			var progress := clampf(inverse_lerp(RIFT_PAUSE.y, RIFT_DURATION, elapsed), 0, 1) if second else elapsed / RIFT_PAUSE.x
			var separation := lerpf(352.0, 64.0, progress)
			var high := Rect2(x + separation * (1 if second else -1) - 27, floor_y - 115, 54, 51)
			var low := Rect2(x + separation * (-1 if second else 1) - 27, floor_y - 43, 54, 43)
			var gates: Array[Rect2] = [high, low]
			if second:
				gates.reverse()
			return gates
		&"embers":
			return [Rect2(x - 141, floor_y - 102, 60, 102), Rect2(x - 30, floor_y - 102, 60, 102),
				Rect2(x + 81, floor_y - 102, 60, 102)]
		&"ram":
			return [Rect2(x - 95, floor_y - 51, 190, 51)]
		&"shards":
			return [Rect2(x - 166, floor_y - 92, 162, 27), Rect2(x + 8, floor_y - 30, 162, 30)]
		&"crossfire":
			var left_gun := origin.x - 146.0
			var right_gun := origin.x + 146.0
			return [Rect2(0, floor_y - 83, left_gun, 18),
				Rect2(right_gun, floor_y - 23, arena_width - right_gun, 23)]
	return []


static func mortar_followup(areas: Array[Rect2]) -> Array[Rect2]:
	return [Rect2(areas[0].position - Vector2(104, 0), areas[0].size),
		Rect2(areas[1].position + Vector2(104, 0), areas[1].size)]


static func cue(attack: StringName) -> StringName:
	return &"flame" if attack in [&"fire", &"embers", &"wave"] else (&"spikes" if attack in [&"ram", &"shards"] else &"arc")


static func draw_machine(canvas: Node2D, kind: StringName, foot: Vector2, age: float,
		active_slot: int, attack: StringName, aim: Array[Rect2], side: float, pose: float, powered: bool,
		firing: bool, arm_mask := 3) -> Vector2:
	var nozzle := foot - Vector2(0, 200)
	var color: Color = COLORS[attack]
	var target := foot if aim.is_empty() else aim[0].get_center()
	var horizontal := attack in [&"fire", &"laser", &"frost", &"wave", &"undertow", &"rake"]
	if horizontal:
		target.x = foot.x + side * 194
	if kind == &"skull":
		nozzle = foot - Vector2(0, 211)
		if powered:
			for i in range(4):
				var x := foot.x + (i - 1.5) * 75 + sin(age * 2.3 + i) * 11
				var y := foot.y - (223 if i in [0, 3] else 329)
				HazardArt.flame_plume(canvas, Rect2(x - 25, y - (56 + pose * 25), 50, 56 + pose * 25), age, age + i * .12)
			canvas.draw_circle(nozzle, 19 + pose * 9, Color(color, pose * .24), true)
		return nozzle
	var heads: Array[Vector2] = []
	var width := 104.0
	if kind == &"twins":
		heads.assign([Vector2(-106, -291), Vector2(105, -291)])
		width = 137.0
		if attack == &"ram" and pose > 0 and (arm_mask & (1 << int(side > 0))) != 0:
			_draw_hammer(canvas, foot, target.x, side, pose)
	else:
		heads.assign([Vector2(side * 186, -321)])
		width = 221.0
		active_slot = 0
	active_slot %= heads.size()
	var order := range(heads.size())
	order.erase(active_slot)
	order.append(active_slot)
	for i: int in order:
		var at := foot + heads[i]
		var working := (i == active_slot or attack == &"crossfire") and pose > 0 and not aim.is_empty()
		var facing := -1.0 if heads[i].x <= 0 else 1.0
		var bend := sin(age * 2.5 + i) * 10 if powered else 0.0
		at.y += bend + (20 if not powered else 0)
		if attack == &"crossfire" and working:
			facing = signf(heads[i].x)
			var lane := aim[i]
			var muzzle := Vector2(lane.end.x if i == 0 else lane.position.x, lane.get_center().y)
			at = at.lerp(muzzle - Vector2(facing * width * .40, 0), pose)
		elif working:
			var goal := target - Vector2(side * width * .40, 0) if horizontal else at.lerp(target, .17)
			goal.y = minf(goal.y, foot.y - width * .29)
			at = at.lerp(goal, pose * (1.0 if horizontal else .85))
			facing = side
		var anchor := foot + (Vector2(heads[i].x * .74, -262) if kind == &"twins" else Vector2(side * 54, -157))
		_neck(canvas, anchor, at, width * .19, bend, color if working else Color("#7297a1"))
		var head: Texture2D = VISOR if kind == &"twins" else MAW
		var a := color if powered and (working or i == active_slot) else Color("#82919d")
		if kind == &"twins" and powered:
			a = COLORS[PATTERNS[kind][i]]
		var angle := 0.035 * sin(age * 2 + i)
		if working:
			angle += pose * (.17 if attack in [&"fire", &"wave"] else .06) - (.07 if firing else 0.0)
		canvas.draw_set_transform(at, facing * angle,
			Vector2(1 if facing < 0 else -1, 1))
		var size := Vector2.ONE * width
		canvas.draw_texture_rect(head, Rect2(-size * .5, size), false, Color.WHITE if powered else Color("#788794"))
		canvas.draw_circle(Vector2(-width * (.13 if kind == &"twins" else .12), -width * .11),
			width * .05, Color(a, .82 if powered else .21), true)
		if working:
			var mark := Vector2(-width * .14, -width * .11)
			canvas.draw_arc(mark, width * (.12 + pose * .07), -PI * .8, PI * .64, 24, Color(a, .64 + pose * .24), 2.5, true)
		if working and kind != &"twins":
			var muzzle := Vector2(-width * .40, 0)
			canvas.draw_polyline(PackedVector2Array([Vector2(width * .22, width * .10),
				Vector2(-width * .10, width * .20), muzzle + Vector2(4, width * .08 + pose * 9)]),
				Color("#8497a5"), width * .05, true)
			canvas.draw_circle(muzzle, width * (.045 + pose * .025), Color(a, .84), true)
		canvas.draw_set_transform(Vector2.ZERO)
		if kind == &"twins" and attack == &"mortar":
			var launcher := twin_launcher(foot, i)
			canvas.draw_line(launcher + Vector2(0, 19), launcher, Color("#526777"), 20, true)
			canvas.draw_circle(launcher, 11, Color("#192734"), true)
			canvas.draw_circle(launcher, 4 + pose * 4, Color(color, .26 + pose * .65), true)
		if i == active_slot:
			nozzle = at + Vector2(facing * width * .40, 1).rotated(facing * angle)
	return nozzle


static func _draw_hammer(canvas: Node2D, foot: Vector2, target: float, side: float, pose: float) -> void:
	var shoulder := foot + Vector2(side * 177, -258)
	var hand := (shoulder + Vector2(side * 48, 63)).lerp(Vector2(target, foot.y - 22), pose)
	var joint := shoulder.lerp(hand, .46) - Vector2(0, 43)
	for segment: Array in [[shoulder, joint], [joint, hand]]:
		canvas.draw_line(segment[0], segment[1], Color("#29323e"), 26, true)
		canvas.draw_line(segment[0], segment[1], Color("#bb784a"), 13, true)
	canvas.draw_circle(joint, 16, Color("#77828d"), true)
	canvas.draw_circle(joint, 7, Color("#f5c176"), true)
	canvas.draw_colored_polygon(PackedVector2Array([hand + Vector2(-46, -10), hand + Vector2(36, -19),
		hand + Vector2(52, -6), hand + Vector2(44, 18), hand + Vector2(-45, 18)]), Color("#46536b"))
	for x in [-31, -10, 11, 32]:
		canvas.draw_line(hand + Vector2(x, 4), hand + Vector2(x, 20), Color("#a7b7bb"), 8, true)


static func _neck(canvas: Node2D, root: Vector2, head: Vector2, width: float, bend: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for j in range(13):
		var t := j / 12.0
		var at := root.lerp(head, t) + Vector2(sin(PI * t) * (bend + (head.x - root.x) * .19), 0)
		points.append(at)
	canvas.draw_polyline(points, Color("#18212d"), width + 8, true)
	canvas.draw_polyline(points, Color("#4e6575"), width, true)
	for j in range(2, 12):
		var normal := (points[j + 1] - points[j - 1]).normalized().orthogonal() * width * .53
		canvas.draw_line(points[j] - normal, points[j] + normal, Color("#9baab1"), 4, true)
		canvas.draw_circle(points[j], width * .11, Color(tint, .7), true)


static func _hydra_lane(head: int, side: float) -> int:
	return head if side < 0.0 else HYDRA_HEADS.size() - 1 - head


static func hydra_direction(attack: HydraAttack, head: int, side: float) -> Vector2:
	if attack != HydraAttack.FAN:
		return Vector2(side, 0)
	var pitch: float = HYDRA_FAN_ANGLES[_hydra_lane(head, side)]
	return Vector2(side * cos(pitch), sin(pitch))


static func hydra_tint(attack: HydraAttack, head: int, side: float) -> Color:
	var lane := _hydra_lane(head, side)
	if attack == HydraAttack.FAN and lane >= 2:
		return Color("#dc86ff").lerp(HYDRA_HIGH_TINT, (lane - 2) / 6.0)
	return HYDRA_HIGH_TINT if attack == HydraAttack.HIGH else HYDRA_LOW_TINT


static func _hydra_head(foot: Vector2, head: int, attack: HydraAttack, side: float, pose: float, age: float) -> Vector2:
	var rest: Vector2 = HYDRA_HEADS[head] + Vector2(0, sin(age * 2.5 + head) * 8)
	var height := 77.0 if attack == HydraAttack.HIGH else 18.0
	if attack == HydraAttack.FAN:
		height = HYDRA_FAN_HEIGHTS[_hydra_lane(head, side)]
	else:
		height -= (head % 3 - 1) * 4.0
	var ready := Vector2((head - 4) * 78 + side * 24, -height - HYDRA_BARREL.y)
	return foot + rest.lerp(ready, pose)


static func hydra_muzzle(foot: Vector2, head: int, attack: HydraAttack, side: float) -> Vector2:
	return _hydra_head(foot, head, attack, side, 1.0, 0.0) + Vector2(side * HYDRA_BARREL.x, HYDRA_BARREL.y)


static func draw_hydra(canvas: Node2D, foot: Vector2, age: float, attack: HydraAttack,
		side: float, pose: float, rush: float, flash: float, powered: bool) -> void:
	var heads: Array[Vector2] = []
	for i in HYDRA_HEADS.size():
		var direction := hydra_direction(attack, i, side)
		var head := _hydra_head(foot, i, attack, side, pose, age if powered else 0.0)
		head += Vector2(side * rush * 57, rush * 38 + (0 if powered else 20))
		head -= direction * flash * 14.0
		heads.append(head)
		var lamp: Color = COLORS[HYDRA_LAMPS[i]]
		var root := foot + Vector2((i - 4) * 35, -130)
		_neck(canvas, root, head, 20, 8.0 * cos(age + i), lamp.lerp(hydra_tint(attack, i, side), pose))
	for i in heads.size():
		var lamp: Color = COLORS[HYDRA_LAMPS[i]] if powered else Color("#71808d")
		var tint := hydra_tint(attack, i, side)
		var facing := side if pose > .26 or rush > .16 else signf(i - 4.5)
		canvas.draw_set_transform(heads[i], 0.0, Vector2(-facing, 1))
		var size := Vector2.ONE * HYDRA_HEAD_SIZE
		canvas.draw_texture_rect(TOOTH_HEADS[i % 3], Rect2(-size * .5, size), false,
			Color.WHITE if powered else Color("#788794"))
		canvas.draw_circle(Vector2(-12, -11), 5, lamp.lerp(tint, pose * .8), true)
		if pose > .26:
			var muzzle := Vector2(-HYDRA_BARREL.x, HYDRA_BARREL.y)
			var flight := hydra_direction(attack, i, side) * Vector2(-side, 1)
			canvas.draw_polyline(PackedVector2Array([Vector2(-9, 10), muzzle - flight * 12, muzzle]),
				Color("#344656"), 12, true)
			canvas.draw_line(muzzle - flight * 14, muzzle, Color("#adb9c1"), 4, true)
			var charge := pose * pose
			canvas.draw_circle(muzzle, 12.0 + charge * 7, Color(tint, .18 * charge), true)
			canvas.draw_circle(muzzle, 3.0 + 4.0 * charge, Color(tint.lightened(charge * .55), .22 + .66 * charge), true)
			if flash > 0.0:
				var spark := muzzle + flight * flash * 14.0
				canvas.draw_circle(spark, 22.0 * flash, Color(tint, .48 * flash), true)
				canvas.draw_arc(spark, lerpf(31, 11, flash), 0, TAU, 24, Color(tint, flash * .75), 2.6, true)
				canvas.draw_line(spark, spark + flight * 53.0 * flash, Color(tint.lightened(.7), flash), 6, true)
	canvas.draw_set_transform(Vector2.ZERO)


static func draw_command_warning(canvas: Node2D, attack: StringName, areas: Array[Rect2],
		nozzle: Vector2, clock: float) -> void:
	var tint: Color = COLORS[attack]
	for area: Rect2 in areas:
		if not area.has_area():
			continue
		var direction := 1.0 if area.get_center().x >= nozzle.x else -1.0
		var count := clampi(ceili(area.size.x / 64.0), 3, 32)
		for i in count:
			var phase := fposmod(clock * .22 + i * .17, 1.0)
			var x := lerpf(area.position.x + 8, area.end.x - 8, (i + .5) / count)
			var at := Vector2(x + direction * (phase - .5) * 12, area.get_center().y)
			var strength := .68 + sin(clock * 4.0 + i * .6) * .10
			canvas.draw_circle(at, 9, Color(tint, .14), true)
			canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(direction * 8, 0),
				at + Vector2(-direction * 5, -4), at + Vector2(-direction * 2, 0),
				at + Vector2(-direction * 5, 4)]), Color(tint, strength))
			if attack == &"shards":
				canvas.draw_circle(at - Vector2(direction * 12, 0), 1.8, Color(tint, .28), true)


static func draw_command_target(canvas: Node2D, area: Rect2, clock: float, tint: Color) -> void:
	if not area.has_area():
		return
	var center := Vector2(area.get_center().x, area.end.y - 3)
	var pulse := .86 + sin(clock * 4.0) * .14
	# The outer diffuse footprint covers the actual width; no tall aim column or box.
	for layer in range(3):
		var scale := 1.0 - layer * .26
		var patch := PackedVector2Array()
		for step in range(28):
			var angle := step * TAU / 28.0
			patch.append(center + Vector2(cos(angle) * area.size.x * .5 * scale,
				sin(angle) * 10 * scale))
		canvas.draw_colored_polygon(patch, Color(tint, (.15 + layer * .045) * pulse))
	for i in range(9):
		var phase := fposmod(clock * .6 + i * .163, 1.0)
		var x := lerpf(area.position.x + 5, area.end.x - 5, i / 8.0)
		var at := Vector2(x, center.y - phase * (5 + i % 3 * 3))
		var edge := i == 0 or i == 8
		var size := 4.5 if edge else 2.0 + (i % 3) * .7
		if edge:
			at.y = center.y - 9
			canvas.draw_circle(at, 8, Color(tint, .18), true)
		canvas.draw_colored_polygon(PackedVector2Array([at - Vector2(size, 0),
			at + Vector2(size * .4, -size), at + Vector2(size, size * .3)]),
			Color(tint, .80 if edge else (.48 + .20 * (1.0 - phase)) * pulse))


static func draw_attack(canvas: Node2D, attack: StringName, areas: Array[Rect2], nozzle: Vector2,
		side: float, clock: float, elapsed: float, active: bool) -> void:
	var color: Color = COLORS[attack]
	match attack:
		&"rake":
			HazardArt.laser(canvas, areas[0], clock, not active, active, color)
			return
		&"geyser", &"pincer":
			for zone in areas:
				if not active:
					HazardArt.strike_marker(canvas, zone, clock, color)
					continue
				var base := Vector2(zone.get_center().x, zone.end.y)
				var peak := Vector2(base.x, zone.position.y)
				canvas.draw_line(base, peak, Color(color, .30), zone.size.x, true)
				canvas.draw_line(base, peak, Color(color, .67), 31, true)
				canvas.draw_line(base, peak, color.lightened(.65), 8, true)
				for spark in range(8):
					var height := fposmod(clock * 3.8 + spark * .193, 1.0)
					var point := base.lerp(peak, height) + Vector2(sin(spark * 11.5 + clock * 9) * 24, 0)
					canvas.draw_circle(point, 3 + 4 * (1.0 - height), Color(color, .79 - height * .49), true)
			return
		&"railfan":
			if not active:
				HazardArt.strike_marker(canvas, areas[0], clock, color)
			canvas.draw_arc(nozzle, 25 + sin(clock * 20) * 5, 0, TAU, 22, color, 3.0, true)
			return
		&"undertow":
			var swell := 7.0 + sin(clock * 24) * 2.0
			canvas.draw_circle(nozzle, swell + 9, Color(color, .22), true)
			canvas.draw_arc(nozzle, swell + 13, clock * 6, clock * 6 + PI * 1.3, 20, color, 2.4, true)
			return
		&"mortar":
			var targets := areas + mortar_followup(areas)
			for i in targets.size():
				var lane: Rect2 = targets[i]
				var marker := color if i < 2 else Color("#a4ddff")
				var impact := Vector2(lane.get_center().x, lane.end.y - 8)
				canvas.draw_set_transform(impact, 0.0, Vector2(1, .24))
				canvas.draw_arc(Vector2.ZERO, lane.size.x * .5, 0, TAU, 32,
					Color(marker, .52 + sin(clock * 22) * .23), 4, true)
				canvas.draw_arc(Vector2.ZERO, 28, clock * 5 + i, clock * 5 + i + PI * 1.44,
					24, Color(marker, .59), 3, true)
				canvas.draw_set_transform(Vector2.ZERO)
			return
		&"wave":
			for i in areas.size():
				var wave := areas[i]
				var heading := side if i == 0 else -side
				if active:
					HazardArt.flame_plume(canvas, wave, elapsed, clock)
					HazardArt.dust_wave(canvas, wave, clock, Color("#ff9c55"), heading)
					var root := Vector2(wave.get_center().x, wave.end.y)
					var crest := PackedVector2Array([root - Vector2(heading * 66.0, 2), root - Vector2(heading * 31.0, 38),
						root + Vector2(heading * 33.0, -42), root + Vector2(heading * 65.0, -3)])
					canvas.draw_polyline(crest, Color("#ffd39b", .68), 6, true)
				else:
					HazardArt.strike_marker(canvas, wave, clock, Color("#ff9554"))
			return
		&"rift":
			for i in areas.size():
				var lane := areas[i]
				var tint := Color("#a9e0ff") if lane.size.y > 45 else color
				var center := lane.get_center()
				canvas.draw_set_transform(center, 0.0, Vector2(1, lane.size.y / lane.size.x))
				canvas.draw_circle(Vector2.ZERO, 26, Color(tint, .24 if active else .08), true)
				canvas.draw_arc(Vector2.ZERO, 23, clock * 10, clock * 10 + TAU * .86, 24, tint, 3.2, true)
				canvas.draw_arc(Vector2.ZERO, 17, -clock * 8, -clock * 8 + PI, 18, Color(tint, .65), 2.0, true)
				canvas.draw_arc(Vector2.ZERO, 30, clock * 5 + i, clock * 5 + i + PI * 1.28,
					24, Color(tint, .39), 1.6, true)
				canvas.draw_set_transform(Vector2.ZERO)
				if active:
					var seam := PackedVector2Array()
					for j in range(9):
						seam.append(Vector2(center.x + sin(j * 4.1 + clock * 38) * 12,
							lerpf(lane.position.y, lane.end.y, j / 8.0)))
					canvas.draw_polyline(seam, Color(tint, .60), 11, true)
					canvas.draw_polyline(seam, tint.lightened(.65), 3, true)
			return
	if attack == &"crossfire":
		if active:
			for i in areas.size():
				var lane := areas[i]
				var tint := Color("#92caff") if i == 0 else Color("#ffac65")
				var left := Vector2(lane.position.x, lane.get_center().y)
				var right := Vector2(lane.end.x, left.y)
				canvas.draw_line(left, right, Color(tint, .28), lane.size.y, true)
				canvas.draw_line(left, right, tint, 8 + sin(clock * 32) * 1.35, true)
				canvas.draw_line(left, right, tint.lightened(.61), 3, true)
		return
	for lane in areas:
		var horizontal := attack in [&"fire", &"laser", &"frost", &"wave", &"shards"]
		var from := Vector2(lane.position.x if side > 0 else lane.end.x, lane.get_center().y)
		var to := Vector2(lane.end.x if side > 0 else lane.position.x, from.y)
		if not active:
			if horizontal:
				canvas.draw_rect(lane, Color(color, .10 + .035 * sin(clock * 25)))
				canvas.draw_dashed_line(from, to, Color(color, .75), 2.2, 13, true)
			else:
				HazardArt.strike_marker(canvas, lane, clock, color)
			continue
		if attack not in [&"fire", &"laser", &"wave", &"ram"]:
			var join := from if horizontal else Vector2(lane.get_center().x, lane.position.y)
			canvas.draw_line(nozzle, join, Color(color, .72 * (1.0 - smoothstep(0, .32, elapsed))), 3, true)
		match attack:
			&"fire":
				var normal := (from - nozzle).normalized().orthogonal()
				for i in range(13):
					var p := fposmod(clock * 3.15 + i * .103, 1.0)
					var drift := normal * sin(i * 5.2 + p * 6) * minf(17, nozzle.distance_to(from) * .21)
					var plume := nozzle.lerp(from, p) + drift * p
					canvas.draw_circle(plume, 3.0 + p * 11, Color("#ff6f35") if i % 3 > 0 else Color("#ffc965"), true)
				var flame := PackedVector2Array([from])
				for i in range(1, 20):
					var p := i / 20.0
					flame.append(from.lerp(to, p) - Vector2(0, lane.size.y * (.31 + .17 * sin(i * 7.3 - clock * 32))))
				flame.append(to)
				for i in range(19, 0, -1):
					var p := i / 20.0
					flame.append(from.lerp(to, p) + Vector2(0, lane.size.y * (.33 + .15 * sin(i * 9.1 - clock * 36))))
				canvas.draw_colored_polygon(flame, Color("#fa5934"))
				for i in range(16):
					var p := fposmod(clock * 1.85 + i * .129, 1.0)
					var point := from.lerp(to, p) + Vector2(0, sin(i * 7.1 + p * 10) * lane.size.y * .29)
					var tail := point - Vector2(side * (12 + i % 5 * 6), 0)
					canvas.draw_line(tail, point,
						Color("#fff3ae") if i % 3 == 0 else Color("#ffb449"), 3 + i % 4 * 2, true)
			&"frost":
				canvas.draw_line(from, to, Color(color, .28), lane.size.y * .88, true)
				for i in range(23):
					var p := fposmod(clock * 1.1 + i * .097, 1.0)
					var center := from.lerp(to, p) + Vector2(0, sin(i * 14.7 + p * 5.0) * lane.size.y * .36)
					var length := 8.0 + i % 5 * 4
					var tail := center - Vector2(side * length, 0)
					canvas.draw_line(tail, center, color.lerp(Color.WHITE, float(i % 4) / 5.0),
						5.0 + i % 3 * 2, true)
			&"laser":
				canvas.draw_line(from, to, Color(color, .32), lane.size.y, true)
				canvas.draw_line(from, to, color, 12, true)
				canvas.draw_line(from, to, Color("#fff0e3"), 3, true)
				canvas.draw_line(nozzle, Vector2(nozzle.x, from.y), color, 10, true)
				canvas.draw_circle(Vector2(nozzle.x, from.y), 13 + 2 * sin(clock * 30), color.lightened(.54), true)
			&"arc":
				var top := Vector2(lane.get_center().x, lane.position.y)
				var points := PackedVector2Array()
				var jitter := 29.0
				for j in range(9):
					points.append(top + Vector2(sin(clock * 74 + j * 5.6) * jitter,
						lane.size.y * j / 8.0))
				canvas.draw_polyline(points, Color(color, .29), lane.size.x * .7, true)
				canvas.draw_polyline(points, color.lightened(.52), 6, true)
				var impact := Rect2(lane.position.x, lane.end.y - 38, lane.size.x, 38)
				HazardArt.dust_wave(canvas, impact, clock, color, side)
			&"embers":
				HazardArt.flame_plume(canvas, lane, elapsed, clock)
			&"shards":
				for i in range(10):
					var p := fposmod(clock * 3.2 + i * .127, 1.0)
					var point := from.lerp(to, p) + Vector2(0, sin(i * 3.25) * lane.size.y * .25)
					var a := point - Vector2(side * 18, -4)
					var b := point - Vector2(side * 10, 5)
					canvas.draw_colored_polygon(PackedVector2Array([point, a, b]), color.lightened(.24))
			_:
				HazardArt.dust_wave(canvas, lane, clock, color, side)
