## Code-built AnimationTree with a locomotion input and two ping-pong action slots.
##
##   loco (Animation or any root node, e.g. a speed blend space) ──┐
##   slot_a (Animation) → seek_a (TimeSeek) → speed_a (TimeScale) ──┼─► xfade (Transition) → output
##   slot_b (Animation) → seek_b (TimeSeek) → speed_b (TimeScale) ──┘
##
## play_action() loads the clip into whichever slot is idle and cross-fades to it,
## so any action can blend into any other (light A → light B → light A ...)
## without a hand-built state graph. The tree is advanced manually by the owner.
##
## add_layer() puts a filtered Blend2 over the result (e.g. an upper-body
## guard pose): one clip whose time the owner sets each tick (set_layer).
class_name AnimSlots
extends RefCounted

const LOCO := "loco"
const SLOTS := ["a", "b"]

var tree: AnimationTree
var _root: AnimationNodeBlendTree
var _xfade: AnimationNodeTransition
var _active := LOCO  # "loco", "a" or "b"
var _clip := ""
## Node feeding the output (layers stack on top of it).
var _out := "xfade"


## `loco_node`: the locomotion input; defaults to a single AnimationNodeAnimation
## driven by set_locomotion(). Pass a blend space for speed-blended locomotion
## and drive it with set_loco_blend().
func _init(p_tree: AnimationTree, loco_node: AnimationRootNode = null) -> void:
	tree = p_tree
	_root = AnimationNodeBlendTree.new()
	_xfade = AnimationNodeTransition.new()
	_xfade.input_count = 3
	_xfade.set_input_name(0, LOCO)
	_xfade.set_input_name(1, "a")
	_xfade.set_input_name(2, "b")
	_xfade.allow_transition_to_self = true
	for i in 3:
		_xfade.set_input_reset(i, true)
	_root.add_node("xfade", _xfade)
	_root.add_node(LOCO, loco_node if loco_node != null else AnimationNodeAnimation.new())
	_root.connect_node("xfade", 0, LOCO)
	for i in SLOTS.size():
		var s: String = SLOTS[i]
		_root.add_node("slot_" + s, AnimationNodeAnimation.new())
		_root.add_node("seek_" + s, AnimationNodeTimeSeek.new())
		_root.add_node("speed_" + s, AnimationNodeTimeScale.new())
		_root.connect_node("seek_" + s, 0, "slot_" + s)
		_root.connect_node("speed_" + s, 0, "seek_" + s)
		_root.connect_node("xfade", i + 1, "speed_" + s)
	_root.connect_node("output", 0, "xfade")
	tree.tree_root = _root
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true


## Adds layer `name` over everything so far: `clip`, frozen at the time given
## to set_layer(), blended over the tracks in `filters` (NodePaths as in the
## clips, e.g. "Armature/Skeleton3D:spine_02").
func add_layer(name: String, clip: StringName, filters: Array) -> void:
	var anim := AnimationNodeAnimation.new()
	anim.animation = clip
	_root.add_node(name + "_anim", anim)
	_root.add_node(name + "_seek", AnimationNodeTimeSeek.new())
	_root.add_node(name + "_hold", AnimationNodeTimeScale.new())
	_root.connect_node(name + "_seek", 0, name + "_anim")
	_root.connect_node(name + "_hold", 0, name + "_seek")
	var blend := AnimationNodeBlend2.new()
	blend.filter_enabled = true
	for f in filters:
		blend.set_filter_path(f, true)
	blend.set_meta(&"filters", filters)
	_root.add_node(name, blend)
	_root.disconnect_node("output", 0)
	_root.connect_node(name, 0, _out)
	_root.connect_node(name, 1, name + "_hold")
	_root.connect_node("output", 0, name)
	_out = name
	tree.set("parameters/%s_hold/scale" % name, 0.0)
	tree.set("parameters/%s/blend_amount" % name, 0.0)


## Changes a layer's clip.
func set_layer_clip(name: String, clip: StringName) -> void:
	(_root.get_node(name + "_anim") as AnimationNodeAnimation).animation = clip


## Replaces a layer's bone filter (track paths, as in add_layer).
func set_layer_filters(name: String, filters: Array) -> void:
	var blend := _root.get_node(name) as AnimationNodeBlend2
	for f in blend.get_meta(&"filters", []):
		blend.set_filter_path(f, false)
	for f in filters:
		blend.set_filter_path(f, true)
	blend.set_meta(&"filters", filters)


func layer_clip(name: String) -> StringName:
	return (_root.get_node(name + "_anim") as AnimationNodeAnimation).animation


## Layer weight (0..1) and the clip time it shows.
func set_layer(name: String, weight: float, time: float) -> void:
	tree.set("parameters/%s/blend_amount" % name, weight)
	if weight > 0.0:
		tree.set("parameters/%s_seek/seek_request" % name, time)


## Single-clip locomotion (default loco node only).
func set_locomotion(clip: StringName, fade := 0.2) -> void:
	(_root.get_node(LOCO) as AnimationNodeAnimation).animation = clip
	_request(LOCO, fade)
	_clip = clip


## Cross-fades back to the locomotion input (whatever node it is).
func to_locomotion(fade := 0.2) -> void:
	_request(LOCO, fade)
	_clip = LOCO


## Blend position of a blend-space locomotion node (float for 1D, Vector2 for 2D).
func set_loco_blend(value: Variant) -> void:
	tree.set("parameters/%s/blend_position" % LOCO, value)


func loco_node() -> AnimationRootNode:
	return _root.get_node(LOCO)


## `from`: clip time to start at (s).
func play_action(clip: StringName, fade := 0.05, speed := 1.0, from := 0.0) -> void:
	var slot: String = "b" if _active == "a" else "a"
	(_root.get_node("slot_" + slot) as AnimationNodeAnimation).animation = clip
	tree.set("parameters/speed_%s/scale" % slot, speed)
	tree.set("parameters/seek_%s/seek_request" % slot, from)
	_request(slot, fade)
	_clip = clip


func set_action_speed(speed: float) -> void:
	if _active != LOCO:
		tree.set("parameters/speed_%s/scale" % _active, speed)


## Playback position (seconds, clip time) of the current action slot.
## NOTE (Phase 1 spike): this lags one tick after play_action() — it still reports the
## slot's previous clip time until the next advance(). Gameplay timing (windows, chains)
## must use the action runner's own clock; use this only for debug display.
func action_time() -> float:
	if _active == LOCO:
		return 0.0
	return tree.get("parameters/slot_%s/current_position" % _active)


func action_length() -> float:
	if _active == LOCO:
		return 0.0
	return tree.get("parameters/slot_%s/current_length" % _active)


func current_clip() -> String:
	return _clip


func is_in_action() -> bool:
	return _active != LOCO


func _request(input: String, fade: float) -> void:
	_xfade.xfade_time = fade
	tree.set("parameters/xfade/transition_request", input)
	_active = input
