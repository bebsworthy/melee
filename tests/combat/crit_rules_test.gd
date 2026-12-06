extends GdUnitTestSuite

const K := CritRules.Kind

var t := CritTuning.new()
## Victim at the origin facing +Z.
var vic := Vector3.ZERO
var vf := Vector3(0, 0, 1)


## Attacker at `deg` round from the victim's front (0 = in front, 180 =
## behind), `dist` away, facing the victim (plus `turn` deg).
func _at(deg: float, dist: float, turn := 0.0) -> Array:
	var r := deg_to_rad(deg)
	var p := Vector3(sin(r), 0.0, cos(r)) * dist
	var look := (vic - p).normalized().rotated(Vector3.UP, deg_to_rad(turn))
	return [p, look]


func _check(deg: float, dist: float, open: bool, back_ok := true, turn := 0.0, dy := 0.0) -> K:
	var a := _at(deg, dist, turn)
	return CritRules.check(a[0] + Vector3.UP * dy, a[1], vic, vf, open, back_ok, t)


func test_riposte_needs_crit_open_and_the_front() -> void:
	assert_int(_check(0, 1.5, true)).is_equal(K.RIPOSTE)
	assert_int(_check(0, 1.5, false)).is_equal(K.NONE)
	assert_int(_check(45, 1.9, true)).is_equal(K.RIPOSTE)
	assert_int(_check(55, 1.5, true)).is_equal(K.NONE)  # past ±50°
	assert_int(_check(0, 2.1, true)).is_equal(K.NONE)  # past 2.0 m


func test_backstab_from_behind_without_crit_open() -> void:
	assert_int(_check(180, 1.2, false)).is_equal(K.BACKSTAB)
	assert_int(_check(180 - 59, 1.2, false)).is_equal(K.BACKSTAB)
	assert_int(_check(180 - 61, 1.2, false)).is_equal(K.NONE)  # 61° off its back
	assert_int(_check(180, 1.6, false)).is_equal(K.NONE)  # past 1.5 m
	# Back not exposed (tracking in an attack): nothing.
	assert_int(_check(180, 1.2, false, false)).is_equal(K.NONE)


func test_facing_and_height() -> void:
	assert_int(_check(180, 1.2, false, true, 40)).is_equal(K.BACKSTAB)
	assert_int(_check(180, 1.2, false, true, 50)).is_equal(K.NONE)  # looking away
	assert_int(_check(0, 1.5, true, true, 0, 0.4)).is_equal(K.RIPOSTE)
	assert_int(_check(0, 1.5, true, true, 0, 0.6)).is_equal(K.NONE)  # past ±0.5 m


func test_side_is_neither() -> void:
	assert_int(_check(90, 1.0, true)).is_equal(K.NONE)


func test_sync_spot_faces_the_victim() -> void:
	var r := CritRules.sync_spot(K.RIPOSTE, vic, vf, 1.0)
	assert_vector(r[0]).is_equal_approx(Vector3(0, 0, 1), Vector3.ONE * 0.001)
	assert_float(cos(r[1])).is_equal_approx(-1.0, 0.001)  # facing -Z, at the victim
	var b := CritRules.sync_spot(K.BACKSTAB, vic, vf, 1.0)
	assert_vector(b[0]).is_equal_approx(Vector3(0, 0, -1), Vector3.ONE * 0.001)
	assert_float(b[1]).is_equal_approx(0.0, 0.001)  # facing +Z, the victim's way
