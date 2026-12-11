extends RefCounted

# Trap types, default patrol and the width of the first gap.
const PROFILES := {
	"02-1": [&"pressure", &"spikes", &"torpedo_drone", 208],
	"02-1A": [&"ceiling_pressure", &"pressure", &"deep_diver", 250],
	"02-2": [&"pressure", &"ceiling_pressure", &"deep_diver", 190],
	"02-3": [&"arc", &"ceiling_steam", &"torpedo_drone", 232],
	"02-3A": [&"steam", &"pressure", &"deep_diver", 218],
	"03-1": [&"spikes", &"ceiling_flame", &"rail_gunner", 252],
	"03-1A": [&"ceiling_steam", &"arc", &"scatter_pirate", 218],
	"03-2": [&"arc", &"spikes", &"prism_sentry", 190],
	"03-3": [&"steam", &"arc", &"shield_guard", 215],
	"03-3A": [&"spikes", &"ceiling_steam", &"relay_pod", 238],
	"04-1": [&"arc", &"steam", &"prism_sentry", 192],
	"04-1A": [&"ceiling_steam", &"spikes", &"relay_pod", 176],
	"04-2": [&"arc", &"surge", &"rail_gunner", 215],
	"04-2A": [&"surge", &"ceiling_steam", &"prism_sentry", 208],
	"04-4": [&"spikes", &"arc", &"prism_sentry", 190],
	"05-1": [&"steam", &"spikes", &"frost_guard", 198],
	"05-1A": [&"ceiling_steam", &"steam", &"frost_guard", 233],
	"05-2": [&"spikes", &"steam", &"rail_gunner", 209],
	"05-3": [&"steam", &"ceiling_steam", &"frost_guard", 188],
	"05-3A": [&"ceiling_steam", &"arc", &"repair_crawler", 177],
	"06-1": [&"ceiling_steam", &"arc", &"rift_lancer", 190],
	"06-2": [&"arc", &"spikes", &"shield_guard", 229],
	"06-3A": [&"ceiling_steam", &"steam", &"rail_gunner", 218],
	"06-5": [&"spikes", &"ceiling_steam", &"rift_lancer", 211],
	"E-00": [&"arc", &"surge", &"rail_gunner", 207],
}

const TAIL_PATROLS := {
	"03-2": [[&"rail_gunner", 3090, 20, 16], [&"boarding_raider", 4090, 18, 16], [&"prism_sentry", 5058, 24, 18]],
	"03-3": [[&"scatter_pirate", 2820, 22, 16], [&"rail_gunner", 3810, 20, 16], [&"shield_guard", 4716, 24, 18]],
	"03-3A": [[&"boarding_raider", 3450, 20, 16], [&"repair_crawler", 4525, 22, 18], [&"relay_pod", 5616, 24, 18]],
	"04-1": [[&"relay_pod", 2940, 20, 16], [&"rail_gunner", 3940, 22, 16], [&"prism_sentry", 4914, 24, 18]],
	"04-2": [[&"guard", 3620, 20, 16], [&"shield_guard", 4780, 22, 16], [&"rail_gunner", 5994, 24, 18]],
	"04-4": [[&"shield_guard", 3580, 20, 16], [&"boarding_raider", 4700, 22, 16], [&"prism_sentry", 5886, 24, 18]],
	"05-1": [[&"boarding_raider", 3300, 18, 16], [&"guard", 4110, 20, 16], [&"frost_guard", 5130, 24, 18]],
	"05-1A": [[&"repair_crawler", 3840, 18, 16], [&"boarding_raider", 4890, 22, 16], [&"frost_guard", 6150, 24, 18]],
}

const BANK_PATROLS := {
	"02": [&"guard", &"torpedo_drone"],
	"03": [&"boarding_raider", &"rail_gunner"],
	"04": [&"repair_crawler", &"shield_guard"],
	"05": [&"boarding_raider", &"frost_guard"],
	"06": [&"shield_guard", &"rail_gunner"],
	"E-": [&"guard", &"relay_pod"],
}

const SALVAGE_DEFEAT_IDS := {
	"0/boarding_raider/1710.0": "0/boarding_raider/3030.0",
	"0/scatter_pirate/1813.0": "0/scatter_pirate/3133.0",
	"0/scatter_pirate/2065.0": "0/scatter_pirate/3385.0",
	"0/relay_pod/2240.0": "0/relay_pod/3560.0",
	"0/diver_drone/2480.0": "0/diver_drone/3800.0",
	"0/rail_gunner/2745.0": "0/rail_gunner/4065.0",
	"0/boarding_raider/2930.0": "0/boarding_raider/4250.0",
	"4/repair_crawler/2290.0": "4/repair_crawler/3610.0",
	"4/boarding_raider/2375.0": "4/boarding_raider/3695.0",
	"crossfire/1762.0/571.0": "crossfire/2920.0/571.0",
	"crossfire/2669.0/514.0": "crossfire/3989.0/514.0",
	"crossfire/2861.0/571.0": "crossfire/4181.0/571.0",
}

static func build(id: String, entry: float, right: float, floor_y: float) -> Dictionary:
	var profile: Array = PROFILES[id]
	var distance := right - entry
	var first := Vector2(roundf(entry + distance * .32), 0)
	first.y = first.x + float(profile[3])
	var second := Vector2(roundf(entry + distance * .64), 0)
	second.y = second.x + 384.0 - float(profile[3])
	var decks := [
		Vector3(first.x - 120, first.x - 27, floor_y - 51),
		Vector3(first.y - 24, first.y + 78, floor_y - 62),
		Vector3(second.x - 138, second.x - 31, floor_y - 93),
		Vector3(second.y + 25, second.y + 134, floor_y - 48),
	]
	if id == "03-3A":
		var first_center := (first.x + first.y) * .5
		var second_center := (second.x + second.y) * .5
		decks.append(Vector3(first_center - 64, first_center + 64, floor_y - 160))
		decks.append(Vector3(second_center - 49, second_center + 49, floor_y - 135))
	elif id == "06-2":
		var center := (second.x + second.y) * .5
		decks[2] = Vector3(second.x - 120, second.x - 24, floor_y - 69)
		decks[3] = Vector3(second.y + 54, second.y + 162, floor_y - 57)
		decks.append(Vector3(center - 46, center + 46, floor_y - 43))
	var far_trap := second.y + 300.0 if id == "06-2" else roundf(entry + distance * .86)
	var traps := [
		_trap(profile[0], roundf(entry + distance * .20), floor_y, .58),
		_trap(profile[1], roundf(entry + distance * .52), floor_y, 2.26),
		_trap(profile[0], far_trap, floor_y, 3.40),
	]
	var encounter: Array = TAIL_PATROLS.get(id, []).duplicate(true)
	if encounter.is_empty():
		var types: Array = BANK_PATROLS[id.left(2)]
		var mid := roundf(lerpf(first.y, second.x, .54))
		var middle_trap: float = traps[1][0].get_center().x
		if absf(mid - middle_trap) < 96.0:
			mid = middle_trap + 100.0
		encounter = [[types[0], roundf(entry + distance * .12), 18, 16],
			[types[1], mid, 20, 16], [profile[2], roundf(entry + distance * .80), 24, 18]]
	var heaters := [roundf(entry + distance * .10), roundf(entry + distance * .73)] if id.begins_with("05-") else []
	return {"entry": Vector2(entry, floor_y), "gaps": [first, second],
		"ledges": decks, "hazards": traps, "encounter": encounter, "heaters": heaters}


static func _trap(kind: StringName, x: float, floor_y: float, offset: float) -> Array:
	match kind:
		&"pressure", &"steam":
			return [Rect2(x - 25, floor_y - 220, 50, 220), kind, offset]
		&"ceiling_pressure", &"ceiling_steam", &"ceiling_flame":
			return [Rect2(x - 26, floor_y - 350, 52, 296), kind, offset]
		&"spikes":
			return [Rect2(x - 35, floor_y - 34, 70, 34), kind, offset]
	return [Rect2(x - 42, floor_y - 62, 84, 54), kind, offset]
