extends RefCounted

const CRATE := preload("res://art/ENV_CRATE.png")
const SAFE := Color("#a0e9d2")
const FRAME := Color("#526c7d")
const DARK := Color("#20323f")


static func draw(level) -> void:
	var treads: Array = level.room.get("cargo_treads", [])
	if treads.is_empty():
		return
	var art: Node2D = level.hazards
	for index in treads.size():
		var tread: Vector3 = treads[index]
		var center := Vector2((tread.x + tread.y) * .5, tread.z)
		var half := (tread.y - tread.x) * .5
		if index % 2 == 0:
			var anchor := center - Vector2(0, 94)
			for side in [-1.0, 1.0]:
				art.draw_line(anchor + Vector2(side * 10, 0), center + Vector2(side * (half - 9), 0), FRAME, 2, true)
				art.draw_circle(anchor + Vector2(side * 10, 0), 4, DARK)
			art.draw_rect(Rect2(center + Vector2(-half + 8, 4), Vector2(half * 2 - 16, 23)), DARK)
			art.draw_texture_rect(CRATE, Rect2(center + Vector2(-21, 3), Vector2(42, 25)), false, Color("#82979d"))
			for slat in range(5):
				var x: float = lerpf(-half + 10, half - 10, slat / 4.0)
				art.draw_line(center + Vector2(x, 5), center + Vector2(x, 26), FRAME, 2, true)
			art.draw_line(center + Vector2(-half + 8, 27), center + Vector2(half - 8, 27), FRAME, 3, true)
		else:
			var anchor := center - Vector2(0, 89)
			art.draw_line(anchor, center, FRAME, 3, true)
			art.draw_rect(Rect2(anchor - Vector2(12, 6), Vector2(24, 12)), DARK)
			art.draw_line(anchor + Vector2(-8, 0), anchor + Vector2(8, 0), FRAME, 3, true)
			art.draw_rect(Rect2(center + Vector2(-half + 9, 7), Vector2(half * 2 - 18, 20)), DARK, false, 3)
			for side in [-1.0, 1.0]:
				art.draw_line(center + Vector2(side * (half - 8), -15), center + Vector2(side * (half - 8), 25), FRAME, 3, true)
				art.draw_line(center + Vector2(side * 8, 24), center + Vector2(side * (half - 14), 9), FRAME, 2, true)
			art.draw_rect(Rect2(center + Vector2(-12, 8), Vector2(24, 12)), Color("#5c848d"))
			art.draw_line(center + Vector2(-7, 11), center + Vector2(7, 11), SAFE.darkened(.35), 2, true)
		art.draw_line(Vector2(tread.x, tread.z - 1), Vector2(tread.y, tread.z - 1), SAFE, 3, true)
		for edge in [tread.x + 3, tread.y - 3]:
			art.draw_line(Vector2(edge, tread.z - 3), Vector2(edge, tread.z + 4), SAFE, 3, true)
		var next := Vector2(tread.x + 12, tread.z - 29)
		art.draw_polyline(PackedVector2Array([next + Vector2(-5, -4), next, next + Vector2(5, -4)]), SAFE, 2, true)
	var trench: Vector2 = level.floor_gaps[0]
	var y: float = level.FLOOR + 43
	art.draw_line(Vector2(trench.x + 12, y), Vector2(trench.y - 12, y), Color("#503c36"), 14, true)
	for x in range(ceili(trench.x + 20), floori(trench.y - 12), 56):
		art.draw_line(Vector2(x, y), Vector2(minf(x + 34, trench.y - 15), y), Color("#bb684a"), 4, true)
	for pulse in range(3):
		var phase: float = fposmod(level.clock * .24 + pulse / 3.0, 1.0)
		var x: float = lerpf(trench.x + 25, trench.y - 25, phase)
		art.draw_polyline(PackedVector2Array([Vector2(x - 12, y), Vector2(x - 4, y - 9),
			Vector2(x + 1, y - 4), Vector2(x + 8, y - 19), Vector2(x + 15, y)]), Color("#ff9c65"), 2, true)
