extends RefCounted

const NEBULA := preload("res://art/orbit/nebula.png")
const X17 := preload("res://art/orbit/x17.png")
const GIANT := preload("res://art/orbit/ring_giant.png")
const FOUNDRY := preload("res://art/orbit/foundry.png")
const SIZE := Vector2(1280, 720)
const AQUA := Color("#a4dfef")
const GOLD := Color("#f1b675")


static func deep_field(canvas: Node2D, t: float, drive: float) -> void:
	var drift := fposmod(t * 3.0, 68.0)
	canvas.draw_texture_rect(NEBULA, Rect2(-70 - drift, -56, 1455, 820), false)
	for index in range(238):
		var depth := 0.52 + (index % 11) * .132
		var x := fposmod(index * 87.471 + index * index * 2.41 - t * (11 + drive * 49) * depth, SIZE.x + 45.0)
		var y := fposmod(index * 171.531 + index * index * .712, SIZE.y)
		var strength := .24 + (index % 8) * .083 + sin(t * .72 + index) * .045
		var pos := Vector2(x, y)
		var tint := Color(AQUA.lerp(Color.WHITE, (index % 4) * .22), strength)
		if index % 31 == 0:
			star(canvas, pos, 2.0 + (index % 5) * .56, tint)
		elif depth > 1.3 and drive > .3:
			canvas.draw_line(pos, pos + Vector2(1 + 32 * drive * depth, drive * 5), Color(tint, strength * .6), 1.0, true)
		else:
			canvas.draw_circle(pos, .52 + depth * .40, tint, true)
	star(canvas, Vector2(1114 - drift * .2, 185), 32, Color("#f1ba8bb5"))


static func star(canvas: Node2D, at: Vector2, size: float, tint: Color) -> void:
	for ring in range(3, 0, -1):
		canvas.draw_circle(at, size * ring, Color(tint, tint.a * (.055 + (3 - ring) * .033)), true)
	canvas.draw_line(at - Vector2(size * 1.8, 0), at + Vector2(size * 1.8, 0), Color(tint, tint.a * .38), 1.3, true)
	canvas.draw_line(at - Vector2(0, size), at + Vector2(0, size), Color(tint, tint.a * .45), 1.1, true)
	canvas.draw_circle(at, maxf(1.1, size * .22), tint.lerp(Color.WHITE, .36), true)


static func planet(canvas: Node2D, texture: Texture2D, at: Vector2, radius: float, tint := Color.WHITE) -> void:
	var reach := Vector2.ONE * radius * 1.13
	canvas.draw_texture_rect(texture, Rect2(at - reach, reach * 2.0), false, tint)


static func ringed(canvas: Node2D, at: Vector2, radius: float, tilt: float, tint := Color.WHITE) -> void:
	_rings(canvas, at, radius, tilt, tint.a, false)
	planet(canvas, GIANT, at, radius, tint)
	_rings(canvas, at, radius, tilt, tint.a, true)


static func _rings(canvas: Node2D, at: Vector2, radius: float, tilt: float, alpha: float, front: bool) -> void:
	for strand in range(31):
		if strand in [10, 11, 21]:
			continue
		var reach := radius * (1.28 + strand * .026)
		var color := Color("#89a6bc").lerp(Color("#e7bf9f"), (strand % 12) / 11.0)
		var path := PackedVector2Array()
		for step in range(49):
			var angle := step * PI / 48.0 + (0.0 if front else PI)
			path.append(at + Vector2(cos(angle) * reach, sin(angle) * reach * .30).rotated(tilt))
		canvas.draw_polyline(path, Color(color, alpha * (.18 + .25 * sin(strand * .37) ** 2)),
			maxf(1.0, radius * .014), true)


static func foundry_surface(canvas: Node2D, t: float, tint := Color.WHITE) -> void:
	for band in range(31):
		var tone := Color("#10192e").lerp(Color("#826e69"), pow(band / 30.0, 1.37))
		canvas.draw_rect(Rect2(0, band * 22, 1280, 23), tone * tint)
	for index in range(68):
		var x := fposmod(index * 91.81 + index * index * .821, 1280.0)
		var y := fposmod(index * 52.36, 340.0)
		canvas.draw_circle(Vector2(x, y), .62 + (index % 4) * .17, Color(.72, .86, .97, .38 - y / 1150.0), true)
	ringed(canvas, Vector2(922, 197), 99, -.21, Color(.98, .96, 1.0, .86))
	planet(canvas, X17, Vector2(639, 133), 34, Color("#e1bfbe"))
	var peaks := PackedVector2Array()
	for index in range(13):
		peaks.append(Vector2(index * 107.0, 384 + sin(index * 2.13) * 49 + (index % 3) * 12))
	peaks.append(Vector2(1284, 720))
	peaks.append(Vector2(0, 720))
	canvas.draw_colored_polygon(peaks, Color("#424957") * tint)
	var near := PackedVector2Array()
	for index in range(12):
		near.append(Vector2(index * 117.0, 442 + sin(index * 2.56) * 30 + (index % 2) * 18))
	near.append(Vector2(1287, 720))
	near.append(Vector2(0, 720))
	canvas.draw_colored_polygon(near, Color("#262f3e") * tint)
	for index in range(42):
		var x := fposmod(index * 78.3 - t * (12 + index % 11), 1280)
		var y := 361.0 + fposmod(index * 28.1, 190)
		canvas.draw_line(Vector2(x, y), Vector2(x + 9 + index % 17, y + 2),
			Color(.79, .72, .68, .12 + (index % 4) * .026), 1.25, true)
	canvas.draw_rect(Rect2(0, 518, 1280, 202), Color("#1c2632"))
	canvas.draw_line(Vector2(0, 518), Vector2(1280, 518), Color("#768692"), 3.5, true)
	for x in range(0, 1280, 62):
		canvas.draw_line(Vector2(x, 538), Vector2(x + 27, 538), Color("#a08264"), 4.0, true)
	for x in [72.0, 379.0, 704.0, 1002.0, 1200.0]:
		var base := Vector2(x, 518)
		canvas.draw_line(base, base - Vector2(0, 31), Color("#5e7480"), 4.0)
		canvas.draw_circle(base - Vector2(0, 34), 16.0, Color(.79, .42, .23, .14), true)
		canvas.draw_circle(base - Vector2(0, 34), 3.0, GOLD, true)


static func station(canvas: Node2D) -> void:
	canvas.draw_rect(Rect2(865, 368, 416, 150), Color("#1b2531"))
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(865, 369), Vector2(943, 310), Vector2(1280, 310),
		Vector2(1280, 369)
	]), Color("#354452"))
	canvas.draw_rect(Rect2(1100, 198, 96, 319), Color("#364553"))
	canvas.draw_rect(Rect2(1100, 214, 96, 25), Color("#547082"))
	canvas.draw_line(Vector2(1148, 204), Vector2(1148, 148), Color("#7c919b"), 3.0, true)
	star(canvas, Vector2(1148, 148), 12.0, Color("#ffac66"))
	for y in [270, 291, 317, 340]:
		canvas.draw_rect(Rect2(1120, y, 55, 4), Color("#8aa9b4"))
	canvas.draw_rect(Rect2(884, 410, 366, 9), Color("#4b636a"))
	for x in range(895, 1230, 38):
		canvas.draw_rect(Rect2(x, 428, 24, 4), Color("#79aeb2"))
