extends RefCounted

# Drawing helpers for bands and beams. A plain thick line is a rectangle whose ends and edges read as hard
# sides; these fade to nothing across the width and toward both ends instead, so no side of the shape shows.
# (The charge lanes of dashing enemies are the exception: they are warnings, and keep their crisp band.)


# A beam from `from` to `to` that is brightest along its centre line and fades to clear at `half_width`.
# `head` and `tail` are the shares of the length over which it fades in at the start and out at the end.
# `start_scale` is the width at `from` as a share of the width at `to` (below 1 the beam is slimmer at its root).
static func beam(canvas: CanvasItem, from: Vector2, to: Vector2, half_width: float, color: Color,
		head := 0.1, tail := 0.25, start_scale := 1.0) -> void:
	var along := to - from
	if along.length_squared() < 1.0 or half_width <= 0.0:
		return
	var side := along.normalized().orthogonal() * half_width
	var stops: Array[float] = [0.0, clampf(head, 0.001, 0.5), clampf(1.0 - tail, 0.5, 0.999), 1.0]
	var alphas: Array[float] = [0.0, color.a, color.a, 0.0]
	for i in 3:
		var a := from + along * stops[i]
		var b := from + along * stops[i + 1]
		var ca := Color(color.r, color.g, color.b, alphas[i])
		var cb := Color(color.r, color.g, color.b, alphas[i + 1])
		var clear := Color(color.r, color.g, color.b, 0.0)
		for sign: float in [-1.0, 1.0]:
			var wa := lerpf(start_scale, 1.0, stops[i]) * sign
			var wb := lerpf(start_scale, 1.0, stops[i + 1]) * sign
			canvas.draw_primitive(PackedVector2Array([a, b, b + side * wb, a + side * wa]),
				PackedColorArray([ca, cb, clear, clear]), PackedVector2Array())


# A disc that is brightest in the middle and fades to clear at `radius`.
static func glow(canvas: CanvasItem, at: Vector2, radius: float, color: Color, steps := 16) -> void:
	if radius <= 0.0:
		return
	var clear := Color(color.r, color.g, color.b, 0.0)
	var colors := PackedColorArray([color, clear, clear])
	var before := at + Vector2(radius, 0.0)
	for k in range(1, steps + 1):
		var rim := at + Vector2.from_angle(TAU * float(k) / float(steps)) * radius
		canvas.draw_primitive(PackedVector2Array([at, before, rim]), colors, PackedVector2Array())
		before = rim
