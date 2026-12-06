extends BoxContainer
## The language, BGM and sound-effect switches, shared by the title and pause screens.
## Each button names its setting and the current state; pressing it flips the state.

const Language := preload("res://scripts/language.gd")
const SoundSettings := preload("res://scripts/sound_settings.gd")
const ScoreStore := preload("res://scripts/score_store.gd")
const GROUP := "settings_buttons"
# Each language is named in its own words, so it reads the same whichever language is showing.
const LANGUAGE_NAMES := {"ja": "日本語", "en": "English"}

@export var button_size := Vector2(200, 36)
@export var font_size := 16

var language_button: Button
var bgm_button: Button
var sfx_button: Button


func _ready() -> void:
	add_to_group(GROUP)
	add_theme_constant_override("separation", 8)
	language_button = _add_button(_toggle_language)
	bgm_button = _add_button(_toggle_sound.bind(SoundSettings.BGM_BUS))
	sfx_button = _add_button(_toggle_sound.bind(SoundSettings.SFX_BUS))
	refresh()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and language_button != null:
		refresh()


func refresh() -> void:
	language_button.text = tr("Language：%s") % LANGUAGE_NAMES[Language.current()]
	bgm_button.text = tr("BGM：%s") % _state(SoundSettings.BGM_BUS)
	sfx_button.text = tr("効果音：%s") % _state(SoundSettings.SFX_BUS)


func _state(bus: String) -> String:
	return tr("オン") if SoundSettings.is_on(bus) else tr("オフ")


func _add_button(action: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = button_size
	button.focus_mode = Control.FOCUS_NONE
	# The text is translated here, so the engine must not translate it a second time.
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.add_theme_font_size_override("font_size", font_size)
	button.pressed.connect(action)
	add_child(button)
	return button


# Nothing is saved while automated runs keep the player's files untouched.
func _save_path(path: String) -> String:
	return path if ScoreStore.persist else ""


func _toggle_language() -> void:
	var language := Language.other(Language.current())
	Language.apply(language)
	Language.save(language, _save_path(Language.CONFIG_PATH))


func _toggle_sound(bus: String) -> void:
	SoundSettings.toggle(bus, _save_path(SoundSettings.CONFIG_PATH))
	# The other screen's copy shows the same switches.
	get_tree().call_group(GROUP, "refresh")
