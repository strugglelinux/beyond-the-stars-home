extends Node

const PATH := "user://preferences.cfg"
const DEFAULT_LOCALE := "en"
const LOCALES := ["en", "zh_CN"]
const NAMES := ["English", "简体中文"]

var preferences := ConfigFile.new()
var _web_language


func _ready() -> void:
	if OS.has_feature("web") and Engine.has_singleton("JavaScriptBridge"):
		var bridge = Engine.get_singleton("JavaScriptBridge")
		_web_language = bridge.get_interface("goHomeLanguage")
	load_preferences()


func load_preferences() -> void:
	preferences.clear()
	preferences.load(PATH)
	var locale: String = str(preferences.get_value("interface", "language", DEFAULT_LOCALE))
	if _web_language:
		var page_locale := str(_web_language.selected)
		if page_locale in LOCALES and page_locale != locale:
			select(LOCALES.find(page_locale))
			return
	_apply_locale(locale if locale in LOCALES else DEFAULT_LOCALE)


func select(index: int) -> void:
	if index < 0 or index >= LOCALES.size():
		return
	var locale: String = LOCALES[index]
	_apply_locale(locale)
	preferences.set_value("interface", "language", locale)
	var error := preferences.save(PATH)
	if error != OK:
		push_warning("Could not save language preference: %s" % error_string(error))


func _apply_locale(locale: String) -> void:
	TranslationServer.set_locale(locale)
	if _web_language:
		_web_language.setLocale(locale)
