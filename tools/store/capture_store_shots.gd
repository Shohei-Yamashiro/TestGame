extends SceneTree

# Store screenshots for the current build. Needs a visible window (not --headless):
#   godot --path . --fixed-fps 60 -s res://tools/store/capture_store_shots.gd
#   godot --path . --fixed-fps 60 -s res://tools/store/capture_store_shots.gd -- --force
# Output: dist/store-images/<version>/, the version being application/config/version in project.godot.
#   ja/          the shots to put on the store pages, numbered in page order (1280x720)
#   square/      the same shots cropped to 720x720
#   cover/       itch.io cover image candidates (630x500, cropped from the battle shots)
#   candidates/  extra screens that are not on the pages by default (library, high scores)
# Stops with an error when the version folder already exists; --force writes over it.
# The run is deterministic: fixed seed, --fixed-fps 60, scores are not saved.

const MAIN_SCENE := "res://scenes/main.tscn"
const OUT_ROOT := "res://dist/store-images"
const SEED := 7
const SETTLE_FRAMES := 20
const COVER_SIZE := Vector2i(630, 500)
const SQUARE_SIZE := 720
const LOADOUT := {
	"blaster": 4,
	"orbit": 3,
	"laser": 3,
	"chain": 2,
}
const SPECIAL_LOADOUT := ["blaster", "orbit", "laser", "chain"]
const PASSIVES := {"attack": 2, "move": 3, "area": 2, "regen": 1}

enum Step { TITLE, LIBRARY, START, BATTLE, SPECIAL, LEVEL_UP, RESULT, DONE }

var _game
var _out := ""
var _step := Step.TITLE
var _wait := 0


func _initialize() -> void:
	seed(SEED)
	var version := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	_out = ProjectSettings.globalize_path("%s/%s" % [OUT_ROOT, version])
	if DirAccess.dir_exists_absolute(_out) and not "--force" in OS.get_cmdline_user_args():
		push_error("%s already exists. Pass -- --force to write over it." % _out)
		quit(1)
		return
	for sub in ["ja", "square", "cover", "candidates"]:
		DirAccess.make_dir_recursive_absolute(_out.path_join(sub))
	load("res://scripts/score_store.gd").persist = false
	_game = (load(MAIN_SCENE) as PackedScene).instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	if _game == null:
		return true
	_wait += 1
	match _step:
		Step.TITLE:
			if _wait == 100:
				_shot("ja/01-title.png")
				_crop_square("01-title")
				_game._open_library()
				_game.library_layer.show_item("laser", true)
				_next(Step.LIBRARY)
		Step.LIBRARY:
			if _wait == SETTLE_FRAMES:
				_shot("candidates/library.png")
				_game.library_layer.close()
				_next(Step.START)
		Step.START:
			if _wait == SETTLE_FRAMES:
				_start_run()
				_next(Step.BATTLE)
		Step.BATTLE:
			_keep_alive()
			if _wait == 600:
				_shot("ja/02-battle.png")
				_crop_square("02-battle")
				_crop_cover("02-battle", "cover-battle")
				for id in SPECIAL_LOADOUT:
					_game.weapons[id].level = 6
				_next(Step.SPECIAL)
		Step.SPECIAL:
			_keep_alive()
			if _wait == 300:
				_shot("ja/03-special.png")
				_crop_square("03-special")
				_crop_cover("03-special", "cover-special")
				_game.pending_levels = 1
				_next(Step.LEVEL_UP)
		Step.LEVEL_UP:
			_game.player.hp = _game.player.max_hp
			if _game.phase == _game.Phase.LEVEL_UP:
				if _wait > 60:
					_shot("ja/04-level-up.png")
					_crop_square("04-level-up")
					_game._on_choice_pressed(0)
					_game.elapsed = 179.0
					_next(Step.RESULT)
			else:
				_wait = 0
		Step.RESULT:
			if _game.phase == _game.Phase.LEVEL_UP:
				_game._on_choice_pressed(0)
			if _game.phase == _game.Phase.GAME_OVER and _game.game_over_layer.visible:
				if _wait > 60:
					_shot("ja/05-result.png")
					_crop_square("05-result")
					_next(Step.DONE)
			else:
				_wait = 0
		Step.DONE:
			print("STORE SHOTS ", _out)
			return true
	return false


func _next(step: Step) -> void:
	_step = step
	_wait = 0


func _start_run() -> void:
	_game._start_game()
	for id in LOADOUT:
		if not _game.weapons.has(id):
			_game._add_weapon(id)
		_game.weapons[id].level = LOADOUT[id]
	for id in PASSIVES:
		_game.passives[id] = PASSIVES[id]
	_game._apply_stats()
	_game.elapsed = 140.0
	var key := InputEventKey.new()
	key.physical_keycode = KEY_D
	key.keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)


# The player is kept alive and level-up picks are skipped so the run reaches each scene.
func _keep_alive() -> void:
	_game.player.hp = _game.player.max_hp
	_game.pending_levels = 0
	if _game.phase == _game.Phase.LEVEL_UP:
		_game._on_choice_pressed(0)
	if _game.phase == _game.Phase.PAUSED:
		_game._resume()


func _image() -> Image:
	return root.get_viewport().get_texture().get_image()


func _shot(rel: String) -> void:
	var path := _out.path_join(rel)
	_image().save_png(path)
	print("SHOT ", path)


func _crop_square(name: String) -> void:
	var image := Image.load_from_file(_out.path_join("ja/%s.png" % name))
	var x := (image.get_width() - SQUARE_SIZE) / 2
	var y := (image.get_height() - SQUARE_SIZE) / 2
	var square := image.get_region(Rect2i(x, y, SQUARE_SIZE, SQUARE_SIZE))
	square.save_png(_out.path_join("square/%s-square.png" % name))


# Crops the widest centred area with the cover's aspect ratio, then scales it down.
func _crop_cover(name: String, out_name: String) -> void:
	var image := Image.load_from_file(_out.path_join("ja/%s.png" % name))
	var h := image.get_height()
	var w := int(round(h * float(COVER_SIZE.x) / COVER_SIZE.y))
	var cover := image.get_region(Rect2i((image.get_width() - w) / 2, 0, w, h))
	cover.resize(COVER_SIZE.x, COVER_SIZE.y, Image.INTERPOLATE_LANCZOS)
	cover.save_png(_out.path_join("cover/%s.png" % out_name))
