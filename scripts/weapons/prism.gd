extends "res://scripts/weapons/weapon.gd"

# Prism: a crystal beside the ship focuses a thin beam on the enemy with the most HP. The longer the beam
# holds one target, the harder it burns. Lv3 splits a second beam onto the next toughest; with the special,
# an enemy the beam finishes bursts into light that scatters onto those around it.

const KNOCK := 0.0
const CRYSTAL_OFFSET := Vector2(-22.0, -30.0)
const CRYSTAL_SIZE := 9.0
const BURST_SHOW := 0.25
const BURST_RAYS := 6

var _time := 0.0
# One per beam: {"target", "held", "tick", "end"}
var beams: Array[Dictionary] = []
# {"pos", "age", "radius"}
var _bursts: Array[Dictionary] = []


func _ready() -> void:
	super._ready()
	top_level = true
	global_position = Vector2.ZERO
	z_index = 3


func beam_count() -> int:
	return 2 if is_milestone() else 1


# 1.0 on a fresh target, rising to the level's "ramp" after PRISM_RAMP_TIME on the same one.
func ramp_of(held: float) -> float:
	return lerpf(1.0, float(stat("ramp")), clampf(held / Balance.PRISM_RAMP_TIME, 0.0, 1.0))


func _physics_process(delta: float) -> void:
	_time += delta
	while beams.size() < beam_count():
		beams.append({"target": null, "held": 0.0, "tick": 0.0, "end": Vector2.ZERO})
	var origin := player.global_position
	for beam in beams:
		if not _alive(beam["target"]) or origin.distance_to(beam["target"].global_position) > Balance.PRISM_RANGE * 1.1:
			beam["target"] = null
	for beam in beams:
		if beam["target"] == null:
			beam["target"] = toughest_enemy()
			beam["held"] = 0.0
			beam["tick"] = 0.0
		var target = beam["target"]
		if target == null:
			continue
		beam["held"] = float(beam["held"]) + delta
		beam["end"] = target.global_position
		beam["tick"] = float(beam["tick"]) - delta
		if float(beam["tick"]) <= 0.0:
			beam["tick"] = cooldown_of(Balance.PRISM_TICK)
			_burn(beam)
	for i in range(_bursts.size() - 1, -1, -1):
		_bursts[i]["age"] = float(_bursts[i]["age"]) + delta
		if float(_bursts[i]["age"]) >= BURST_SHOW:
			_bursts.remove_at(i)
	queue_redraw()


func _alive(target) -> bool:
	return target != null and is_instance_valid(target) and target.alive


# The enemy in range with the most HP that no other beam is already on.
func toughest_enemy() -> Node2D:
	var origin := player.global_position
	var best: Node2D = null
	var best_hp := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if origin.distance_squared_to(node.global_position) > Balance.PRISM_RANGE * Balance.PRISM_RANGE:
			continue
		var taken := false
		for beam in beams:
			if beam["target"] == node:
				taken = true
		if not taken and int(node.hp) > best_hp:
			best_hp = int(node.hp)
			best = node
	return best


func _burn(beam: Dictionary) -> void:
	var target = beam["target"]
	var damage := maxi(1, int(round(float(damage_of(stat("damage"))) * ramp_of(float(beam["held"])))))
	var at: Vector2 = target.global_position
	target.take_damage(damage, Vector2.ZERO, KNOCK)
	if fx:
		fx.burst(at, Palette.hdr(Palette.PRISM, 1.4), 2, 140.0)
	if target.alive:
		return
	beam["target"] = null
	if is_special():
		scatter(at, damage)


# The special: light bursting out of a finished enemy onto everything near it.
func scatter(at: Vector2, tick_damage: int) -> void:
	var radius := area_of(Balance.PRISM_BURST_RADIUS)
	var damage := maxi(1, int(round(float(tick_damage) * Balance.PRISM_BURST_RATIO)))
	Audio.sfx("nova", 1.7)
	for enemy in enemies_in_circle(at, radius):
		enemy.take_damage(damage, (enemy.global_position - at).normalized(), KNOCK)
	_bursts.append({"pos": at, "age": 0.0, "radius": radius})
	if fx:
		for k in Palette.SPECTRUM.size():
			fx.ring(at, Palette.hdr(Palette.SPECTRUM[k], 1.6), radius * (0.6 + 0.2 * float(k)), 0.25 + 0.05 * float(k))


func _crystal_pos() -> Vector2:
	return player.global_position + CRYSTAL_OFFSET + Vector2(0, sin(_time * 2.4) * 3.0)


func _draw() -> void:
	var from := _crystal_pos()
	var lit := false
	for beam in beams:
		if not _alive(beam["target"]):
			continue
		lit = true
		var to: Vector2 = beam["end"]
		var heat := clampf(float(beam["held"]) / Balance.PRISM_RAMP_TIME, 0.0, 1.0)
		var glow := Palette.hdr(Palette.PRISM, 1.0)
		glow.a = 0.12 + 0.2 * heat
		draw_line(from, to, glow, 3.0 + 5.0 * heat, true)
		var core := Palette.hdr(Palette.PRISM.lerp(Color.WHITE, 0.5), 1.8 + heat)
		core.a = 0.9
		draw_line(from, to, core, 1.0 + 1.2 * heat, true)
		# The focus on the target grows as the beam heats up: a spinning square inside a tightening ring.
		var spot := 5.0 + 9.0 * heat
		var focus := Palette.hdr(Palette.PRISM.lerp(Color.WHITE, 0.6), 2.0 + heat)
		draw_colored_polygon(_square(to, spot * 0.6, _time * 5.0), focus)
		var ring := Palette.hdr(Palette.SPECTRUM[1], 1.4 + heat)
		ring.a = 0.5 + 0.4 * heat
		draw_polyline(Palette.closed(_square(to, spot * 1.5, -_time * 2.5)), ring, 1.3, true)
	# The crystal: a tall hexagon, brighter while it is firing.
	var shell := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -1.5), Vector2(0.8, -0.6), Vector2(0.8, 0.6), Vector2(0, 1.5), Vector2(-0.8, 0.6), Vector2(-0.8, -0.6)]:
		shell.append(from + p * CRYSTAL_SIZE)
	draw_colored_polygon(shell, Color(Palette.PRISM.r * 0.15, Palette.PRISM.g * 0.2, Palette.PRISM.b * 0.3, 0.9))
	draw_polyline(Palette.closed(shell), Palette.hdr(Palette.PRISM, 2.0 if lit else 1.1), 1.5, true)
	draw_line(shell[0], shell[3], Palette.hdr(Palette.SPECTRUM[0], 1.2 if lit else 0.7), 1.0, true)
	for burst in _bursts:
		var t := float(burst["age"]) / BURST_SHOW
		var at: Vector2 = burst["pos"]
		var r := float(burst["radius"])
		for k in BURST_RAYS:
			var dir := Vector2.from_angle(TAU * float(k) / float(BURST_RAYS) + 0.3)
			var ray := Palette.hdr(Palette.SPECTRUM[k % Palette.SPECTRUM.size()], 2.0)
			ray.a = 1.0 - t
			draw_line(at + dir * r * t * 0.6, at + dir * r * (0.3 + 0.7 * t), ray, 2.0, true)


func _square(at: Vector2, size: float, turn: float) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for k in 4:
		shape.append(at + Vector2.from_angle(turn + PI * 0.5 * float(k)) * size)
	return shape
