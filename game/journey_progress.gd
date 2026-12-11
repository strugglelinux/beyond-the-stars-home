extends RefCounted

const PATH := "user://journey.cfg"
const SCENE := "res://journey.tscn"
const TITLE_SCENE := "res://title_screen.tscn"
const Route = preload("res://journey_route.gd")
const LEGACY_ROOMS := ["01-2", "01-3", "02-1", "02-2", "02-4", "03-1", "03-4",
	"04-1", "04-3", "05-1", "05-4", "06-2", "06-3", "06-4", "E-01"]
const COMPLETED := "complete"

static var test_record: ConfigFile


static func _read() -> ConfigFile:
	if test_record != null:
		return test_record
	var record := ConfigFile.new()
	if record.load(PATH) != OK:
		record.clear()
	return record


static func checkpoint() -> int:
	var record := _read()
	var id: String = str(record.get_value("route", "room_id", ""))
	if id.is_empty():
		var legacy_index := int(record.get_value("route", "room", -1))
		if legacy_index < 0 or legacy_index > LEGACY_ROOMS.size():
			return -1
		id = COMPLETED if legacy_index == LEGACY_ROOMS.size() else LEGACY_ROOMS[legacy_index]
	if id == COMPLETED:
		return Route.ROOMS.size()
	for index in Route.ROOMS.size():
		if Route.ROOMS[index]["id"] == id:
			return index
	return -1


static func tool_level() -> int:
	return clampi(int(_read().get_value("route", "weapon", 1)), 1, 3)


static func scrap_count() -> int:
	return maxi(0, int(_read().get_value("route", "scrap", 0)))


static func equipped_module() -> int:
	return clampi(int(_read().get_value("route", "loadout", 0)), 0, Route.MODULE_ROOMS.size())


static func tuned_modules() -> int:
	return int(_read().get_value("route", "tuned_modules", 0)) & ((2 << Route.MODULE_ROOMS.size()) - 2)


static func post_boss_step() -> int:
	return int(_read().get_value("route", "post_boss_step", -1))


static func middle_checkpoint() -> Dictionary:
	var snapshot: Variant = _read().get_value("route", "middle_checkpoint", {})
	return snapshot if snapshot is Dictionary else {}


static func operations() -> Dictionary:
	var data: Variant = _read().get_value("route", "operations", {})
	return data.duplicate(true) if data is Dictionary else {}


static func begin(weapon: int, scrap: int) -> void:
	if checkpoint() < 0:
		store(0, weapon, scrap)


static func store(room: int, weapon: int, scrap: int, loadout := 0, defeated_at := -1, tuned := 0,
		middle := {}, operation_state := {}) -> void:
	if room < 0 or room > Route.ROOMS.size():
		return
	var record := test_record if test_record != null else ConfigFile.new()
	record.set_value("route", "room_id", COMPLETED if room == Route.ROOMS.size() else Route.ROOMS[room]["id"])
	record.set_value("route", "weapon", weapon)
	record.set_value("route", "scrap", scrap)
	record.set_value("route", "loadout", loadout)
	record.set_value("route", "tuned_modules", tuned)
	if defeated_at >= 0:
		record.set_value("route", "post_boss_step", defeated_at)
	elif record.has_section_key("route", "post_boss_step"):
		record.erase_section_key("route", "post_boss_step")
	if not middle.is_empty():
		record.set_value("route", "middle_checkpoint", middle.duplicate(true))
	elif record.has_section_key("route", "middle_checkpoint"):
		record.erase_section_key("route", "middle_checkpoint")
	if not operation_state.is_empty():
		record.set_value("route", "operations", operation_state.duplicate(true))
	elif record.has_section_key("route", "operations"):
		record.erase_section_key("route", "operations")
	if test_record != null:
		return
	var temporary := PATH + ".tmp"
	var error := record.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(temporary, PATH)
	if error != OK:
		push_warning("Could not save journey checkpoint: %s" % error_string(error))


static func clear() -> void:
	if test_record != null:
		test_record.clear()
	elif FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
