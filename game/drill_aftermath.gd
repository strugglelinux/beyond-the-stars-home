extends RefCounted

const BossArt = preload("res://boss_machine_art.gd")
const DRILL := preload("res://art/bosses/drill.png")
const CLEARANCE := 1.42
const RESTED := 2.8
# Each fragment keeps the material and silhouette of the rebuilt chassis.
const PARTS := [
	{ "src": Rect2(439, 485, 234, 74), "rest": Vector2(99, -26), "pitch": -.16, "hop": 21, "delay": .10 },
	{ "src": Rect2(237, 485, 202, 74), "rest": Vector2(-35, -29), "pitch": .11, "hop": 24, "delay": .14 },
	{ "src": Rect2(240, 305, 428, 182), "rest": Vector2(6, -67), "pitch": -.14, "hop": 37, "delay": .12 },
	{ "src": Rect2(367, 143, 287, 163), "rest": Vector2(63, -126), "pitch": .53, "hop": 70, "delay": .05 },
	{ "src": Rect2(48, 296, 213, 143), "rest": Vector2(-194, -32), "pitch": -.25, "hop": 59, "delay": .21 },
]
const SMOKE := Color("#262a31")
const CHAR := Color("#20212a")
const HOT := Color("#ff8b32")
const LIGHT := Color("#fff1bd")


static func draw_chassis(canvas: Node2D, origin: Vector2, elapsed: float, clock: float, mirrored: bool) -> void:
	# Fragments drop at different times. The cooked parts then stay where they landed.
	var mirror := Vector2(-1.0 if mirrored else 1.0, 1.0)
	canvas.draw_set_transform(origin, 0.0, mirror)
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(-232, 0), Vector2(-171, -20), Vector2(-118, -8), Vector2(-52, -5),
		Vector2(12, -10), Vector2(73, -8), Vector2(112, -16), Vector2(170, -2)
	]), Color("#24232b"))
	var original := BossArt.hull_rect(&"drill")
	var scale := original.size / DRILL.get_size()
	for piece in PARTS:
		var source: Rect2 = piece["src"]
		var center := source.get_center()
		var from := original.position + center * scale
		var delay: float = piece["delay"]
		var fall := smoothstep(delay, delay + .82, elapsed)
		var rest: Vector2 = piece["rest"]
		var lifted := from.lerp(rest, fall) - Vector2(0, sin(PI * fall) * float(piece["hop"]))
		var size := source.size * scale * lerpf(1.0, .89, fall)
		var tint := Color.WHITE.lerp(Color("#716761"), clampf(elapsed * 2.35, 0, .98))
		canvas.draw_set_transform(origin + lifted * mirror, float(piece["pitch"]) * fall * mirror.x, mirror)
		canvas.draw_texture_rect_region(DRILL, Rect2(-size * .5, size), source, tint)
	canvas.draw_set_transform(origin, 0.0, mirror)
	if elapsed > .46:
		_draw_damage(canvas, smoothstep(.46, 1.17, elapsed), clock)
	_draw_fragments(canvas, elapsed)
	_draw_smoke(canvas, elapsed, clock)
	canvas.draw_set_transform(Vector2.ZERO)


static func _draw_damage(canvas: Node2D, intensity: float, clock: float) -> void:
	# Scorched open hull, exposed bars and a spiderweb in the tilted cabin window.
	var hole := PackedVector2Array([
		Vector2(-64, -104), Vector2(-49, -100), Vector2(-39, -109), Vector2(-17, -89),
		Vector2(14, -92), Vector2(25, -68), Vector2(7, -55), Vector2(-8, -53),
		Vector2(-20, -67), Vector2(-43, -62), Vector2(-59, -81)
	])
	canvas.draw_colored_polygon(hole, Color(CHAR, intensity))
	for i in range(4):
		var end := Vector2(-51 + i * 19, -76 + (i % 2) * 8)
		canvas.draw_line(end - Vector2(6, 23), end + Vector2(2, 8), Color(.47, .35, .28, intensity), 3.0, true)
	canvas.draw_polyline(PackedVector2Array([
		Vector2(-63, -106), Vector2(-50, -102), Vector2(-39, -109), Vector2(-19, -89),
		Vector2(14, -92), Vector2(25, -68)
	]), Color(.85, .54, .32, intensity * .75), 2.1, true)
	var window := PackedVector2Array([Vector2(39, -155), Vector2(89, -132), Vector2(77, -108), Vector2(25, -132)])
	canvas.draw_colored_polygon(window, Color(.12, .17, .18, intensity * .92))
	for tip in [Vector2(39, -155), Vector2(74, -139), Vector2(77, -109), Vector2(29, -127)]:
		canvas.draw_line(Vector2(55, -133), tip, Color(.49, .58, .57, intensity * .72), 1.2, true)
	var glow := intensity * (.32 + .13 * sin(clock * 8.6))
	canvas.draw_circle(Vector2(-29, -75), 16, Color(HOT, glow * .30), true)
	canvas.draw_circle(Vector2(-34, -73), 3.5, Color("#f78c4c", glow + .16), true)
	canvas.draw_line(Vector2(4, -58), Vector2(20, -39), Color("#33313a", intensity), 3.2, true)


static func _draw_fragments(canvas: Node2D, elapsed: float) -> void:
	for i in range(17):
		var t := maxf(0.0, elapsed - (.085 + (i % 4) * .075))
		if t <= 0.0:
			continue
		var distance := ((i * 73) % 440) - 218.0
		var progress := clampf(t / (.43 + (i % 6) * .094), 0, 1)
		var target := Vector2(distance, -3.0 - i % 5)
		var arc := sin(progress * PI) * (64.0 + i % 7 * 13)
		var point := Vector2(-25, -106).lerp(target, progress) - Vector2(0, arc)
		var bulk := 4.0 + i % 6 * 1.3
		var corner := PackedVector2Array()
		for edge in range(4):
			corner.append(point + Vector2.from_angle(edge * 1.55 + i * 1.9 + progress * (3 + i % 4)) * (bulk + edge % 2 * 3.0))
		var metal := Color("#a37d64") if i % 5 == 0 else Color("#514b47").lerp(Color("#81898a"), i % 4 * .09)
		canvas.draw_colored_polygon(corner, metal)


static func _draw_smoke(canvas: Node2D, elapsed: float, clock: float) -> void:
	for index in range(22):
		var start := .19 + index * .047
		var lifespan := 1.42 + index % 5 * .23
		var t := (elapsed - start) / lifespan
		if t <= 0 or t >= 1:
			continue
		var side := -1.0 if index % 2 == 0 else 1.0
		var center := Vector2(-24 + side * (index % 6 * 7 + t * 124), -124 - (40 + index % 6 * 11) * t)
		var radius := (12.0 + 64.0 * t) * (.84 + index % 4 * .12)
		var opacity := smoothstep(0, .16, t) * (1 - smoothstep(.43, 1.0, t))
		canvas.draw_circle(center, radius, Color(SMOKE, opacity * .41), true)
		canvas.draw_circle(center - Vector2(radius * .27, radius * .35), radius * .67,
			Color("#62544b", opacity * .29), true)
	if elapsed >= 1.4:
		for i in range(6):
			var life := fposmod(clock * .35 + i * .173, 1.0)
			var center := Vector2(-43 + 53 * life + sin(clock + i) * 9, -74 - 117 * life)
			canvas.draw_circle(center, 7 + life * 27, Color(SMOKE, .25 * sin(life * PI)), true)


static func draw_flash(canvas: Node2D, origin: Vector2, elapsed: float, mirrored: bool) -> void:
	for i in range(3):
		var delay: float = [0.0, .19, .37][i]
		var local := elapsed - delay
		if local < 0.0 or local > .86:
			continue
		var offset: Vector2 = [Vector2(-14, -113), Vector2(-122, -84), Vector2(68, -111)][i]
		var epicenter := origin + offset * Vector2(-1.0 if mirrored else 1.0, 1.0)
		var expansion := smoothstep(0, .69, local)
		var heat := 1.0 - smoothstep(.19, .69, local)
		var size := (44.0 + 131.0 * expansion) * (1.0 if i == 0 else .64)
		for layer in range(4, 0, -1):
			var radius := size * (.38 + layer * .19)
			canvas.draw_circle(epicenter, radius,
				Color(HOT.lerp(LIGHT, (4 - layer) * .27), heat * (.13 + (4 - layer) * .083)), true)
		if local < .36:
			var plume := PackedVector2Array()
			for segment in range(20):
				var angle := segment * TAU / 20.0
				var tear := .72 + .26 * sin(segment * 5.805 + i * 2.9) ** 2
				var direction := Vector2.from_angle(angle) * Vector2(1.0, 1.16)
				plume.append(epicenter + direction * size * tear)
			canvas.draw_colored_polygon(plume, Color("#ffc470", .58 * (1.0 - smoothstep(.095, .36, local))))
		var flash := (1.0 - smoothstep(.018, .16, local)) * (1.0 if i == 0 else .68)
		canvas.draw_circle(epicenter, size * .76, Color(LIGHT, flash), true)
		canvas.draw_arc(epicenter, (24 + 217 * expansion) * (1.0 if i == 0 else .59), 0.0, TAU, 56,
			Color(1.0, .77, .50, heat * .64), 2.8, true)
		if flash > .02:
			canvas.draw_line(epicenter - Vector2(91, 0) * flash, epicenter + Vector2(102, 0) * flash,
				Color("#ffe8b2", flash), 3.0, true)
