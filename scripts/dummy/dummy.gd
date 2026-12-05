## Training dummy: the UAL mannequin standing idle, with a hurtbox, an HP
## readout above its head and hit reactions: flinch by side, knockdown on
## heavies (stays down, then kips up), death (stays down, then gets up with
## full HP). Every hit also jolts the upper body (HitJolt, procedural): away
## from the blow when standing, a crunch when lying on its back, where hits
## deal damage without a new clip. Hits during a get-up interrupt it. It never
## attacks. Hitstop freezes it like the player (its AnimationTree is advanced
## manually, the jolt holds).
##
## Reactions are a short queue of steps {clip, time}: each clip plays for
## `time` s (a non-looping clip holds its last frame), then the next one; an
## empty clip keeps the current pose. Knockdown and Death01 both end on the
## back, the start pose of KipUp and LayToIdle.
class_name TrainingDummy
extends CharacterBody3D

signal hit_taken(ev: HitEvent)

@export_range(1.0, 1000.0, 1.0) var max_hp := 200.0
@export var idle_clip := &"ual1/Idle"
@export_group("Reactions")
## Flinches by the side the hit came from.
@export var flinch_front := &"ual1/Hit_Chest"
@export var flinch_left := &"ual1/Hit_Shoulder_L"
@export var flinch_right := &"ual1/Hit_Shoulder_R"
## Heavy hits knock it down; it gets up with `knockdown_getup` after `down_time`.
@export var knockdown := &"ual2/Hit_Knockback"
@export var knockdown_getup := &"ual2/KipUp"
@export_range(0.0, 3.0, 0.05) var down_time := 0.6
@export var death := &"ual1/Death01"
## After `respawn_time` down, HP refills and it gets up with this.
@export var death_getup := &"ual2/LayToIdle"
@export_range(0.5, 10.0, 0.5) var respawn_time := 3.0
## Flinch blend-in (s); ~67 ms per the spec.
@export_range(0.0, 0.3, 0.005) var flinch_blend := 0.067
## Blend into a flinch from a get-up pose (further from standing than idle).
@export_range(0.0, 0.5, 0.01) var getup_interrupt_blend := 0.15
## Upper-body jolt per hit (rad): light / heavy, and the factor while lying.
@export_range(0.0, 1.0, 0.01) var jolt_light := 0.22
@export_range(0.0, 1.0, 0.01) var jolt_heavy := 0.4
@export_range(0.0, 3.0, 0.05) var jolt_lying := 1.2
## Blend between reaction steps and back to idle (s).
@export_range(0.0, 0.5, 0.01) var step_blend := 0.12
@export_range(1.0, 60.0, 0.5) var gravity := 20.0

@onready var model: CharacterModel = $Model
@onready var anim_tree: AnimationTree = $AnimationTree
@onready var label: Label3D = $HP

var hp := 0.0
var hits := 0
var last_damage := 0.0
## Remaining hitstop (s).
var hitstop := 0.0
## Clip of the current reaction step (&"" = idle).
var reaction := &""
var slots: AnimSlots
var _steps: Array[Dictionary] = []
var _step_t := 0.0
var _step_len := 0.0
var _on_step := Callable()
var jolt: HitJolt
var _chest := -1


func _ready() -> void:
	model.setup_mixer(anim_tree)
	model.sword.visible = false
	# Grey, so it doesn't read as a second player.
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.58, 0.62)
	mat.roughness = 0.8
	for m in model.find_children("*", "MeshInstance3D", true, false):
		if not model.sword.is_ancestor_of(m):
			(m as MeshInstance3D).material_override = mat
	jolt = HitJolt.new()
	model.skeleton.add_child(jolt)
	slots = AnimSlots.new(anim_tree)
	slots.set_locomotion(idle_clip, 0.0)
	add_to_group(&"lockable")
	_chest = model.skeleton.find_bone(&"spine_03")
	hp = max_hp
	_update_label()


func is_dead() -> bool:
	return hp <= 0.0


## Lock-on: a dead dummy can't be locked (an existing lock breaks).
func can_lock() -> bool:
	return not is_dead()


## Lock-on aim point: the chest, following the animation (falls with it).
func lock_point() -> Vector3:
	if _chest < 0:
		return global_position + Vector3.UP * 1.3
	var sk := model.skeleton
	return sk.global_transform * sk.get_bone_global_pose(_chest).origin


## Lying down or getting up (knockdown or death): hits still deal damage but
## don't restart the reaction.
func is_down() -> bool:
	return reaction in [knockdown, knockdown_getup, death, death_getup] or is_dead()


func take_hit(ev: HitEvent) -> void:
	var on_back := reaction == knockdown or reaction == death or is_dead()
	var angle := jolt_heavy if ev.tier == ActionData.Tier.HEAVY else jolt_light
	if on_back:
		jolt.kick(Vector3.UP, angle * jolt_lying)
	else:
		jolt.kick(ev.direction, angle)
	if is_dead():
		return
	hits += 1
	last_damage = ev.damage
	# On its back (knocked down, not yet getting up): hits keep it there (a
	# killing one too). Standing, flinching or mid get-up: a new reaction.
	var lying := reaction == knockdown
	var getting_up := reaction == knockdown_getup or reaction == death_getup
	var blend := getup_interrupt_blend if getting_up else flinch_blend
	hp = maxf(hp - ev.damage, 0.0)
	if is_dead():
		if lying:
			_play_steps([{"clip": &"", "time": respawn_time}, _death_getup_step()])
		else:
			_play_steps([{"clip": death, "time": _len(death) + respawn_time}, _death_getup_step()],
					0.1)
	elif lying:
		pass
	elif ev.tier == ActionData.Tier.HEAVY:
		_play_steps([{"clip": knockdown, "time": _len(knockdown) + down_time},
			{"clip": knockdown_getup, "time": _len(knockdown_getup)}], blend)
	else:
		var clip := _flinch_for(ev.direction)
		_play_steps([{"clip": clip, "time": _len(clip) - 0.15}], blend)
	_update_label()
	hit_taken.emit(ev)


## One-line state for the combat log.
func debug_state() -> String:
	return "hp %d, %s%s" % [roundi(hp), reaction if reaction != &"" else &"idle",
		", hitstop" if hitstop > 0.0 else ""]


func apply_hitstop(seconds: float) -> void:
	hitstop = maxf(hitstop, seconds)


## Restores HP and returns to idle at once.
func reset() -> void:
	_refill()
	_steps.clear()
	reaction = &""
	hitstop = 0.0
	slots.to_locomotion(0.3)


func _physics_process(delta: float) -> void:
	if is_on_floor():
		velocity = Vector3.ZERO
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	jolt.paused = hitstop > 0.0
	if hitstop > 0.0:
		hitstop -= delta
		return
	if reaction != &"" or not _steps.is_empty() or _step_len > 0.0:
		_step_t += delta
		if _step_t >= _step_len:
			_next_step(step_blend)
	anim_tree.advance(delta)


func _death_getup_step() -> Dictionary:
	return {"clip": death_getup, "time": _len(death_getup), "on_start": _refill}


func _refill() -> void:
	hp = max_hp
	hits = 0
	last_damage = 0.0
	_update_label()


func _play_steps(steps: Array[Dictionary], blend := 0.12) -> void:
	_steps = steps
	_next_step(blend)


func _next_step(blend: float) -> void:
	if _steps.is_empty():
		reaction = &""
		_step_len = 0.0
		slots.to_locomotion(step_blend)
		return
	var step: Dictionary = _steps.pop_front()
	_step_t = 0.0
	_step_len = step.time
	var clip: StringName = step.clip
	if clip != &"":
		if not anim_tree.has_animation(clip):
			clip = flinch_front
		reaction = clip
		slots.play_action(clip, blend)
	if step.has("on_start"):
		(step.on_start as Callable).call()


func _len(clip: StringName) -> float:
	return anim_tree.get_animation(clip).length if anim_tree.has_animation(clip) else 0.5


## Flinch clip by the side the hit came from: `dir` is attacker → dummy (world).
func _flinch_for(dir: Vector3) -> StringName:
	var local := global_basis.inverse() * dir
	# Facing +Z: a hit coming from the front pushes toward -Z; pushed toward +X
	# (its left) means struck on its right side.
	if absf(local.x) > absf(local.z):
		return flinch_right if local.x > 0.0 else flinch_left
	return flinch_front


func _update_label() -> void:
	if label == null:
		return
	var text := "HP %d / %d" % [roundi(hp), roundi(max_hp)]
	if is_dead():
		text += "\nDOWN"
	elif last_damage > 0.0:
		text += "\n-%d  (%d hits)" % [roundi(last_damage), hits]
	label.text = text
