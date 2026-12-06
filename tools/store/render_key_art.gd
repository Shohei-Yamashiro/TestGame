extends SceneTree

# Key art for the store pages (BOOTH cover, itch.io cover and banner), drawn in code with the
# game's own palette, shapes and logo style. No image files and no generative AI.
# Needs a visible window (not --headless). Run once per layout:
#   godot --path . --resolution 2000x2000 -s res://tools/store/render_key_art.gd -- square
#   godot --path . --resolution 1260x1000 -s res://tools/store/render_key_art.gd -- cover
#   godot --path . --resolution 1920x600 -s res://tools/store/render_key_art.gd -- banner
# Add --lang=en after the layout for the English subtitle (GEOMETRIC SURVIVOR); the file gets an -en suffix.
# Each layout renders at twice the store size and is scaled down, so lines stay smooth.
# Output: dist/store-images/<version>/keyart/<name>.png (store size) and <name>@2x.png.
# Deterministic: a fixed seed per layout.

const Palette := preload("res://scripts/palette.gd")
const LOGO_FONT := preload("res://assets/fonts/MPLUS1-Variable.ttf")
const OUT_ROOT := "res://dist/store-images"
const SEED := 20261205
const SETTLE_FRAMES := 12

const LAYOUTS := {
	"square": {
		"name": "booth-cover-1000x1000",
		"size": Vector2i(1000, 1000),
		"logo_center": Vector2(0.5, 0.25),
		"logo_width": 0.86,
		"player": Vector2(0.5, 0.66),
		"swarm": 70,
		"unit": 1.0,
	},
	"cover": {
		"name": "itch-cover-630x500",
		"size": Vector2i(630, 500),
		"logo_center": Vector2(0.5, 0.3),
		"logo_width": 0.9,
		"player": Vector2(0.5, 0.72),
		"swarm": 50,
		"unit": 1.0,
	},
	"banner": {
		"name": "itch-banner-960x300",
		"size": Vector2i(960, 300),
		"logo_center": Vector2(0.5, 0.44),
		"logo_width": 0.6,
		"player": Vector2(0.1, 0.5),
		"swarm": 40,
		"unit": 1.8,
	},
}

var _layout: Dictionary = {}
var _out := ""
var _frames := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var key := "square" if args.is_empty() else str(args[0])
	var english := "--lang=en" in args
	if not LAYOUTS.has(key):
		push_error("Unknown layout %s. Use one of %s." % [key, LAYOUTS.keys()])
		quit(1)
		return
	_layout = LAYOUTS[key]
	var version := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	_out = ProjectSettings.globalize_path("%s/%s/keyart" % [OUT_ROOT, version])
	DirAccess.make_dir_recursive_absolute(_out)
	var render_size: Vector2i = _layout["size"] * 2
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = render_size
	_build_environment()
	var art := KeyArt.new()
	art.layout = _layout
	art.english = english
	if english:
		_layout = _layout.duplicate()
		_layout["name"] = str(_layout["name"]) + "-en"
	art.canvas_size = Vector2(render_size)
	art.rng_seed = SEED + key.hash() % 1000
	root.add_child(art)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return false
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var name: String = _layout["name"]
	image.save_png(_out.path_join(name + "@2x.png"))
	var store_size: Vector2i = _layout["size"]
	image.resize(store_size.x, store_size.y, Image.INTERPOLATE_LANCZOS)
	image.save_png(_out.path_join(name + ".png"))
	print("saved %s (%dx%d)" % [_out.path_join(name + ".png"), store_size.x, store_size.y])
	quit(0)
	return true


func _build_environment() -> void:
	# Same glow as the game (scripts/game.gd), slightly stronger because the render is larger.
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 1.0)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.6)
	env.set_glow_level(4, 0.3)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	root.add_child(world_env)


class KeyArt extends Node2D:
	const BG := Color(0.03, 0.035, 0.07)
	const PINK := Color(1.0, 0.3, 0.72)
	const CYAN := Color(0.35, 0.95, 1.0)
	const LATTICE := Color(0.45, 0.7, 1.0, 0.07)
	const HAZE := [[64, 0.045], [50, 0.055], [38, 0.07], [27, 0.085], [17, 0.1], [9, 0.13]]

	var layout: Dictionary
	var canvas_size := Vector2.ZERO
	var english := false
	var rng_seed := 0
	var _rng := RandomNumberGenerator.new()
	var _font := FontVariation.new()
	var _unit := 1.0

	func _ready() -> void:
		_font.base_font = LOGO_FONT
		_font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 800}
		# One unit is one pixel of the in-game 720p screen, scaled to this render.
		_unit = minf(canvas_size.x, canvas_size.y) / 720.0 * 0.9 * float(layout.get("unit", 1.0))

	func _draw() -> void:
		_rng.seed = rng_seed
		draw_rect(Rect2(Vector2.ZERO, canvas_size), BG)
		_draw_lattice()
		_draw_accents()
		var logo_center: Vector2 = layout["logo_center"] * canvas_size
		var logo_width: float = layout["logo_width"] * canvas_size.x
		var logo_rect := _logo_rect(logo_center, logo_width)
		var player_at: Vector2 = layout["player"]
		var player := Vector2(-9999, -9999)
		if player_at.x >= 0.0:
			player = player_at * canvas_size
		_draw_swarm(logo_rect, player)
		if player_at.x >= 0.0:
			_draw_player(player)
		_draw_vignette()
		_draw_logo(logo_center, logo_width)

	# --- background -------------------------------------------------------------------------

	func _draw_lattice() -> void:
		var side := 96.0 * _unit
		var row := side * 0.8660254
		var segments := PackedVector2Array()
		var y := 0.0
		while y <= canvas_size.y + row:
			segments.append(Vector2(0, y))
			segments.append(Vector2(canvas_size.x, y))
			y += row
		var slope := side * 0.5 / row
		for sign_value: float in [1.0, -1.0]:
			var c := -canvas_size.y * slope - side
			while c <= canvas_size.x + canvas_size.y * slope + side:
				segments.append(Vector2(c, 0))
				segments.append(Vector2(c + sign_value * canvas_size.y * slope, canvas_size.y))
				c += side
		draw_multiline(segments, LATTICE, maxf(1.0, _unit * 0.8))

	func _draw_accents() -> void:
		# Large faint cool, even-sided outlines, as in the game's backdrop.
		var count := 5
		for i in count:
			var at := Vector2(_rng.randf(), _rng.randf()) * canvas_size
			var radius := (90.0 + _rng.randf() * 170.0) * _unit
			var sides := 4 if _rng.randf() < 0.5 else 6
			var tint: Color = Palette.PLAYER if _rng.randf() < 0.5 else Palette.NOVA
			var rot := _rng.randf() * TAU
			_outline(at, sides, radius, rot, Color(tint.r, tint.g, tint.b, 0.1), 1.5 * _unit)
			_outline(at, sides, radius * 0.62, -rot, Color(tint.r, tint.g, tint.b, 0.06), 1.0 * _unit)

	func _draw_vignette() -> void:
		var center := canvas_size * 0.5
		var reach := canvas_size.length() * 0.5
		var steps := 14
		for i in steps:
			var t := float(i) / float(steps)
			var r := reach * (1.0 - t * 0.45)
			draw_arc(center, r, 0.0, TAU, 96, Color(0.0, 0.0, 0.02, 0.05), reach * 0.08, true)

	# --- swarm ------------------------------------------------------------------------------

	func _draw_swarm(logo_rect: Rect2, player: Vector2) -> void:
		var count: int = layout["swarm"]
		var placed: Array[Vector3] = []
		var clear_logo := logo_rect.grow(14.0 * _unit)
		var clear_player := 120.0 * _unit
		var tries := 0
		while placed.size() < count and tries < count * 60:
			tries += 1
			var at := Vector2(_rng.randf(), _rng.randf()) * canvas_size
			# Denser toward the edges: the swarm closes in from outside.
			var edge := _edge_closeness(at)
			if _rng.randf() > 0.25 + 0.75 * edge:
				continue
			var radius := (8.0 + pow(_rng.randf(), 2.5) * 22.0 + edge * 6.0) * _unit
			if clear_logo.grow(radius).has_point(at):
				continue
			if player.x > -999.0 and at.distance_to(player) < clear_player + radius:
				continue
			var overlaps := false
			for other in placed:
				if at.distance_to(Vector2(other.x, other.y)) < radius + other.z + 22.0 * _unit:
					overlaps = true
					break
			if overlaps:
				continue
			placed.append(Vector3(at.x, at.y, radius))
		for item in placed:
			var at := Vector2(item.x, item.y)
			var pick := _rng.randi_range(0, 6)
			var sides: int = [3, 3, 5, 5, 7, 7, 5][pick]
			var color: Color = Palette.ENEMIES[[0, 0, 1, 2, 2, 6, 4][pick]]
			var star := pick == 6
			_draw_enemy(at, sides, item.z, _rng.randf() * TAU, color, star)
		# Pickups and shots in the clear ring around the player.
		if player.x > -999.0:
			for i in 10:
				var angle := _rng.randf() * TAU
				var dist := (60.0 + _rng.randf() * 70.0) * _unit
				_draw_gem(player + Vector2.from_angle(angle) * dist, _rng.randi_range(0, 3))
			for i in 9:
				var angle := TAU * float(i) / 9.0 + _rng.randf() * 0.2
				var from := player + Vector2.from_angle(angle) * 44.0 * _unit
				var to := from + Vector2.from_angle(angle) * 26.0 * _unit
				draw_line(from, to, Palette.hdr(Palette.BULLET, 2.2), 3.0 * _unit, true)

	func _edge_closeness(at: Vector2) -> float:
		var d := minf(minf(at.x, canvas_size.x - at.x) / canvas_size.x, minf(at.y, canvas_size.y - at.y) / canvas_size.y)
		return clampf(1.0 - d * 2.6, 0.0, 1.0)

	func _draw_enemy(at: Vector2, sides: int, radius: float, rot: float, color: Color, star: bool) -> void:
		var outer: PackedVector2Array
		if star:
			outer = PackedVector2Array()
			for i in sides * 2:
				var r := radius if i % 2 == 0 else radius * 0.45
				outer.append(at + Vector2.from_angle(rot + PI * float(i) / float(sides)) * r)
		else:
			outer = Palette.regular_polygon(sides, radius, rot)
			for i in outer.size():
				outer[i] += at
		draw_colored_polygon(outer, Color(color.r * 0.18, color.g * 0.12, color.b * 0.2, 0.9))
		draw_polyline(Palette.closed(outer), Palette.hdr(color, 1.6), 2.0 * _unit, true)
		var inner := Palette.regular_polygon(sides, radius * (0.3 if star else 0.45), rot + PI / float(sides))
		for i in inner.size():
			inner[i] += at
		draw_polyline(Palette.closed(inner), Palette.hdr(color, 1.0), 1.0 * _unit, true)

	func _draw_gem(at: Vector2, tier: int) -> void:
		var color: Color = Palette.GEM_TIERS[tier]
		var r := (4.0 + float(tier) * 1.2) * _unit
		var diamond := PackedVector2Array([at + Vector2(0, -r * 1.4), at + Vector2(r, 0), at + Vector2(0, r * 1.4), at + Vector2(-r, 0)])
		draw_colored_polygon(diamond, Palette.hdr(color, 1.4))

	# --- player -----------------------------------------------------------------------------

	func _draw_player(at: Vector2) -> void:
		var radius := 22.0 * _unit
		var color := Palette.PLAYER
		# Orbit shield ring and nova wave around the ship.
		draw_arc(at, 78.0 * _unit, 0.0, TAU, 96, Palette.hdr(Palette.NOVA, 1.15), 1.5 * _unit, true)
		draw_arc(at, 54.0 * _unit, 0.0, TAU, 96, Palette.hdr(Palette.ORBIT, 1.0), 1.0 * _unit, true)
		for i in 4:
			var orb := at + Vector2.from_angle(0.4 + TAU * float(i) / 4.0) * 54.0 * _unit
			var sq := Palette.regular_polygon(4, 8.0 * _unit, 0.4 + TAU * float(i) / 4.0)
			for k in sq.size():
				sq[k] += orb
			draw_colored_polygon(sq, Color(0.06, 0.1, 0.2, 0.9))
			draw_polyline(Palette.closed(sq), Palette.hdr(Palette.ORBIT, 1.9), 2.0 * _unit, true)
		var hex := Palette.regular_polygon(6, radius, 0.3)
		for i in hex.size():
			hex[i] += at
		draw_colored_polygon(hex, Color(color.r * 0.12, color.g * 0.18, color.b * 0.25, 0.92))
		draw_polyline(Palette.closed(hex), Palette.hdr(color, 2.0), 2.5 * _unit, true)
		var inner := Palette.regular_polygon(6, radius * 0.55, -0.4)
		for i in inner.size():
			inner[i] += at
		draw_polyline(Palette.closed(inner), Palette.hdr(color, 1.0), 1.2 * _unit, true)
		for i in 3:
			var start := 0.5 + TAU * float(i) / 3.0
			draw_arc(at, radius + 9.0 * _unit, start, start + 1.1, 16, Palette.hdr(color, 1.3), 1.8 * _unit, true)
		var facing := Vector2.UP
		var tip := at + facing * (radius + 10.0 * _unit)
		draw_colored_polygon(PackedVector2Array([
			tip,
			at + facing * (radius + 1.0 * _unit) + facing.orthogonal() * 6.0 * _unit,
			at + facing * (radius + 1.0 * _unit) - facing.orthogonal() * 6.0 * _unit,
		]), Palette.hdr(color, 2.0))

	# --- logo -------------------------------------------------------------------------------

	func _logo_size(width: float) -> int:
		# Size the logo so "NEON GEOMETRY" plus the gap fills the requested width.
		var probe := 100
		var total := _word_width("NEON", probe) + _word_width("GEOMETRY", probe) + 34.0 * probe / 88.0
		return int(floor(probe * width / total))

	func _logo_rect(center: Vector2, width: float) -> Rect2:
		var size := _logo_size(width)
		var top := center.y - size * 0.62 - size * 0.3
		var bottom := center.y + size * 0.52 + size * 0.75
		return Rect2(center.x - width * 0.5 - size * 0.25, top, width + size * 0.5, bottom - top)

	func _draw_logo(center: Vector2, width: float) -> void:
		var size := _logo_size(width)
		var scale := size / 88.0
		var gap := 34.0 * scale
		var words := [["NEON", PINK], ["GEOMETRY", CYAN]]
		var total := gap + _word_width("NEON", size) + _word_width("GEOMETRY", size)
		# Dark plate behind the logo so the swarm never crosses the letters.
		var plate := _logo_rect(center, width)
		for i in 6:
			var grow := float(6 - i) * size * 0.06
			draw_rect(plate.grow(grow), Color(BG.r, BG.g, BG.b, 0.16))
		var x := center.x - total * 0.5
		var baseline := center.y + size * 0.3
		for word in words:
			for ch in str(word[0]):
				var code := ch.unicode_at(0)
				_neon_char(Vector2(x, baseline), code, size, word[1], scale)
				x += _font.get_char_size(code, size).x + 1.0 * scale
			x += gap - 1.0 * scale
		var half := total * 0.5 + 20.0 * scale
		var top := center.y - size * 0.62
		var bottom := center.y + size * 0.52
		_neon_line(Vector2(center.x - half, top), Vector2(center.x + half * 0.35, top), CYAN, scale)
		_neon_line(Vector2(center.x - half * 0.35, bottom), Vector2(center.x + half, bottom), PINK, scale)
		var sub := "G E O M E T R I C   S U R V I V O R" if english else "幾　何　学　サ　バ　イ　バ　ー"
		var sub_size := int(size * 0.25)
		var sub_width := total
		var sub_pos := Vector2(center.x - sub_width * 0.5, bottom + 42.0 * scale)
		for pass_data in [[16, 0.04], [9, 0.08]]:
			var glow := PINK
			glow.a = pass_data[1]
			draw_string_outline(_font, sub_pos, sub, HORIZONTAL_ALIGNMENT_CENTER, sub_width, sub_size, int(pass_data[0] * scale), glow)
		draw_string(_font, sub_pos, sub, HORIZONTAL_ALIGNMENT_CENTER, sub_width, sub_size, PINK.lerp(Color.WHITE, 0.35))

	func _word_width(word: String, size: int) -> float:
		var w := 0.0
		for ch in word:
			w += _font.get_char_size(ch.unicode_at(0), size).x + 1.0
		return w - 1.0

	func _neon_char(pos: Vector2, code: int, size: int, color: Color, scale: float) -> void:
		var text := String.chr(code)
		for pass_data in HAZE:
			var glow := color
			glow.a = pass_data[1]
			draw_char_outline(_font, pos, text, size, int(pass_data[0] * scale), glow)
		draw_char(_font, pos, text, size, Palette.hdr(color.lerp(Color.WHITE, 0.15), 1.15))

	func _neon_line(a: Vector2, b: Vector2, color: Color, scale: float) -> void:
		for pass_data in [[22.0, 0.025], [12.0, 0.05], [6.0, 0.09]]:
			var halo := color
			halo.a = pass_data[1]
			draw_line(a, b, halo, pass_data[0] * scale, true)
		draw_line(a, b, Palette.hdr(color.lerp(Color.WHITE, 0.15), 1.1), 2.0 * scale, true)

	func _outline(at: Vector2, sides: int, radius: float, rot: float, color: Color, width: float) -> void:
		var pts := Palette.regular_polygon(sides, radius, rot)
		for i in pts.size():
			pts[i] += at
		draw_polyline(Palette.closed(pts), color, width, true)
