extends RefCounted

const TINTS := [Color("#617580"), Color("#4c8c95"), Color("#84748e"),
	Color("#648da5"), Color("#a19482"), Color("#9b7e6b"), Color("#648f88")]


static func draw(canvas: Node2D, chapter: int, entry: float, end: float, clock: float) -> void:
	if end - entry < 260:
		return
	var tint: Color = TINTS[clampi(chapter, 0, TINTS.size() - 1)]
	var frame := Color(tint, .32)
	var recess := Color("#14243180")
	# Recessed bays remain above the standing/shooting lane; none imply a usable tread.
	var count := clampi(floori((end - entry) / 720.0), 1, 5)
	for i in count:
		var x := lerpf(entry + 130, end - 130, (i + .5) / count)
		var lamp := Color(tint.lightened(.15), .30 + sin(clock * .7 + i) * .035)
		match chapter:
			1:
				# Port pressure vessel: round bulkhead, local gauges, short overhead rail.
				canvas.draw_circle(Vector2(x, 310), 69, recess)
				canvas.draw_arc(Vector2(x, 310), 69, 0, TAU, 36, frame, 7, true)
				canvas.draw_arc(Vector2(x, 310), 51, 0, TAU, 28, frame, 2, true)
				for side in [-1.0, 1.0]:
					canvas.draw_rect(Rect2(x + side * 89 - 8, 282, 16, 55), recess)
					canvas.draw_line(Vector2(x + side * 89, 290), Vector2(x + side * 89, 308), lamp, 3)
				canvas.draw_line(Vector2(x - 134, 211), Vector2(x + 134, 211), frame, 6)
				canvas.draw_line(Vector2(x, 218), Vector2(x, 236), frame, 3)
			2:
				# Wreck sorting bay: broken hull plates and separate recessed bins.
				canvas.draw_colored_polygon(PackedVector2Array([Vector2(x - 108, 230), Vector2(x + 31, 249),
					Vector2(x + 97, 347), Vector2(x - 60, 319)]), recess)
				canvas.draw_line(Vector2(x - 101, 236), Vector2(x + 29, 255), frame, 5)
				for bin in range(3):
					var bx := x - 109 + bin * 78
					canvas.draw_rect(Rect2(bx, 357, 59, 39), recess)
					canvas.draw_rect(Rect2(bx + 5, 363, 49, 24), frame, false, 2)
					canvas.draw_line(Vector2(bx + 20, 352), Vector2(bx + 37, 352), lamp, 2)
			3:
				# Archive wall: narrow server recesses, with no bridge-like long stripe.
				for rack in range(3):
					var rx := x - 109 + rack * 78
					canvas.draw_rect(Rect2(rx, 235, 58, 160), recess)
					canvas.draw_rect(Rect2(rx, 235, 58, 160), frame, false, 2)
					for slot in range(4):
						canvas.draw_rect(Rect2(rx + 10, 253 + slot * 32, 35, 16), Color(tint, .15))
					canvas.draw_circle(Vector2(rx + 45, 379), 2, lamp)
			4:
				# Warm corridor: amber alcoves, small radiator slats below the windows.
				canvas.draw_rect(Rect2(x - 115, 236, 230, 145), recess)
				for pane in range(3):
					canvas.draw_rect(Rect2(x - 101 + pane * 71, 249, 59, 87), Color("#cba57618"))
					canvas.draw_line(Vector2(x - 101 + pane * 71, 249), Vector2(x - 101 + pane * 71, 336), frame, 3)
				for slat in range(8):
					canvas.draw_line(Vector2(x - 90 + slat * 25, 350), Vector2(x - 90 + slat * 25, 370), frame, 3)
				canvas.draw_line(Vector2(x - 22, 225), Vector2(x + 22, 225), lamp, 3)
			5:
				# Maintenance bay: compact ducts and a dark service grille.
				canvas.draw_rect(Rect2(x - 75, 260, 150, 128), recess)
				for slat in range(6):
					canvas.draw_line(Vector2(x - 62, 276 + slat * 18), Vector2(x + 62, 276 + slat * 18), frame, 2)
				for side in [-1.0, 1.0]:
					var px: float = x + side * 102
					canvas.draw_polyline(PackedVector2Array([Vector2(px, 390), Vector2(px, 239),
						Vector2(x + side * 59, 239)]), frame, 7, true)
				canvas.draw_circle(Vector2(x + 103, 296), 6, lamp)
			_:
				# Final port: paired loading pylons and a distant closed berth.
				canvas.draw_rect(Rect2(x - 79, 253, 158, 141), recess)
				for side in [-1.0, 1.0]:
					var px: float = x + side * 104
					canvas.draw_rect(Rect2(px - 10, 219, 20, 179), recess)
					canvas.draw_line(Vector2(px, 228), Vector2(px, 266), lamp, 4)
				canvas.draw_line(Vector2(x, 265), Vector2(x, 387), frame, 3)
