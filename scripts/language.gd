extends RefCounted
## UI language: Japanese (the source text in the scripts and scenes) or English (translations/en.po).
## The first launch follows the OS language; the choice made on the title screen is saved and wins from then on.

const CONFIG_PATH := "user://settings.cfg"
const JAPANESE := "ja"
const ENGLISH := "en"


## Japanese for a Japanese OS, English for every other language.
static func for_os_language(os_language: String) -> String:
	return JAPANESE if os_language == JAPANESE else ENGLISH


## The saved language, or the one that matches the OS when nothing valid is saved.
static func load_saved(path := CONFIG_PATH) -> String:
	var config := ConfigFile.new()
	config.load(path)
	var saved := str(config.get_value("general", "language", ""))
	return saved if saved in [JAPANESE, ENGLISH] else for_os_language(OS.get_locale_language())


## An empty `path` saves nothing (automated runs).
static func save(language: String, path := CONFIG_PATH) -> void:
	if path.is_empty():
		return
	var config := ConfigFile.new()
	config.load(path)
	config.set_value("general", "language", language)
	config.save(path)


## Switches every translated text at once (nodes get NOTIFICATION_TRANSLATION_CHANGED).
static func apply(language: String) -> void:
	TranslationServer.set_locale(language)


static func current() -> String:
	return JAPANESE if TranslationServer.get_locale().begins_with(JAPANESE) else ENGLISH


static func other(language: String) -> String:
	return ENGLISH if language == JAPANESE else JAPANESE
