## The idle point of the locomotion blends (LocoBlend, StrafeBlend): two idle
## clips "a" and "b" mixed by a Blend2 "mix", so a stance change cross-fades
## the idle (Player.stance_blend) without rebuilding the blend spaces.
class_name IdleMix
extends RefCounted


static func make(stance: StanceData, mixer: AnimationMixer) -> AnimationNodeBlendTree:
	var bt := AnimationNodeBlendTree.new()
	bt.add_node("a", AnimationNodeAnimation.new())
	bt.add_node("b", AnimationNodeAnimation.new())
	bt.add_node("mix", AnimationNodeBlend2.new())
	bt.connect_node("mix", 0, "a")
	bt.connect_node("mix", 1, "b")
	bt.connect_node("output", 0, "mix")
	set_clip(bt, "a", stance, mixer)
	set_clip(bt, "b", stance, mixer)
	return bt


## Puts the stance's idle in slot "a" or "b" (ping-ponged if the stance says so).
static func set_clip(bt: AnimationNodeBlendTree, slot: String, stance: StanceData,
		mixer: AnimationMixer) -> void:
	var a := bt.get_node(slot) as AnimationNodeAnimation
	a.animation = stance.idle_clip
	a.use_custom_timeline = stance.idle_pingpong
	if stance.idle_pingpong and mixer.has_animation(stance.idle_clip):
		a.timeline_length = mixer.get_animation(stance.idle_clip).length
		a.stretch_time_scale = true
		a.loop_mode = Animation.LOOP_PINGPONG
