## Jump arithmetic (MEL-fmgw). Pure, unit tested.
class_name JumpMath
extends RefCounted


## [launch speed (m/s), gravity (m/s²)] for a jump that peaks at `height` (m)
## and lands after `air_time` (s) on flat ground.
static func launch(height: float, air_time: float) -> Vector2:
	var t := maxf(air_time, 0.01)
	return Vector2(4.0 * height / t, 8.0 * height / (t * t))


## Seconds until a body `height` above the ground, moving up at `vy`, lands
## under gravity `g` (INF without ground below).
static func time_to_land(height: float, vy: float, g: float) -> float:
	if is_inf(height) or g <= 0.0:
		return INF
	var h := maxf(height, 0.0)
	return (vy + sqrt(vy * vy + 2.0 * g * h)) / g


## Rate the jump attack's clock runs at (action time `t`) so it reaches
## `land_at` when the body lands in `t_land` s. The wind-up (before
## `hang_at`) plays at least at 1; from `hang_at` the pose holds (at
## `hang_speed`) until the strike, played at 1, would end just at the
## landing; late, it catches up, never faster than `max_rate`. Landed (or
## past land_at, or no hang): 1.
static func hang_rate(t: float, hang_at: float, land_at: float, t_land: float, hang_speed: float,
		max_rate: float, landed := false) -> float:
	if landed or t >= land_at or hang_at <= 0.0:
		return 1.0
	var left := land_at - t
	var want := left / maxf(t_land, 0.001)
	if t >= hang_at and want < 1.0:
		return hang_speed
	return clampf(want, 1.0, maxf(max_rate, 1.0))
