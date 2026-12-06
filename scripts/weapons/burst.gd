extends "res://scripts/weapons/weapon.gd"

# Charge burst: charges while the ship moves and goes off the moment it stops, as a fan of light toward the
# thickest crowd in reach. A full charge held too long fires by itself. Lv3 widens the fan; the special
# charges one stage past full and also blasts everything around the ship.

const KNOCK := 18.0
const FLASH_SHOW := 0.28
const GAUGE_RADIUS := 30.0
const AIM_SAMPLES := 24

var charge := 0.0
var _still := 0.0
var _full_time := 0.0
var _time := 0.0
# {"from", "dir", "reach", "cone", "age", "power"}
var _flashes: Array[Dictionary] = []


func _ready() -> void:
	super._ready()
	top_level = true
	global_position = Vector2.ZERO
	z_index = 3


func max_charge() -> float:
	return Balance.BURST_OVERCHARGE if is_special() else 1.0


func cone() -> float:
	return Balance.BURST_WIDE_CONE if is_milestone() else Balance.BURST_CONE


func reach() -> float:
	return area_of(Balance.BURST_REACH)


func _physics_process(delta: float) -> void:
	_time += delta
	var moving: bool = player.velocity != Vector2.ZERO
	# Counted before charging, so the hold starts on the frame after the gauge fills.
	if charge >= max_charge():
		_full_time += delta
	else:
		_full_time = 0.0
	if moving:
		_still = 0.0
		var was_full := charge >= 1.0
		charge = minf(max_charge(), charge + delta / cooldown_of(stat("interval")))
		if charge >= 1.0 and not was_full:
			Audio.sfx("select", 1.6)
	else:
		_still += delta
	var released := not moving and _still >= Balance.BURST_STOP_TIME and charge >= Balance.BURST_MIN_CHARGE
	if released or _full_time >= Balance.BURST_AUTO:
		var aim: Variant = best_aim()
		if aim != null:
			fire(aim, charge)
			charge = 0.0
			_full_time = 0.0
	for i in range(_flashes.size() - 1, -1, -1):
		_flashes[i]["age"] = float(_flashes[i]["age"]) + delta
		if float(_flashes[i]["age"]) >= FLASH_SHOW:
			_flashes.remove_at(i)
	queue_redraw()


func _in_fan(origin: Vector2, dir: Vector2, enemy: Node2D, far: float, half_angle: float) -> bool:
	var offset: Vector2 = enemy.global_position - origin
	var dist := offset.length()
	if dist > far + float(enemy.radius):
		return false
	# Up close the body's width counts, so an enemy touching the ship is never missed.
	var slack := atan2(float(enemy.radius), maxf(dist, 1.0))
	return absf(dir.angle_to(offset)) <= half_angle + slack


# The direction whose fan catches the most enemies, tried toward each of the nearest few; null with nothing in reach.
func best_aim() -> Variant:
	var origin := player.global_position
	var far := reach()
	var near: Array = []
	for node in game.query_enemies(origin, far):
		if is_instance_valid(node) and node.alive and origin.distance_squared_to(node.global_position) <= far * far:
			near.append(node)
	if near.is_empty():
		return null
	near.sort_custom(func(a, b): return origin.distance_squared_to(a.global_position) < origin.distance_squared_to(b.global_position))
	var half := cone()
	var best: Variant = null
	var best_count := 0
	for i in mini(AIM_SAMPLES, near.size()):
		var dir: Vector2 = (near[i].global_position - origin).normalized()
		if dir == Vector2.ZERO:
			continue
		var count := 0
		for enemy in near:
			if _in_fan(origin, dir, enemy, far, half):
				count += 1
		if count > best_count:
			best_count = count
			best = dir
	return best


func fire(dir: Vector2, power: float) -> void:
	var origin := player.global_position
	var far := reach()
	var half := cone()
	var damage := maxi(1, int(round(float(damage_of(stat("damage"))) * power)))
	Audio.sfx("laser", 0.7)
	Audio.sfx("explode", 1.1)
	for enemy in enemies_in_circle(origin, far):
		if _in_fan(origin, dir, enemy, far, half):
			enemy.take_damage(damage, (enemy.global_position - origin).normalized(), KNOCK)
	if is_special():
		var ring := area_of(Balance.BURST_RING)
		var ring_damage := maxi(1, int(round(float(damage) * Balance.BURST_RING_RATIO)))
		for enemy in enemies_in_circle(origin, ring):
			if not _in_fan(origin, dir, enemy, far, half):
				enemy.take_damage(ring_damage, (enemy.global_position - origin).normalized(), KNOCK)
		if fx:
			fx.ring(origin, Palette.hdr(Palette.BURST, 1.8), ring, 0.3)
	_flashes.append({"from": origin, "dir": dir, "reach": far, "cone": half, "age": 0.0, "power": power})
	if fx:
		for k in 5:
			var spray := dir.rotated(lerpf(-half, half, float(k) / 4.0))
			fx.hit_sparks(origin + spray * far * 0.5, spray, Palette.hdr(Palette.BURST, 1.5))
	if game != null and game.camera != null:
		game.camera.add_trauma(0.15 * minf(power, 2.0))


func _fan(from: Vector2, dir: Vector2, radius: float, half: float) -> PackedVector2Array:
	var points := PackedVector2Array([from])
	for k in 13:
		points.append(from + dir.rotated(lerpf(-half, half, float(k) / 12.0)) * radius)
	return points


func _draw() -> void:
	for flash in _flashes:
		var t := float(flash["age"]) / FLASH_SHOW
		var fade := 1.0 - t * t
		var from: Vector2 = flash["from"]
		var dir: Vector2 = flash["dir"]
		var far := float(flash["reach"])
		var half := float(flash["cone"])
		var fill := Palette.hdr(Palette.BURST, 1.2)
		fill.a = 0.3 * fade
		draw_colored_polygon(_fan(from, dir, far, half), fill)
		var core := Palette.hdr(Palette.BURST.lerp(Color.WHITE, 0.4), 2.0)
		core.a = 0.55 * fade
		draw_colored_polygon(_fan(from, dir, far * (0.35 + 0.65 * t), half * 0.3), core)
		var edge := Palette.hdr(Palette.BURST, 2.0)
		edge.a = fade
		for side in [-1.0, 1.0]:
			draw_line(from, from + dir.rotated(half * side) * far, edge, 2.0, true)
		# The wave front racing out along the fan.
		draw_arc(from, far * (0.3 + 0.7 * t), dir.angle() - half, dir.angle() + half, 16, edge, 3.0, true)
	# The gauge: an arc round the ship that fills as it charges, and a second one beyond it when overcharging.
	if charge <= 0.0:
		return
	var at := player.global_position
	var first := minf(charge, 1.0)
	var full := charge >= 1.0
	var pulse := 0.75 + 0.25 * sin(_time * 14.0) if full else 1.0
	var arc := Palette.hdr(Palette.BURST.lerp(Color.WHITE, 0.4 if full else 0.0), (2.0 if full else 1.2) * pulse)
	arc.a = 0.9
	var track := Palette.hdr(Palette.BURST, 0.8)
	track.a = 0.18
	draw_arc(at, GAUGE_RADIUS, 0.0, TAU, 40, track, 1.0, true)
	draw_arc(at, GAUGE_RADIUS, -PI * 0.5, -PI * 0.5 + TAU * first, 40, arc, 2.5, true)
	if charge > 1.0:
		var over := Palette.hdr(Palette.BURST.lerp(Color.WHITE, 0.6), 2.2 * pulse)
		draw_arc(at, GAUGE_RADIUS + 6.0, -PI * 0.5, -PI * 0.5 + TAU * (charge - 1.0), 40, over, 2.5, true)
