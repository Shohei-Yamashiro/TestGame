extends SceneTree

# Windowed capture of one weapon in play, as numbered frames for a GIF.
# Usage: godot --fixed-fps 60 --path <project> -s res://tests/visual/new_weapons.gd -- <weapon id> <level> <out dir> [seconds] [shard]
#   The ship circles so movement-driven weapons show; "burst" stops now and then to let go of its charge.
#   Pass "shard" as the fifth argument to add the shard passive at its last stage.
const EVERY := 3

var game
var frame := 0
var weapon_id := "gravity"
var level := 1
var out_dir := "user://new_weapons"
var seconds := 8.0
var with_shard := false
var held := {}
var saved := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		weapon_id = args[0]
	if args.size() > 1:
		level = int(args[1])
	if args.size() > 2:
		out_dir = args[2]
	if args.size() > 3:
		seconds = float(args[3])
	with_shard = args.size() > 4 and args[4] == "shard"
	seed(5)
	load("res://scripts/score_store.gd").persist = false
	game = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))


func _press(key: Key, down: bool) -> void:
	if bool(held.get(key, false)) == down:
		return
	held[key] = down
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	ev.keycode = key
	ev.pressed = down
	Input.parse_input_event(ev)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 5:
		game._start_game()
		game.elapsed = 70.0
		# Only the weapon under test fires, unless the starting weapon is the one asked for.
		if weapon_id != game.Balance.STARTING_WEAPON:
			game.weapons[game.Balance.STARTING_WEAPON].queue_free()
			game.weapons.erase(game.Balance.STARTING_WEAPON)
			game._add_weapon(weapon_id)
		game.weapons[weapon_id].level = level
		if with_shard:
			game.passives["shard"] = game.Balance.MAX_STAGE
			game._apply_stats()
		var center: Vector2 = game.player.global_position
		for i in 40:
			var kind := "tri" if i % 4 != 0 else ("penta" if i % 8 != 0 else "hepta")
			game.spawner.spawn_enemy(kind, center + Vector2.from_angle(TAU * float(i) / 40.0) * randf_range(260.0, 420.0))
		for i in 3:
			game.spawner.spawn_enemy("shooter", center + Vector2.from_angle(TAU * float(i) / 3.0 + 0.5) * 380.0)
	if frame < 6:
		return false
	game.player.hp = game.player.max_hp
	game.pending_levels = 0
	var t := float(frame - 5) / 60.0
	var dir := Vector2.from_angle(t * 0.9)
	var moving := true
	if weapon_id == "burst":
		moving = fposmod(t, 2.6) < 2.2
	_press(KEY_D, moving and dir.x > 0.35)
	_press(KEY_A, moving and dir.x < -0.35)
	_press(KEY_S, moving and dir.y > 0.35)
	_press(KEY_W, moving and dir.y < -0.35)
	if frame % EVERY == 0:
		var path := ProjectSettings.globalize_path("%s/%04d.png" % [out_dir, saved])
		root.get_viewport().get_texture().get_image().save_png(path)
		saved += 1
	if t >= seconds:
		print("SHOTS ", saved, " ", ProjectSettings.globalize_path(out_dir))
		return true
	return false
