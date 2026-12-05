## Analog stick processing: scaled radial dead zone + response curve.
## Method: Sutphin / INVERSUS "scaled radial" (see docs/research notes, movement_camera_hit_feel.md).
class_name Stick
extends RefCounted


## Maps a raw stick vector to a processed one.
## - Inside `inner`: zero.  Beyond `outer`: full magnitude (1.0).
## - In between: rescaled to 0..1 so there is no jump at the dead-zone edge,
##   then shaped by `exponent` (1.0 = linear, >1 = finer control near centre).
## Direction is always preserved.
static func radial(raw: Vector2, inner: float, outer: float, exponent := 1.0) -> Vector2:
	var mag := raw.length()
	if mag <= inner or mag == 0.0:
		return Vector2.ZERO
	var t := clampf((mag - inner) / maxf(outer - inner, 0.0001), 0.0, 1.0)
	if exponent != 1.0:
		t = pow(t, exponent)
	return raw / mag * t


## Reads a stick's raw vector from four Input Map actions (no engine dead zone).
static func read_actions(neg_x: StringName, pos_x: StringName, neg_y: StringName, pos_y: StringName) -> Vector2:
	return Vector2(
		Input.get_action_raw_strength(pos_x) - Input.get_action_raw_strength(neg_x),
		Input.get_action_raw_strength(pos_y) - Input.get_action_raw_strength(neg_y))
