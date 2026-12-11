extends Node

const PATH := "user://preferences.cfg"
const DEFAULT_LOCALE := "en"
const LOCALES := ["en", "zh_CN"]
const NAMES := ["English", "简体中文"]

var preferences := ConfigFile.new()


func _ready() -> void:
	load_preferences()


func load_preferences() -> void:
	preferences.clear()
	preferences.load(PATH)
	var locale: String = str(preferences.get_value("interface", "language", DEFAULT_LOCALE))
	TranslationServer.set_locale(locale if locale in LOCALES else DEFAULT_LOCALE)


func select(index: int) -> void:
	if index < 0 or index >= LOCALES.size():
		return
	var locale: String = LOCALES[index]
	TranslationServer.set_locale(locale)
	preferences.set_value("interface", "language", locale)
	var error := preferences.save(PATH)
	if error != OK:
		push_warning("Could not save language preference: %s" % error_string(error))
