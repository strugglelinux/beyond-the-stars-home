extends CanvasLayer

const Route = preload("res://journey_route.gd")
const Progress = preload("res://journey_progress.gd")
const PROLOGUE := "res://prologue.tscn"
const DOCK := "res://dock.tscn"
const DOCK_NAMES := [
	"TEST_DOCK_A", "TEST_DOCK_B", "TEST_DOCK_GATE", "TEST_DOCK_FREIGHT",
	"TEST_DOCK_COOLING", "TEST_DOCK_SECURITY", "TEST_DOCK_DRILL", "TEST_DOCK_BOARD",
]
const DOCK_CHECKPOINTS := [0, 1, 1, 2, 3, 4, 5, 6]
enum Entry { PROLOGUE, DOCK, LANDING, JOURNEY, BOSS_DOCK, BOSS_JOURNEY }

var active := false
var start_at_landing := false
var dock_record: Dictionary = {}
var overlay := ColorRect.new()
var groups := ItemList.new()
var areas := ItemList.new()
var targets: Array[Vector2i] = []
var badge := Button.new()
var end_test := Button.new()
var group_index := 0
var boss_group := 1 + Route.CHAPTERS.size()
var menu_title: Label
var boss_target := Vector2i(-1, 0)


func _ready() -> void:
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_menu()
	_refresh_groups()


func _input(event: InputEvent) -> void:
	if not (OS.has_feature("editor") or OS.has_feature("debug")):
		return
	if not event is InputEventKey or not event.is_pressed() or event.is_echo():
		return
	if overlay.visible and event.keycode in [KEY_ESCAPE, KEY_F9]:
		get_viewport().set_input_as_handled()
		_close()
	elif event.keycode == KEY_F9 and not get_tree().paused:
		get_viewport().set_input_as_handled()
		_open()


func _open() -> void:
	if get_tree().paused:
		return
	menu_title.text = "TEST_TITLE"
	get_tree().paused = true
	end_test.disabled = not active
	overlay.show()
	areas.grab_focus()


func _close() -> void:
	overlay.hide()
	get_tree().paused = false


func _refresh_groups() -> void:
	groups.clear()
	groups.add_item(tr("TEST_INTRO_DOCK"))
	for chapter: Array in Route.CHAPTERS:
		groups.add_item(tr(chapter[0]))
	groups.add_item(tr("TEST_BOSS_GROUP"))
	group_index = mini(group_index, groups.item_count - 1)
	groups.select(group_index)
	_select_group(group_index)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_refresh_groups()


func _select_group(index: int) -> void:
	group_index = index
	areas.clear()
	targets.clear()
	if index == 0:
		_add_area("PRO_TITLE", Entry.PROLOGUE)
		for stage in DOCK_NAMES.size():
			_add_area(DOCK_NAMES[stage], Entry.DOCK, stage)
		_add_area("FOUNDRY_LEVEL", Entry.LANDING)
	elif index == boss_group:
		_add_area("TEST_DOCK_DRILL", Entry.BOSS_DOCK, 6)
		for room in Route.ROOMS.size():
			var region: Dictionary = Route.ROOMS[room]
			if Route.MACHINES.has(region["id"]):
				_add_area(region["name"], Entry.BOSS_JOURNEY, room)
	else:
		for room in Route.ROOMS.size():
			var region: Dictionary = Route.ROOMS[room]
			if region["chapter"] == index - 1:
				_add_area(region["name"], Entry.JOURNEY, room)
	areas.select(0)


func _add_area(label: String, entry: Entry, index := 0) -> void:
	areas.add_item(tr(label))
	targets.append(Vector2i(int(entry), index))


func _launch_selected() -> void:
	var selection := areas.get_selected_items()
	if not selection.is_empty():
		_launch(targets[selection[0]])


func _launch(target: Vector2i) -> void:
	active = true
	boss_target = target if target.x in [Entry.BOSS_DOCK, Entry.BOSS_JOURNEY] else Vector2i(-1, 0)
	start_at_landing = false
	dock_record.clear()
	Progress.test_record = ConfigFile.new()
	badge.show()
	_close()
	match target.x:
		Entry.PROLOGUE:
			get_tree().change_scene_to_file(PROLOGUE)
		Entry.DOCK, Entry.LANDING, Entry.BOSS_DOCK:
			var stage := 7 if target.x == Entry.LANDING else target.y
			dock_record = _dock_setup(stage)
			start_at_landing = target.x == Entry.LANDING
			get_tree().change_scene_to_file(DOCK)
		Entry.JOURNEY, Entry.BOSS_JOURNEY:
			dock_record = _dock_setup(7)
			Progress.store(target.y, 2, 3)
			get_tree().change_scene_to_file(Progress.SCENE)


func complete_boss_practice() -> bool:
	if boss_target.x < 0:
		return false
	groups.select(boss_group)
	_select_group(boss_group)
	areas.select(targets.find(boss_target))
	areas.ensure_current_is_visible()
	_open()
	menu_title.text = "TEST_BOSS_COMPLETE"
	return true


func _dock_setup(stage: int) -> Dictionary:
	var weapon := 0 if stage == 0 else (1 if stage < 4 else (2 if stage < 6 else 3))
	return {"checkpoint": DOCK_CHECKPOINTS[stage], "stage": stage,
		"weapon": weapon, "scrap": 3 if stage == 4 else 0}


func _return_to_save() -> void:
	clear_test()
	_close()
	get_tree().change_scene_to_file(Progress.SCENE if Progress.checkpoint() >= 0 else DOCK)


func clear_test() -> void:
	active = false
	boss_target = Vector2i(-1, 0)
	start_at_landing = false
	dock_record.clear()
	Progress.test_record = null
	badge.hide()


func _build_menu() -> void:
	badge.text = "TEST_BADGE"
	badge.position = Vector2(1056, 194)
	badge.size = Vector2(199, 31)
	badge.add_theme_color_override("font_color", Color("#ffc389"))
	badge.focus_mode = Control.FOCUS_NONE
	badge.pressed.connect(_open)
	add_child(badge)
	badge.hide()

	overlay.color = Color(0.025, 0.045, 0.065, .78)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	overlay.hide()
	var panel := Panel.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -475
	panel.offset_right = 475
	panel.offset_top = -281
	panel.offset_bottom = 281
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#15212b")
	style.border_color = Color("#526975")
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", style)
	overlay.add_child(panel)

	menu_title = _label(panel, "TEST_TITLE", Vector2(23, 15), 27, Color("#edf4f6"))
	_label(panel, "TEST_CHAPTERS", Vector2(24, 70), 16, Color("#9ce7d9"))
	_label(panel, "TEST_AREAS", Vector2(406, 70), 16, Color("#9ce7d9"))
	for list in [groups, areas]:
		list.add_theme_font_size_override("font_size", 18)
		list.add_theme_constant_override("v_separation", 11)
		panel.add_child(list)
	groups.position = Vector2(23, 98)
	groups.size = Vector2(363, 350)
	areas.position = Vector2(405, 98)
	areas.size = Vector2(521, 350)
	groups.item_selected.connect(_select_group)
	areas.item_activated.connect(func(index: int) -> void: _launch(targets[index]))

	_label(panel, "TEST_NOTICE", Vector2(24, 465), 16, Color("#b6c7ce"))
	_button(panel, end_test, "TEST_RETURN", Vector2(23, 507), 249, _return_to_save)
	_button(panel, Button.new(), "AUDIO_CLOSE", Vector2(592, 507), 135, _close)
	_button(panel, Button.new(), "TEST_LAUNCH", Vector2(739, 507), 187, _launch_selected)


func _label(parent: Node, key: String, at: Vector2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = key
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Node, button: Button, key: String, at: Vector2, width: int, callback: Callable) -> void:
	button.text = key
	button.position = at
	button.size = Vector2(width, 34)
	button.pressed.connect(callback)
	parent.add_child(button)
