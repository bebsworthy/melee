## A gate of the arena: the iron grille, which rises into the gatehouse and
## falls back. Down, it stops bodies and the camera (layer 1).
class_name Portcullis
extends AnimatableBody3D

## Fully up or fully down.
signal moved(open: bool)

## When a TRANS_BOUNCE / EASE_OUT tween first lands (share of its time).
const FIRST_LANDING := 1.0 / 2.75

## How far it rises (m), and how long that takes; it falls faster.
@export_range(0.5, 4.0, 0.05) var lift := 3.0
@export_range(0.1, 5.0, 0.05) var open_time := 1.8
@export_range(0.1, 5.0, 0.05) var close_time := 0.7
@export var start_open := false

var is_open := false
var _down := Vector3.ZERO
var _tween: Tween


func _ready() -> void:
	_down = position
	if start_open:
		is_open = true
		position = _down + Vector3.UP * lift


func open() -> void:
	_move(true)


func close() -> void:
	_move(false)


func toggle() -> void:
	_move(not is_open)


## 0 = down, 1 = up.
func raised() -> float:
	return clampf((position.y - _down.y) / lift, 0.0, 1.0)


func _move(up: bool) -> void:
	if up == is_open:
		return
	is_open = up
	if _tween != null:
		_tween.kill()
	_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var to := _down + (Vector3.UP * lift if up else Vector3.ZERO)
	if up:
		Sfx.emit(&"gate_rise", global_position + Vector3.UP)
		_tween.tween_property(self, ^"position", to, open_time * (1.0 - raised())) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:  # dropped: it bounces once on the sill
		_tween.tween_property(self, ^"position", to, close_time).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_tween.parallel().tween_callback(_slam).set_delay(close_time * FIRST_LANDING)
	_tween.tween_callback(func() -> void: moved.emit(up))


func _slam() -> void:
	Sfx.emit(&"gate_fall", global_position)
