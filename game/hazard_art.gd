extends RefCounted

const JET_HEIGHT := 270.0


static func flame_jet(canvas: Node2D, rect: Rect2, phase: float, clock: float, warning_time: float,
		start: float, stop: float, down := false) -> void:
	if down:
		jet_mount(canvas, rect)
		canvas.draw_set_transform(Vector2(0, rect.position.y + rect.end.y), 0.0, Vector2(1, -1))
	var x := rect.get_center().x
	var floor_y := rect.end.y
	var base := Vector2(x, floor_y - 6)
	var firing := phase >= start and phase < stop
	var warning := phase >= warning_time and phase < start
	if firing:
		flame_plume(canvas, rect, phase - start, clock)
	canvas.draw_rect(Rect2(x - 36, floor_y - 9, 72, 9), Color("#202932"))
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(x - 28, floor_y - 9), Vector2(x - 23, floor_y - 17),
		Vector2(x + 23, floor_y - 17), Vector2(x + 28, floor_y - 9),
	]), Color("#657681"))
	canvas.draw_rect(Rect2(x - 21, floor_y - 17, 42, 5), Color("#151c24"))
	for slot in range(5):
		var port := Vector2(x - 16 + 8 * slot, floor_y - 14)
		canvas.draw_line(port - Vector2(0, 1), port + Vector2(0, 3), Color("#9eaaa9"), 1.5)

	var lamp_on := firing or not warning or int((phase - warning_time) * 7.0) % 2 == 0
	var lamp := Color("#ff6650") if firing else (Color("#ffd278") if warning else Color("#70d3a8"))
	for offset in [-30.0, 30.0]:
		var position := base + Vector2(offset, -2)
		if lamp_on and (warning or firing):
			canvas.draw_circle(position, 11, Color(lamp, .31), true)
		canvas.draw_circle(position, 4.0, lamp if lamp_on else Color("#60462f"), true)
	if warning:
		canvas.draw_dashed_line(Vector2(rect.position.x, floor_y - 25), Vector2(rect.end.x, floor_y - 25),
			Color(lamp, .85 if lamp_on else .30), 2.0, 6.0)
		canvas.draw_dashed_line(base - Vector2(0, 27), Vector2(x, rect.position.y),
			Color(lamp, .40 if lamp_on else .16), 1.7, 9.0, true)
	if down:
		canvas.draw_set_transform(Vector2.ZERO)


static func jet_mount(canvas: Node2D, rect: Rect2) -> void:
	var x := rect.get_center().x
	var top := rect.position.y - 78.0
	canvas.draw_rect(Rect2(x - 42, top, 84, 9), Color("#374857"))
	for side in [-21.0, 21.0]:
		var start := Vector2(x + side, top + 7)
		var end := Vector2(x + side, rect.position.y + 10)
		canvas.draw_line(start, end, Color("#3a4c5b"), 8, true)
		canvas.draw_line(start - Vector2(2, 0), end - Vector2(2, 0), Color("#667986"), 2, true)


static func flame_plume(canvas: Node2D, rect: Rect2, elapsed: float, clock: float) -> void:
	var base := Vector2(rect.get_center().x, rect.end.y - 6)
	var height := base.y - rect.position.y
	var glow := Color(1.0, .38, .09, .19 + .04 * sin(clock * 29.0))
	canvas.draw_circle(base - Vector2(0, height * .42), rect.size.x * .78, glow, true)
	canvas.draw_line(base, Vector2(base.x, rect.position.y + 4), Color("#ffab5d36"), rect.size.x * .29, true)
	for tongue in range(5):
		var spread := (float(tongue) - 2.0) * rect.size.x * .163
		var flicker := sin(clock * (25.0 + tongue * 2.1) + tongue * 1.9)
		var reach := height * (1.0 - absf(spread) / rect.size.x * .66 - (flicker + 1.0) * .044)
		var root := base + Vector2(spread, 1.0)
		var tip := root + Vector2(flicker * 7.0 - spread * .22, -reach)
		var flame := PackedVector2Array([
			root + Vector2(-9, 0), root + Vector2(-12, -reach * .37),
			tip, root + Vector2(10, -reach * .41), root + Vector2(9, 0),
		])
		canvas.draw_colored_polygon(flame, Color("#ff8734") if tongue % 2 == 0 else Color("#ffb04c"))
	canvas.draw_colored_polygon(PackedVector2Array([
		base + Vector2(-16, 0), base + Vector2(-14, -height * .30),
		base + Vector2(sin(clock * 31.0) * 5.0, -height * .80),
		base + Vector2(12, -height * .41), base + Vector2(16, 0),
	]), Color("#fff1b8"))
	for ember in range(7):
		var drift := fposmod(elapsed * 3.7 + ember * .163, 1.0)
		var offset := sin(ember * 2.17 + drift * 2.9) * (9 + 17 * drift)
		canvas.draw_circle(base + Vector2(offset, -drift * (rect.size.y - 4)), 2.1 - drift,
			Color(1.0, .75, .34, 1.0 - drift * .85), true)


static func crossfire_turret(canvas: Node2D, housing: Vector2, muzzle: Vector2, floor_y: float,
		tint: Color, heat: float, wrecked: bool) -> void:
	var foot := Vector2(housing.x, floor_y - 3)
	canvas.draw_rect(Rect2(foot - Vector2(20, 6), Vector2(40, 9)), Color("#293643"))
	canvas.draw_line(foot, housing, Color("#334554"), 18, true)
	canvas.draw_line(foot - Vector2(4, 0), housing - Vector2(4, 0), Color("#708898"), 3, true)
	canvas.draw_rect(Rect2(housing - Vector2(16, 12), Vector2(32, 24)), Color("#23313e"))
	if wrecked:
		canvas.draw_polyline(PackedVector2Array([housing + Vector2(-8, -12), housing + Vector2(3, -2),
			housing + Vector2(-4, 3), housing + Vector2(6, 12)]), Color("#101720"), 3, true)
		canvas.draw_line(housing, muzzle.lerp(housing, .25) + Vector2(0, 9), Color("#34343b"), 9, true)
		return
	canvas.draw_rect(Rect2(housing - Vector2(14, 12), Vector2(28, 3)), Color("#708898"))
	canvas.draw_line(housing, muzzle, Color("#42596b"), 10, true)
	canvas.draw_circle(housing, 5, Color("#596c74").lerp(tint, heat), true)
	canvas.draw_circle(muzzle, 3.5 + heat * 1.6, tint, true)
	if heat > 0.0:
		canvas.draw_circle(muzzle, 7.0 + 8.0 * heat, Color(tint, heat * .22), true)


static func electrodes(canvas: Node2D, lane: Rect2, clock: float, warning: bool, active: bool, tint: Color) -> void:
	var y := lane.get_center().y
	var left := Vector2(lane.position.x, y)
	var right := Vector2(lane.end.x, y)
	for side: Vector2 in [left, right]:
		canvas.draw_line(side - Vector2(0, 38), side - Vector2(0, 8), Color("#6e8995"), 5.0, true)
		canvas.draw_circle(side, 10, Color("#384a58"), true)
		canvas.draw_circle(side, 6.1, Color("#758893"), false, 2.0, true)
		var charged := active or warning and sin(clock * 22) > -.25
		canvas.draw_circle(side, 3.5, tint if charged else Color("#596e7a"), true)
	if not active:
		if warning:
			canvas.draw_dashed_line(left, right, Color(tint, .65), 2.0, 8.0, true)
		return
	var path := PackedVector2Array()
	for i in range(19):
		var part := i / 18.0
		var jump := sin(74.0 * clock + i * 5.7) * sin(PI * part) * lane.size.y * .43
		path.append(left.lerp(right, part) + Vector2(0, jump))
	canvas.draw_polyline(path, Color(tint, .32), 12, true)
	canvas.draw_polyline(path, tint, 5, true)
	canvas.draw_polyline(path, tint.lightened(.62), 2.6, true)


static func laser(canvas: Node2D, lane: Rect2, clock: float, warning: bool, active: bool, tint: Color) -> void:
	if not warning and not active:
		return
	var y := lane.get_center().y
	var left := Vector2(lane.position.x, y)
	var right := Vector2(lane.end.x, y)
	for endpoint: Vector2 in [left, right]:
		var outer := endpoint + Vector2(-11 if endpoint == left else 11, 0)
		canvas.draw_line(outer - Vector2(0, 26), outer + Vector2(0, 18), Color("#546c7b"), 8, true)
		canvas.draw_circle(endpoint, 12, Color("#231f35"), true)
		canvas.draw_circle(endpoint, 7.0, Color(tint, .9), false, 2.8, true)
		canvas.draw_circle(endpoint, 3.4, tint.lightened(.37), true)
	if warning:
		canvas.draw_dashed_line(left, right, Color(tint, .44 + sin(clock * 24) * .26), 2.5, 11, true)
	else:
		canvas.draw_line(left, right, Color(tint, .32), lane.size.y, true)
		canvas.draw_line(left, right, tint, 7.5 + sin(clock * 36) * 1.3, true)
		canvas.draw_line(left, right, tint.lightened(.68), 2.8, true)


static func strike_marker(canvas: Node2D, lane: Rect2, clock: float, tint: Color) -> void:
	var floor_at := Vector2(lane.get_center().x, lane.end.y - 7.0)
	var radius := lane.size.x * .5
	var alpha := .62 + sin(clock * 23) * .25
	canvas.draw_set_transform(floor_at, 0.0, Vector2(1, .26))
	canvas.draw_arc(Vector2.ZERO, radius, 0, TAU, 34, Color(tint, alpha), 2.6, true)
	canvas.draw_arc(Vector2.ZERO, radius * .62, 0, TAU, 26, Color(tint, alpha * .72), 1.9, true)
	canvas.draw_set_transform(Vector2.ZERO)
	canvas.draw_dashed_line(Vector2(floor_at.x, lane.position.y + 7), floor_at,
		Color(tint, alpha * .63), 2.0, 9.0, true)


static func dust_wave(canvas: Node2D, lane: Rect2, clock: float, tint: Color, direction: float) -> void:
	var foot := Vector2(lane.get_center().x, lane.end.y - 1)
	var half_width := lane.size.x * .5
	for piece in range(21):
		var cycle := fposmod(clock * 3.4 + piece * .173, 1.0)
		var x := direction * (half_width - cycle * lane.size.x)
		var y := -sin(cycle * PI) * (lane.size.y - 3.0) * (.21 + piece % 7 * .11)
		var at := foot + Vector2(x, y)
		var color := Color(tint.lerp(Color.WHITE, (piece % 4) * .13), .94 - cycle * .63)
		if piece % 3 == 0:
			canvas.draw_colored_polygon(PackedVector2Array([
				at + Vector2(-7, 2), at + Vector2(1, -8), at + Vector2(8, 3),
			]), color)
		else:
			canvas.draw_line(at - Vector2(direction * (7 + cycle * 10.0), -3),
				at, color, 2.5, true)
	var leading := foot + Vector2(direction * (half_width - 6), -8)
	canvas.draw_arc(leading, 11, -PI * .88, -PI * .04, 14, Color(tint, .82), 3, true)
