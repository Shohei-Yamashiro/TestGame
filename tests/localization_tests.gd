extends SceneTree

# Checks the English translation (translations/en.po): every Japanese text in the scripts and scenes has an
# English entry and every entry is used, entries keep their placeholders, Japanese stays the source language,
# the OS language picks the first language, and the title and pause switches (language, BGM, sound) work.
# How English fits on the level-up cards and in the library is checked in unit_tests.gd.
# Usage: godot --headless --path <project> -s res://tests/localization_tests.gd
const Language := preload("res://scripts/language.gd")
const ScoreStore := preload("res://scripts/score_store.gd")
const SoundSettings := preload("res://scripts/sound_settings.gd")
const PO_PATH := "res://translations/en.po"
const SOURCE_DIRS: Array[String] = ["res://scripts", "res://scenes"]
# Shown as is in every language: the language button names each language in its own words.
const UNTRANSLATED: Array[String] = ["日本語"]
const TEST_CONFIG_PATH := "user://test_settings.cfg"

var _failures: Array[String] = []
var _checks := 0


func _process(_delta: float) -> bool:
	_check(ProjectSettings.get_setting("internationalization/locale/fallback") == Language.JAPANESE,
		"Japanese is the fallback, so a Japanese UI shows the source text")
	_check(PO_PATH in ProjectSettings.get_setting("internationalization/locale/translations", PackedStringArray()),
		"en.po is registered")
	var entries := _parse_po(FileAccess.get_file_as_string(PO_PATH))
	_check(entries.size() > 100, "en.po has entries (%d)" % entries.size())
	_test_entries(entries)
	_test_coverage(entries)
	_test_language_choice()
	_test_switching()
	_test_title_button()
	_test_sound_settings_are_saved()
	for failure in _failures:
		printerr("L10N FAIL: " + failure)
	print("L10N %s checks=%d failed=%d" % ["OK" if _failures.is_empty() else "FAIL", _checks, _failures.size()])
	quit(0 if _failures.is_empty() else 1)
	return false


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)


# msgid -> msgstr. Every string is on one line, as in en.po.
func _parse_po(text: String) -> Dictionary:
	var entries := {}
	var msgid := ""
	for raw in text.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("msgid "):
			msgid = _unquote(line.trim_prefix("msgid "))
			_check(not entries.has(msgid), "msgid is not repeated: %s" % msgid)
		elif line.begins_with("msgstr ") and not msgid.is_empty():
			entries[msgid] = _unquote(line.trim_prefix("msgstr "))
	return entries


func _unquote(quoted: String) -> String:
	return quoted.substr(1, quoted.length() - 2).c_unescape()


func _test_entries(entries: Dictionary) -> void:
	var japanese := _japanese_pattern()
	for msgid: String in entries:
		var msgstr: String = entries[msgid]
		_check(not msgstr.is_empty(), "translated: %s" % msgid)
		_check(japanese.search(msgstr) == null, "the English has no Japanese left: %s" % msgstr)
		_check(_placeholders(msgstr) == _placeholders(msgid), "same placeholders in the same order: %s -> %s" % [msgid, msgstr])


func _placeholders(text: String) -> Array[String]:
	var result: Array[String] = []
	for m in RegEx.create_from_string("%(?:\\.\\d)?[sdf]").search_all(text):
		result.append(m.get_string())
	return result


# Kana, kanji, and Japanese punctuation and full-width forms such as "（".
func _japanese_pattern() -> RegEx:
	return RegEx.create_from_string("[\\x{3000}-\\x{30FF}\\x{4E00}-\\x{9FFF}\\x{FF00}-\\x{FFEF}]")


func _test_coverage(entries: Dictionary) -> void:
	var literal := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	var japanese := _japanese_pattern()
	var used := {}
	var files: Array[String] = []
	for dir in SOURCE_DIRS:
		_collect(dir, files)
	_check(files.size() > 20, "scanned the scripts and scenes (%d files)" % files.size())
	for path in files:
		for line in FileAccess.get_file_as_string(path).split("\n"):
			# Comments may quote Japanese sounds; only code and scene properties reach the screen.
			if line.strip_edges().begins_with("#"):
				continue
			for m in literal.search_all(line):
				var text := m.get_string(1).c_unescape()
				if japanese.search(text) == null or text in UNTRANSLATED:
					continue
				used[text] = true
				_check(entries.has(text), "%s: \"%s\" has an English translation" % [path.get_file(), text])
	for msgid: String in entries:
		_check(used.has(msgid), "en.po entry is used in the scripts or scenes: %s" % msgid)


func _collect(dir: String, out: Array[String]) -> void:
	for sub in DirAccess.get_directories_at(dir):
		_collect(dir.path_join(sub), out)
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() in ["gd", "tscn"]:
			out.append(dir.path_join(file))


func _test_language_choice() -> void:
	_check(Language.for_os_language("ja") == Language.JAPANESE, "a Japanese OS starts in Japanese")
	for other in ["en", "fr", "zh", "ko", ""]:
		_check(Language.for_os_language(other) == Language.ENGLISH, "a '%s' OS starts in English" % other)
	var path := ProjectSettings.globalize_path(TEST_CONFIG_PATH)
	DirAccess.remove_absolute(path)
	var os_default := Language.for_os_language(OS.get_locale_language())
	_check(Language.load_saved(TEST_CONFIG_PATH) == os_default, "without a saved choice the OS language is used")
	Language.save(Language.ENGLISH, TEST_CONFIG_PATH)
	_check(Language.load_saved(TEST_CONFIG_PATH) == Language.ENGLISH, "saved English is restored")
	Language.save(Language.JAPANESE, TEST_CONFIG_PATH)
	_check(Language.load_saved(TEST_CONFIG_PATH) == Language.JAPANESE, "saved Japanese is restored")
	var config := ConfigFile.new()
	config.set_value("general", "language", "xx")
	config.save(TEST_CONFIG_PATH)
	_check(Language.load_saved(TEST_CONFIG_PATH) == os_default, "an unknown saved language falls back to the OS language")
	DirAccess.remove_absolute(path)
	_check(Language.CONFIG_PATH != ScoreStore.SAVE_PATH, "the language is kept apart from the scores, which are rewritten whole")


func _test_switching() -> void:
	Language.apply(Language.ENGLISH)
	_check(Language.current() == Language.ENGLISH, "English is active")
	_check(TranslationServer.translate("終了") == "Quit", "English shows the translation")
	_check(TranslationServer.translate("ブラスター") == "Blaster", "weapon names come from the balance table's Japanese")
	Language.apply(Language.JAPANESE)
	_check(Language.current() == Language.JAPANESE, "Japanese is active")
	_check(TranslationServer.translate("終了") == "終了", "Japanese shows the source text")


func _test_title_button() -> void:
	ScoreStore.persist = false
	SoundSettings.setup("")
	var title = (load("res://scenes/ui/title_menu.tscn") as PackedScene).instantiate()
	root.add_child(title)
	var pause = (load("res://scenes/ui/pause_menu.tscn") as PackedScene).instantiate()
	root.add_child(pause)
	var buttons = title.get_node("Root/Settings")
	var pause_buttons = pause.get_node("Root/Settings")
	var start: Button = title.get_node("Root/Start")
	Language.apply(Language.JAPANESE)
	_check(buttons.language_button.text == "Language：日本語", "the language button names the current language (%s)" % buttons.language_button.text)
	_check(buttons.bgm_button.text == "BGM：オン" and buttons.sfx_button.text == "効果音：オン", "sound starts on")
	buttons.language_button.pressed.emit()
	_check(Language.current() == Language.ENGLISH, "the button switches Japanese to English")
	_check(start.atr(start.text) == "Start", "the title buttons follow the switch")
	_check(buttons.language_button.text == "Language: English", "the language button follows the switch")
	_check(pause_buttons.bgm_button.text == "BGM: On", "the pause copy follows the switch")
	buttons.bgm_button.pressed.emit()
	_check(not SoundSettings.is_on(SoundSettings.BGM_BUS) and SoundSettings.is_on(SoundSettings.SFX_BUS), "BGM turns off on its own")
	_check(buttons.bgm_button.text == "BGM: Off" and pause_buttons.bgm_button.text == "BGM: Off", "both copies show BGM off")
	pause_buttons.sfx_button.pressed.emit()
	_check(not SoundSettings.is_on(SoundSettings.SFX_BUS), "the pause screen turns sound effects off")
	_check(buttons.sfx_button.text == "Sound: Off", "the title copy shows sound effects off")
	buttons.bgm_button.pressed.emit()
	pause_buttons.sfx_button.pressed.emit()
	_check(SoundSettings.is_on(SoundSettings.BGM_BUS) and SoundSettings.is_on(SoundSettings.SFX_BUS), "both turn back on")
	pause_buttons.language_button.pressed.emit()
	_check(Language.current() == Language.JAPANESE, "the pause screen switches back to Japanese")
	_check(start.atr(start.text) == "スタート", "the title buttons follow the switch back")
	title.free()
	pause.free()


func _test_sound_settings_are_saved() -> void:
	var path := ProjectSettings.globalize_path(TEST_CONFIG_PATH)
	DirAccess.remove_absolute(path)
	SoundSettings.setup(TEST_CONFIG_PATH)
	_check(SoundSettings.is_on(SoundSettings.BGM_BUS) and SoundSettings.is_on(SoundSettings.SFX_BUS), "sound is on by default")
	SoundSettings.toggle(SoundSettings.SFX_BUS, TEST_CONFIG_PATH)
	Language.save(Language.ENGLISH, TEST_CONFIG_PATH)
	SoundSettings.setup(TEST_CONFIG_PATH)
	_check(SoundSettings.is_on(SoundSettings.BGM_BUS) and not SoundSettings.is_on(SoundSettings.SFX_BUS),
		"a saved sound-effects switch is restored, next to the language")
	SoundSettings.toggle(SoundSettings.SFX_BUS, TEST_CONFIG_PATH)
	DirAccess.remove_absolute(path)
	var audio = load("res://scripts/audio.gd").new()
	root.add_child(audio)
	_check(audio.get_node("Music").bus == SoundSettings.BGM_BUS and audio.get_node("Sfx").bus == SoundSettings.SFX_BUS,
		"music and sound effects play through their own buses")
	audio.free()
