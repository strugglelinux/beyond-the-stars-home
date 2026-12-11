extends RefCounted

const HazardArt = preload("res://hazard_art.gd")

enum Attack { HIGH, LOW, STRIKE, WAVE, PRISM, LOCKDOWN, CASCADE }

const PERIOD := 4.5
const INITIAL_WINDOW := Vector3(1.55, 2.55, 3.17)
const FIRST_WINDOW := Vector3(.82, 1.68, 2.23)
const SECOND_WINDOW := Vector3(2.29, 3.10, 3.55)
const VOLLEYS := [
	[Attack.WAVE, Attack.PRISM],
	[Attack.STRIKE, Attack.LOCKDOWN],
	[Attack.CASCADE, Attack.HIGH],
	[Attack.LOW, Attack.PRISM],
]
const TIPS := [
	"COLOSSUS_LASER", "JOURNEY_ARCHIVE_LOW", "COLOSSUS_ARC", "JOURNEY_ARCHIVE_WAVE",
	"JOURNEY_ARCHIVE_PRISM", "JOURNEY_ARCHIVE_LOCKDOWN", "JOURNEY_ARCHIVE_CASCADE",
]
const COLORS := [
	Color("#d2a8ff"), Color("#c299ff"), Color("#bc95ff"), Color("#83e9ff"),
	Color("#ffe0a5"), Color("#ff9ec4"), Color("#bbc2ff"),
]
const PRISM_RANGE := 840.0
const PRISM_SPEED := 850.0


static func window(phase: float, unlocked: bool) -> Vector3:
	if not unlocked:
		return INITIAL_WINDOW
	return FIRST_WINDOW if phase < SECOND_WINDOW.x else SECOND_WINDOW


static func attack(clock: float, unlocked: bool) -> Attack:
	if not unlocked:
		return Attack.HIGH
	var pair: Array = VOLLEYS[floori(clock / PERIOD) % VOLLEYS.size()]
	return pair[0] if fposmod(clock, PERIOD) < SECOND_WINDOW.x else pair[1]


static func tracks_target(phase: float, unlocked: bool) -> bool:
	if not unlocked:
		return phase < INITIAL_WINDOW.x
	return phase < FIRST_WINDOW.x or (phase >= FIRST_WINDOW.z and phase < SECOND_WINDOW.x)


static func prism_vectors(origin: Vector2, marked_x: float) -> Array[Vector2]:
	var dx := marked_x - origin.x
	var side := -1.0 if dx < 0.0 else 1.0
	var aim := Vector2(clampf(absf(dx) * .72, 175.0, 455.0), 155.0).normalized()
	var flip := Vector2(side, 1)
	return [aim.rotated(-.27) * flip, aim * flip, aim.rotated(.27) * flip]


static func prism_preview_end(origin: Vector2, direction: Vector2, floor_y: float, width: float) -> Vector2:
	var wall := 28.0 if direction.x < 0.0 else width - 24.0
	var distance := minf(PRISM_RANGE, (wall - origin.x) / direction.x)
	if direction.y > 0.0:
		distance = minf(distance, (floor_y - origin.y) / direction.y)
	return origin + direction * distance


static func lanes(move: Attack, floor_y: float, width: float, marked_x: float, phase: float) -> Array[Rect2]:
	var x := clampf(marked_x, 190, width - 190)
	match move:
		Attack.HIGH:
			return [Rect2(0, floor_y - 83, width, 24)]
		Attack.LOW:
			return [Rect2(0, floor_y - 25, width, 25)]
		Attack.STRIKE:
			return [_column(x, floor_y, 138)]
		Attack.WAVE:
			var lane := Rect2(0, floor_y - 38, width, 38)
			if phase >= FIRST_WINDOW.y:
				var travel := clampf(inverse_lerp(FIRST_WINDOW.y, FIRST_WINDOW.z, phase), 0.0, 1.0)
				if marked_x >= width * .5:
					travel = 1.0 - travel
				lane.position.x = travel * (width - 126)
				lane.size.x = 126
			return [lane]
		Attack.LOCKDOWN:
			var floor_scale := width / 1600.0
			var travel := clampf(inverse_lerp(SECOND_WINDOW.y, SECOND_WINDOW.z, phase), 0.0, 1.0)
			var shift := sin(travel * PI) * (64.0 if marked_x >= width * .5 else -64.0)
			var barriers: Array[Rect2] = [Rect2(0, floor_y - 255, 102, 255),
				Rect2(244, floor_y - 255, 143, 255), Rect2(537, floor_y - 255, 147, 255),
				Rect2(822, floor_y - 255, 150, 255), Rect2(1117, floor_y - 255, 166, 255),
				Rect2(1422, floor_y - 255, 178, 255)]
			for i in barriers.size():
				barriers[i].position.x *= floor_scale
				barriers[i].size.x *= floor_scale
				if i == 0:
					barriers[i].size.x += shift
				else:
					barriers[i].position.x += shift
					if i == barriers.size() - 1:
						barriers[i].size.x -= shift
			return barriers
		Attack.CASCADE:
			var outside := phase < FIRST_WINDOW.y + .255
			if outside:
				return [_column(x - 150, floor_y, 74), _column(x + 150, floor_y, 74)]
			return [_column(x, floor_y, 114)]
	return []


static func _column(x: float, floor_y: float, width: float) -> Rect2:
	return Rect2(x - width * .5, floor_y - 180, width, 180)


static func draw_attack(canvas: Node2D, move: Attack, zones: Array[Rect2], origin: Vector2,
		floor_y: float, width: float, marked_x: float, clock: float, firing: bool) -> void:
	var tint: Color = COLORS[move]
	match move:
		Attack.PRISM:
			if not firing:
				var rays := prism_vectors(origin, marked_x)
				for direction in rays:
					canvas.draw_line(origin, origin + direction * 69.0, Color(tint, .59), 3.0, true)
				var bounce := prism_preview_end(origin, rays[1], floor_y, width)
				if is_equal_approx(bounce.y, floor_y):
					canvas.draw_line(bounce - Vector2(26, 4), bounce + Vector2(26, -4), Color(tint, .74), 3.0, true)
					canvas.draw_arc(bounce - Vector2(0, 5), 14, PI, TAU, 16, Color(tint, .62), 2.0, true)
			canvas.draw_circle(origin, 14, Color(tint, .44), true)
			canvas.draw_arc(origin, 20, 0, TAU, 20, tint, 2.0, true)
		Attack.WAVE:
			var zone := zones[0]
			var side := -1.0 if marked_x >= width * .5 else 1.0
			if firing:
				canvas.draw_rect(zone, Color(tint, .35))
				canvas.draw_line(Vector2(zone.position.x, zone.position.y + 2),
					Vector2(zone.end.x, zone.position.y + 2), tint, 4, true)
				HazardArt.dust_wave(canvas, zone, clock, tint, side)
			else:
				for x in range(40, int(zone.end.x), 81):
					var tip := Vector2(x, floor_y - 17)
					var tail := tip - Vector2(side * 12, 0)
					canvas.draw_polyline(PackedVector2Array([tail - Vector2(0, 6), tip, tail + Vector2(0, 6)]),
						Color(tint, .61 + sin(clock * 17 - x * .017) * .22), 2.6, true)
		Attack.HIGH, Attack.LOW:
			HazardArt.laser(canvas, zones[0], clock, not firing, firing, tint)
		_:
			if move == Attack.CASCADE and firing and zones.size() == 1:
				tint = Color("#ffacba")
			for zone in zones:
				_draw_column(canvas, zone, tint, clock, firing)
			if move == Attack.CASCADE and not firing:
				_draw_column(canvas, _column(clampf(marked_x, 190, width - 190), floor_y, 114),
					Color("#ffacba"), clock, false)
			if move == Attack.LOCKDOWN:
				if firing:
					for zone in zones:
						for node in range(3):
							var lens := Vector2(zone.get_center().x, zone.position.y + 44.0 + node * 74)
							var tilt := sin(clock * 16 + node) * 13
							var sides := PackedVector2Array([lens + Vector2(-zone.size.x * .34, tilt),
								lens - Vector2(0, 20), lens + Vector2(zone.size.x * .34, -tilt),
								lens + Vector2(0, 20), lens + Vector2(-zone.size.x * .34, tilt)])
							canvas.draw_polyline(sides, Color("#ffd2ee", .67), 2.6, true)
				for i in range(zones.size() - 1):
					var left := Vector2(zones[i].end.x + 6, floor_y - 7)
					var right := Vector2(zones[i + 1].position.x - 6, left.y)
					var safe := Color("#84f1d8")
					canvas.draw_line(left, right, Color(safe, .28), 10, true)
					canvas.draw_line(left, right, safe, 2, true)
					var center := (left + right) * .5 - Vector2(0, 10)
					canvas.draw_polyline(PackedVector2Array([center - Vector2(6, 6), center,
						center + Vector2(6, -6)]), safe, 2, true)


static func _draw_column(canvas: Node2D, zone: Rect2, tint: Color, clock: float, firing: bool) -> void:
	canvas.draw_rect(zone, Color(tint, .20 if firing else .08))
	if not firing:
		HazardArt.strike_marker(canvas, zone, clock, tint)
		return
	var path := PackedVector2Array()
	for i in range(12):
		var offset := sin(i * 7.9 + clock * 71.0) * zone.size.x * .23
		path.append(Vector2(zone.get_center().x + offset, lerpf(zone.position.y, zone.end.y - 5, i / 11.0)))
	canvas.draw_polyline(path, Color(tint, .40), zone.size.x * .39, true)
	canvas.draw_polyline(path, tint.lightened(.59), 5.2, true)
