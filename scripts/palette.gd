extends RefCounted

# Art rule: anything that helps the player is a cool color with an even number of sides;
# anything hostile is a warm color with an odd number of sides.
const PLAYER := Color(0.35, 0.95, 1.0)
const BULLET := Color(0.7, 0.88, 1.0)
const BULLET_PIERCE := Color(0.8, 0.7, 1.0)
const GEM := Color(0.45, 1.0, 0.8)
const HURT := Color(1.0, 0.3, 0.35)
const HOMING := Color(0.4, 1.0, 0.45)
const ORBIT := Color(0.45, 0.6, 1.0)
const NOVA := Color(0.75, 0.6, 1.0)
const LASER := Color(0.6, 1.0, 0.92)
const WINGS := Color(0.62, 0.8, 1.0)
const ELECTRIC := Color(0.55, 0.85, 1.0)
const CHAIN := Color(0.8, 0.85, 1.0)
const TESSERACT := Color(0.25, 0.78, 0.95)
const MINE := Color(0.9, 0.55, 1.0)
# Plasma flame left by the mine's burn: cool, so it still reads as the player's.
const BURN := Color(0.5, 0.4, 1.0)
const DRAIN := Color(0.62, 0.45, 1.0)
const GRAVITY := Color(0.42, 0.5, 1.0)
const PRISM := Color(0.8, 0.95, 1.0)
# The prism's spectrum stays inside the cool half of the rainbow.
const SPECTRUM: Array[Color] = [Color(0.35, 1.0, 0.7), Color(0.3, 0.8, 1.0), Color(0.5, 0.5, 1.0), Color(0.85, 0.5, 1.0)]
const SHUTTLE := Color(0.4, 0.7, 1.0)
const STRIKE := Color(0.6, 0.95, 1.0)
const BURST := Color(0.5, 0.78, 1.0)
# Shards of a defeated enemy turn to the player's side, so they fly as cool diamonds.
const SHARD := Color(0.55, 0.9, 1.0)
const GEM_TIERS: Array[Color] = [
	Color(0.45, 1.0, 0.8),
	Color(0.4, 0.85, 1.0),
	Color(0.5, 0.6, 1.0),
	Color(0.75, 0.55, 1.0),
]
# Ordered by threat: triangle, pentagon, heptagon.
const ENEMIES: Array[Color] = [
	Color(1.0, 0.75, 0.2),
	Color(1.0, 0.45, 0.15),
	Color(1.0, 0.2, 0.35),
	Color(1.0, 0.95, 0.75),
	Color(1.0, 0.35, 0.6),
	# Heavy variants: the lancer and the battery.
	Color(1.0, 0.6, 0.45),
	Color(1.0, 0.15, 0.5),
]
const ENEMY_SHOT := Color(1.0, 0.35, 0.45)
const SLOW := Color(0.6, 0.75, 1.0)
const HEAL := Color(0.35, 1.0, 0.7)


# A point on the cool spectrum, wrapping round: 0 and 1 are the same colour.
static func spectrum(t: float) -> Color:
	var n := SPECTRUM.size()
	var x := fposmod(t, 1.0) * float(n)
	var i := int(x) % n
	return SPECTRUM[i].lerp(SPECTRUM[(i + 1) % n], x - floorf(x))


# Values above 1.0 exceed the glow threshold and bloom under the HDR 2D environment.
static func hdr(color: Color, intensity: float) -> Color:
	return Color(color.r * intensity, color.g * intensity, color.b * intensity, color.a)


static func regular_polygon(sides: int, radius: float, rotation: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in sides:
		points.append(Vector2.from_angle(rotation + TAU * float(i) / float(sides)) * radius)
	return points


static func closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := points.duplicate()
	result.append(points[0])
	return result
