## Area the weapon sweep looks for (collision layer 4, "hurtbox"). Forwards
## hits to `actor.take_hit(ev)` (defaults to the parent).
class_name Hurtbox
extends Area3D

const LAYER := 1 << 3

signal hit_received(ev: HitEvent)

@export var actor: Node


func _ready() -> void:
	add_to_group(&"hurtbox")
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true
	if actor == null:
		actor = get_parent()


func receive(ev: HitEvent) -> void:
	ev.victim = actor as Node3D
	if actor != null and actor.has_method("take_hit"):
		actor.take_hit(ev)
	hit_received.emit(ev)
