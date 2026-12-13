## The free camera's drift behind a moving player (MEL-deya), pure (unit-tested).
class_name CameraFollow
extends RefCounted


## Signed angle (rad) the camera's yaw must turn to look along `travel`
## (world ground direction, x / z).
static func offset(yaw: float, travel: Vector2) -> float:
	return angle_difference(yaw, atan2(-travel.x, -travel.y))


## Yaw rate (rad/s, signed) for a travel direction `off` rad away from the
## view and a pace `pace` (1 = run speed). Fastest running sideways, none
## within `deadzone` of straight ahead, fading out from sideways to `back`
## (running at the camera must not whip it round).
static func rate(off: float, pace: float, speed: float, deadzone: float, back: float) -> float:
	var a := absf(off)
	if a <= deadzone or a >= back:
		return 0.0
	var k := sin(a)
	if a > PI * 0.5:
		k = 1.0 - smoothstep(PI * 0.5, maxf(back, PI * 0.5 + 0.01), a)
	return signf(off) * k * speed * maxf(pace, 0.0)
