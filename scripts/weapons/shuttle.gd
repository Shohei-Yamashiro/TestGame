extends "res://scripts/weapons/weapon.gd"

# Shuttle cannon: fires a bolt that pierces out to its range, turns, and flies back to the ship, hitting
# again on the way home. One shuttle per barrel; Lv3 adds a barrel facing the other way, and the special
# fires each shuttle again the instant it docks.

const KNOCK := 8.0
const TRAIL_POINTS := 10
const DOCK_DISTANCE := 20.0
const BARREL_OFFSET := 26.0
const BARREL_SIZE := 7.0

enum Leg { OUT, TURN, BACK }

var _cd := 0.5
var _time := 0.0
# One per barrel: {"flying", "pos", "dir", "leg", "travelled", "pause", "speed", "hit", "trail", "flash"}
var barrels: Array[Dictionary] = []


func _ready() -> void:
	super._ready()
	top_level = true
	global_position = Vector2.ZERO
	z_index = 3


func barrel_count() -> int:
	return 2 if is_milestone() else 1


func shot_size() -> float:
	if is_special():
		return area_of(Balance.SHUTTLE_SPECIAL_SIZE)
	return area_of(Balance.SHUTTLE_SIZE)


func _physics_process(delta: float) -> void:
	_time += delta
	while barrels.size() < barrel_count():
		barrels.append({"flying": false, "trail": PackedVector2Array(), "flash": 0.0, "hit": {}})
	_cd -= delta
	if _cd <= 0.0 and not _any_flying():
		var target := nearest_enemy(Balance.SHUTTLE_AIM_RANGE)
		if target != null:
			_cd = cooldown_of(stat("interval"))
			for i in barrels.size():
				launch(i, _aim(i, target))
	for i in barrels.size():
		var barrel := barrels[i]
		barrel["flash"] = maxf(0.0, float(barrel["flash"]) - delta)
		if barrel["flying"]:
			_fly(i, barrel, delta)
		elif is_special():
			# With the special no barrel waits for the other: a shuttle at home goes out as soon as there is a target.
			_relaunch(i)
	queue_redraw()


func _any_flying() -> bool:
	for barrel in barrels:
		if barrel["flying"]:
			return true
	return false


func launch(index: int, dir: Vector2) -> void:
	var barrel := barrels[index]
	barrel["flying"] = true
	barrel["pos"] = _muzzle(index)
	barrel["dir"] = dir
	barrel["leg"] = Leg.OUT
	barrel["travelled"] = 0.0
	barrel["pause"] = 0.0
	barrel["speed"] = Balance.SHUTTLE_SPEED
	barrel["hit"] = {}
	barrel["trail"] = PackedVector2Array()
	barrel["flash"] = 0.12
	Audio.sfx("launch", 1.25)


func _fly(index: int, barrel: Dictionary, delta: float) -> void:
	var pos: Vector2 = barrel["pos"]
	match int(barrel["leg"]):
		Leg.OUT:
			var step := Balance.SHUTTLE_SPEED * delta
			pos += (barrel["dir"] as Vector2) * step
			barrel["travelled"] = float(barrel["travelled"]) + step
			if float(barrel["travelled"]) >= float(stat("range")):
				barrel["leg"] = Leg.TURN
				barrel["pause"] = Balance.SHUTTLE_TURN_PAUSE
		Leg.TURN:
			barrel["pause"] = float(barrel["pause"]) - delta
			if float(barrel["pause"]) <= 0.0:
				barrel["leg"] = Leg.BACK
				barrel["speed"] = 0.0
				# The way home is a fresh pass: everything can be hit again.
				barrel["hit"] = {}
		Leg.BACK:
			var home := _muzzle(index)
			var offset := home - pos
			var dist := offset.length()
			barrel["speed"] = minf(Balance.SHUTTLE_RETURN_SPEED, float(barrel["speed"]) + Balance.SHUTTLE_RETURN_ACCEL * delta)
			var step := float(barrel["speed"]) * delta
			if dist <= maxf(step, DOCK_DISTANCE):
				_dock(index, barrel)
				return
			barrel["dir"] = offset / dist
			pos += (barrel["dir"] as Vector2) * step
	barrel["pos"] = pos
	var trail: PackedVector2Array = barrel["trail"]
	trail.append(pos)
	if trail.size() > TRAIL_POINTS:
		trail.remove_at(0)
	barrel["trail"] = trail
	if int(barrel["leg"]) != Leg.TURN:
		_hit(barrel, pos)


func _hit(barrel: Dictionary, pos: Vector2) -> void:
	var hit: Dictionary = barrel["hit"]
	var damage := damage_of(stat("damage"))
	var dir: Vector2 = barrel["dir"]
	for enemy in enemies_in_circle(pos, shot_size()):
		var key: int = enemy.get_instance_id()
		if hit.has(key):
			continue
		hit[key] = true
		enemy.take_damage(damage, dir, KNOCK)
		if fx:
			fx.hit_sparks(enemy.global_position, dir, Palette.hdr(Palette.SHUTTLE, 1.4))


func _dock(index: int, barrel: Dictionary) -> void:
	barrel["flying"] = false
	barrel["trail"] = PackedVector2Array()
	barrel["flash"] = 0.18
	Audio.sfx("place", 1.3)
	if is_special():
		_relaunch(index)


func _relaunch(index: int) -> void:
	var target := nearest_enemy(Balance.SHUTTLE_AIM_RANGE)
	if target == null:
		return
	launch(index, _aim(index, target))
	_cd = cooldown_of(stat("interval"))


# The first barrel aims from its own muzzle, so the shot passes through the target; the second fires the other way.
func _aim(index: int, target: Node2D) -> Vector2:
	var aim: Vector2 = (target.global_position - _muzzle(0)).normalized()
	return aim if index == 0 else -aim


# The barrels ride beside the ship, one on each side of its heading.
func _muzzle(index: int) -> Vector2:
	var side := 1.0 if index == 0 else -1.0
	return player.global_position + player.facing.orthogonal() * BARREL_OFFSET * side


func _draw() -> void:
	var size := shot_size()
	for i in barrels.size():
		var barrel := barrels[i]
		var muzzle := _muzzle(i)
		var flash := float(barrel["flash"])
		# The barrel: four corner brackets of a square, lit while the shuttle is home.
		var lit := 1.6 if not barrel["flying"] else 0.7
		var frame := Palette.hdr(Palette.SHUTTLE.lerp(Color.WHITE, clampf(flash * 6.0, 0.0, 0.8)), lit + flash * 6.0)
		frame.a = 0.9
		var b := BARREL_SIZE + flash * 20.0
		for k in 4:
			var corner := Vector2(1, 1).rotated(PI * 0.5 * float(k)) * b
			var along := Vector2(-1, 0).rotated(PI * 0.5 * float(k)) * b * 0.7
			var up := Vector2(0, -1).rotated(PI * 0.5 * float(k)) * b * 0.7
			draw_polyline(PackedVector2Array([muzzle + corner + along, muzzle + corner, muzzle + corner + up]), frame, 1.5, true)
		if not barrel["flying"]:
			draw_colored_polygon(_bolt(muzzle, player.facing, size * 0.45), Palette.hdr(Palette.SHUTTLE, 1.2))
			continue
		var pos: Vector2 = barrel["pos"]
		var trail: PackedVector2Array = barrel["trail"]
		if trail.size() >= 2:
			var ribbon := Palette.hdr(Palette.SHUTTLE, 1.3)
			ribbon.a = 0.55
			SoftDraw.beam(self, trail[0], trail[trail.size() - 1], size * 0.8, ribbon, 0.6, 0.0)
		var dir: Vector2 = barrel["dir"]
		var glow := Palette.hdr(Palette.SHUTTLE, 1.0)
		glow.a = 0.3
		draw_colored_polygon(_bolt(pos, dir, size * 1.5), glow)
		draw_colored_polygon(_bolt(pos, dir, size), Palette.hdr(Palette.SHUTTLE, 2.0))
		draw_colored_polygon(_bolt(pos, dir, size * 0.5), Palette.hdr(Palette.SHUTTLE.lerp(Color.WHITE, 0.7), 2.4))
		if int(barrel["leg"]) == Leg.TURN:
			var turn := Palette.hdr(Palette.SHUTTLE, 1.8)
			turn.a = 0.8
			draw_arc(pos, size * 1.6, 0.0, TAU, 24, turn, 1.5, true)


# A long, narrow diamond pointing along its flight.
func _bolt(at: Vector2, dir: Vector2, size: float) -> PackedVector2Array:
	var n := dir.orthogonal()
	return PackedVector2Array([at + dir * size * 1.6, at + n * size * 0.55, at - dir * size * 1.6, at - n * size * 0.55])
