extends RefCounted

const BACKDROPS := [
	preload("res://art/scenery/dock.png"),
	preload("res://art/scenery/sea.png"),
	preload("res://art/scenery/ring.png"),
	preload("res://art/scenery/mirror.png"),
	preload("res://art/scenery/evernight.png"),
	preload("res://art/scenery/corona.png"),
	preload("res://art/scenery/quarantine-coast.png"),
]
const AIR_TINT := [
	Color("#e6a67c"), Color("#8be3df"), Color("#a4a9c9"),
	Color("#9fdeed"), Color("#d3ecff"), Color("#eeb588"), Color("#c3e6db"),
]
const HANGAR := preload("res://art/scenery/wreck-hangar.png")
const CELLS := preload("res://art/scenery/transfer-cells.png")
const HOTEL := preload("res://art/scenery/hotel-lobby.png")
const VAULT := preload("res://art/scenery/server-vault.png")
const UPLINK := preload("res://art/scenery/earth-uplink.png")
const FROZEN := preload("res://art/scenery/frozen-bulkhead.png")
const ARRAY := preload("res://art/scenery/array-substation.png")
const LANDMARKS := {
	"03-1": [[HANGAR, 1010, 1210], [HANGAR, 2360, 1270]],
	"03-1A": [[HANGAR, 959, 1120], [HANGAR, 2265, 1300]],
	"03-2": [[HANGAR, 625, 1310], [HANGAR, 1860, 1290], [HANGAR, 2820, 830]],
	"03-3": [[CELLS, 651, 1255], [CELLS, 1880, 1350]],
	"03-3A": [[CELLS, 650, 1115], [HANGAR, 1790, 1260], [CELLS, 2690, 1200]],
	"04-1": [[HOTEL, 597, 1270], [HOTEL, 1885, 1430]],
	"04-2": [[VAULT, 735, 1430], [VAULT, 2095, 1340]],
	"04-2A": [[VAULT, 681, 1300], [VAULT, 1930, 1230], [VAULT, 2850, 820]],
	"04-4": [[UPLINK, 692, 1290], [UPLINK, 2055, 1470]],
	"05-1": [[FROZEN, 620, 1330], [FROZEN, 1960, 1400]],
	"05-1A": [[FROZEN, 620, 1250], [ARRAY, 1885, 1325], [FROZEN, 2790, 950]],
	"05-2": [[FROZEN, 622, 1260], [FROZEN, 2230, 1340]],
	"05-3": [[FROZEN, 620, 1220], [HANGAR, 2050, 1620]],
	"06-1": [[ARRAY, 695, 1320], [ARRAY, 2090, 1390]],
	"06-2": [[UPLINK, 650, 1220], [UPLINK, 2120, 1490]],
	"06-3A": [[ARRAY, 672, 1320], [ARRAY, 1970, 1230], [ARRAY, 3010, 1010]],
	"06-5": [[HANGAR, 580, 1210], [ARRAY, 1530, 1260], [HANGAR, 2680, 1360]],
}


static func add_landmarks(parent: Node2D, id: String, floor_y: float) -> void:
	for placement: Array in LANDMARKS.get(id, []):
		var sprite := Sprite2D.new()
		sprite.texture = placement[0]
		sprite.scale = Vector2.ONE * (float(placement[2]) / sprite.texture.get_width())
		sprite.position = Vector2(placement[1], floor_y - sprite.texture.get_height() * sprite.scale.y * .5)
		sprite.modulate = Color(.84, .89, .96, .76)
		if id.begins_with("03-") and sprite.texture == HANGAR:
			sprite.modulate.a = .60
		parent.add_child(sprite)


static func draw_view(target: Node2D, chapter: int, camera: Camera2D, bounds: Vector2, elapsed: float) -> void:
	var center := camera.get_screen_center_position()
	var size := camera.get_viewport_rect().size / camera.zoom
	var view := Rect2(center - size * .5, size).grow(8)
	var texture: Texture2D = BACKDROPS[chapter]
	var tile_size := texture.get_size() * (720.0 / texture.get_height())
	var backlight := Color("#a1afbf") if chapter in [0, 2] else Color("#b4c3d3")
	target.draw_rect(view, Color("#101a28"))
	var first := floori(maxf(bounds.x, view.position.x) / tile_size.x)
	var last := floori(minf(bounds.y, view.end.x) / tile_size.x)
	# The camera only culls fixed world tiles; it never places or crops a landmark.
	for tile in range(first, last + 1):
		if posmod(tile, 2) == 1:
			target.draw_set_transform(Vector2((tile + 1) * tile_size.x, 0), 0, Vector2(-1, 1))
			target.draw_texture_rect(texture, Rect2(Vector2.ZERO, tile_size), false, backlight)
			target.draw_set_transform(Vector2.ZERO)
		else:
			target.draw_texture_rect(texture, Rect2(Vector2(tile * tile_size.x, 0), tile_size), false, backlight)
	var top := Color("#0c152414")
	var bottom := Color("#0c15246c")
	target.draw_polygon(PackedVector2Array([Vector2(view.position.x, 0), Vector2(view.end.x, 0),
		Vector2(view.end.x, 720), Vector2(view.position.x, 720)]), PackedColorArray([top, top, bottom, bottom]))
	_draw_air(target, chapter, view, elapsed)


static func _draw_air(target: Node2D, chapter: int, view: Rect2, elapsed: float) -> void:
	var count := 34 if chapter in [1, 4] else 21
	var drift := Vector2(9, -6)
	if chapter == 1:
		drift = Vector2(-5, -24)
	elif chapter == 4:
		drift = Vector2(118, 25)
	elif chapter == 2:
		drift = Vector2(-25, 3)
	var color: Color = AIR_TINT[chapter]
	for cell in range(floori(view.position.x / 1280.0), floori(view.end.x / 1280.0) + 1):
		for i in range(count):
			var seed := cell * 37 + i
			var variation := .60 + posmod(seed, 7) * .13
			var x := cell * 1280.0 + fposmod(seed * 119.23 + elapsed * drift.x * variation, 1280.0)
			var y := 177.0 + fposmod(seed * 49.7 + elapsed * drift.y * variation, 403.0)
			var point := Vector2(x, y)
			if not view.grow(9).has_point(point):
				continue
			var air := Color(color, .17 + posmod(seed, 4) * .09)
			if chapter == 1:
				target.draw_arc(point, 1.6 + posmod(seed, 3) * .9, 0, TAU, 10, air, 1.0, true)
			elif chapter == 4:
				target.draw_line(point, point + Vector2(5 + posmod(seed, 5), 2), air, 1.6, true)
			else:
				target.draw_circle(point, .8 + posmod(seed, 3) * .4, air, true)
