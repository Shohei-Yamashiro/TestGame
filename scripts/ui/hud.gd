extends CanvasLayer

const Balance := preload("res://scripts/balance.gd")
const UiText := preload("res://scripts/ui/ui_text.gd")
const StatusPanel := preload("res://scripts/ui/status_panel.gd")

const TEXT_COLOR := Color(0.96, 0.97, 0.98)

@onready var _status: StatusPanel = $Root/Status
@onready var _time_label: Label = $Root/TimeLabel
@onready var _score_label: Label = $Root/ScoreLabel
@onready var _kills_label: Label = $Root/KillsLabel
@onready var _weapon_icons: Array[Node] = $Root/WeaponIcons.get_children()
@onready var _passive_icons: Array[Node] = $Root/PassiveIcons.get_children()


# Layout trial (T-20261206-003): "band" keeps one full-width strip, "panels" uses three separate plates.
# Opaque: the field is drawn in HDR, so bright shapes shine through any partial transparency.
const PANEL_BG := Color(0.02, 0.03, 0.06, 1.0)
const PANEL_BORDER := Color(0.35, 0.95, 1.0, 0.45)

var _panels: Array[Control] = []


func apply_layout(layout: String) -> void:
	for panel in _panels:
		panel.queue_free()
	_panels.clear()
	var root: Control = $Root
	var shade: ColorRect = $Root/Shade
	var rule: ColorRect = $Root/Rule
	match layout:
		"band":
			shade.visible = true
			rule.visible = true
			shade.color = PANEL_BG
			_place(shade, 0, 0, 1280, 88)
			_place(rule, 0, 88, 1280, 1)
			_fade(root, 89, 18)
			_place($Root/Status, 22, 14, 202, 68)
			_place($Root/WeaponIcons, 244, 24, 0, 0)
			_place($Root/Divider, 411, 24, 1, 46)
			_place($Root/PassiveIcons, 424, 24, 0, 0)
			_place($Root/TimeCaption, 570, 10, 140, 22)
			_place($Root/TimeLabel, 570, 30, 140, 46)
			_number_block($Root/ScoreCaption, $Root/ScoreLabel, 780, 1010)
			_number_block($Root/KillsCaption, $Root/KillsLabel, 1070, 1258)
		"band_smoke":
			apply_layout("band")
			shade.color = Color(PANEL_BG, 0.72)
			for panel in _panels:
				panel.queue_free()
			_panels.clear()
			_smoke(root, 14, 10, 572, 68)
			_smoke(root, 588, 10, 104, 68)
			_smoke(root, 880, 10, 140, 68)
			_smoke(root, 1130, 10, 136, 68)
			root.move_child(shade, 0)
		"panels":
			shade.visible = false
			rule.visible = false
			_panel(root, 10, 8, 372, 128)
			_panel(root, 565, 8, 150, 78)
			_panel(root, 1018, 8, 252, 78)
			_place($Root/Status, 26, 14, 202, 68)
			_place($Root/WeaponIcons, 26, 82, 0, 0)
			_place($Root/Divider, 191, 84, 1, 40)
			_place($Root/PassiveIcons, 204, 82, 0, 0)
			_place($Root/TimeCaption, 565, 12, 150, 22)
			_place($Root/TimeLabel, 565, 32, 150, 46)
			_row($Root/ScoreCaption, $Root/ScoreLabel, 1034, 1254, 14)
			_row($Root/KillsCaption, $Root/KillsLabel, 1034, 1254, 48)


func _place(node: Control, x: float, y: float, w: float, h: float) -> void:
	node.position = Vector2(x, y)
	node.size = Vector2(w, h)


# Caption above, number below, both right-aligned to `right`.
func _number_block(caption: Label, number: Label, left: float, right: float) -> void:
	_place(caption, left, 10, right - left, 22)
	_place(number, left, 30, right - left, 46)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


# Caption on the left, number right-aligned on the same line.
func _row(caption: Label, number: Label, left: float, right: float, top: float) -> void:
	_place(caption, left, top + 9, 100, 22)
	_place(number, left, top - 4, right - left, 40)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _panel(root: Control, x: float, y: float, w: float, h: float) -> void:
	var panel := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(panel, x, y, w, h)
	root.add_child(panel)
	root.move_child(panel, 0)
	_panels.append(panel)


# A dark patch with blurred edges and no outline, a step darker than the band behind the text.
func _smoke(root: Control, x: float, y: float, w: float, h: float) -> void:
	var panel := Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(PANEL_BG, 0.92)
	style.set_corner_radius_all(18)
	style.shadow_color = Color(PANEL_BG, 0.75)
	style.shadow_size = 14
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(panel, x, y, w, h)
	root.add_child(panel)
	root.move_child(panel, 0)
	_panels.append(panel)


# A soft fade under the band, so the field does not end in a hard edge.
func _fade(root: Control, y: float, h: float) -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(PANEL_BG, 0.6))
	gradient.set_color(1, Color(PANEL_BG, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0, 1)
	var rect := TextureRect.new()
	rect.texture = texture
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(rect, 0, y, 1280, h)
	root.add_child(rect)
	root.move_child(rect, 0)
	_panels.append(rect)


func refresh(game) -> void:
	var xp_ratio := float(game.xp) / float(maxi(1, game.xp_to_next))
	_status.set_values(game.level, xp_ratio, int(game.player.hp), int(game.player.max_hp), game.elapsed)
	var remaining: float = game._remaining()
	_time_label.text = UiText.format_time(ceilf(remaining))
	if remaining <= Balance.LAST_SPURT and game.phase != game.Phase.GAME_OVER:
		var pulse := 0.75 + 0.25 * sin(game.elapsed * 8.0)
		_time_label.add_theme_color_override("font_color", Color(1.0, 0.35 * pulse + 0.1, 0.35 * pulse + 0.1))
	else:
		_time_label.add_theme_color_override("font_color", TEXT_COLOR)
	_score_label.text = "%d" % game.score
	_kills_label.text = "%d" % game.kills
	var weapon_ids: Array = game.weapons.keys()
	for i in _weapon_icons.size():
		if i < weapon_ids.size():
			_weapon_icons[i].configure(weapon_ids[i], true, game.weapons[weapon_ids[i]].level)
		else:
			_weapon_icons[i].configure("", true, 0)
	var passive_ids: Array = game.passives.keys()
	for i in _passive_icons.size():
		if i < passive_ids.size():
			_passive_icons[i].configure(passive_ids[i], false, int(game.passives[passive_ids[i]]))
		else:
			_passive_icons[i].configure("", false, 0)
