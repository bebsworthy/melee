## One committed action (roll, backstep, sprint stop, attacks): the
## Souls "TAE" equivalent. Everything here is feel data, edited live in the
## tuning panel (F4) and saved to data/actions/*.tres.
##
## Time: windows and `duration` are in seconds of ACTION time (0 = the action
## started, scaled only by the player's local time scale), so they match the
## real-time numbers in docs/design/01-minimum-moveset.md whatever the clip's
## playback `speed`. The clip plays from `clip_start` at `speed`, then
## `clip_rec` (the recovery half of UAL attacks) from 0, at the same speed.
##
## A window is open while start <= t < end; end <= start means never.
class_name ActionData
extends Resource

enum Motion {
	ROOT_MOTION,  ## velocity from the clip's root track (scaled to `distance`)
	BRAKE,  ## keep the entry velocity and brake at `brake_decel` (skids)
}

enum Win { IFRAMES, CANCEL_TO_ROLL, CANCEL_TO_MOVE, ROTATION_FREE, HITBOX, CHAIN, HYPERARMOR,
	ATTACK_CANCEL, CHARGE }

enum Tier { LIGHT, HEAVY }

const WINDOW_NAMES := ["iframes", "cancel_roll", "cancel_move", "rotation_free", "hitbox", "chain",
	"hyperarmor", "attack_cancel", "charge"]

@export var id := &""

@export_group("Clip")
## Empty = no clip (locomotion keeps playing).
@export var clip := &""
@export_range(0.0, 3.0, 0.01) var clip_start := 0.0
## Played after `clip` ends (empty = none).
@export var clip_rec := &""
## Playback rate of the clip.
@export_range(0.1, 3.0, 0.05) var speed := 1.0
@export_range(0.0, 0.5, 0.01) var blend_in := 0.08
@export_range(0.0, 0.8, 0.01) var blend_out := 0.2

@export_group("Timing")
## The action ends (back to locomotion) at this action time (s).
@export_range(0.05, 3.0, 0.01) var duration := 0.7

@export_group("Motion")
@export var motion := Motion.ROOT_MOTION
## ROOT_MOTION: if > 0, root motion is scaled so the action travels this far
## (m) by `duration`; else `root_motion_scale` is used as is.
@export_range(0.0, 10.0, 0.05) var distance := 0.0
@export_range(0.0, 3.0, 0.01) var root_motion_scale := 1.0
## BRAKE: deceleration (m/s²).
@export_range(0.0, 60.0, 0.5) var brake_decel := 18.0
## Snap facing to the input direction at start (roll); otherwise keep facing.
@export var face_input := true
## Locked on, the warp may stretch root motion (up to lock_warp_max) to reach
## the target. Off (running attacks): it can only shorten it.
@export var warp_can_stretch := true
## Locked on, the striking distance the warp aims for (m, centre to centre);
## 0 = PlayerTuning.lock_attack_spacing (the sword's). The shield bash reaches
## less far.
@export_range(0.0, 3.0, 0.05) var lock_spacing := 0.0
## Locked on, the warp scales the root travel up to this action time (s);
## 0 = hitbox_start. For attacks that travel through their hit window (the
## shield bash connects during its dash).
@export_range(0.0, 3.0, 0.01) var warp_until := 0.0

@export_group("Stamina")
@export_range(0.0, 100.0, 1.0) var stamina_cost := 0.0
## No stamina regen while the action runs.
@export var regen_block := true
## The cost is the body moving (roll, backstep): × the held guard's
## `move_cost_scale` (`GuardData`, Phase 15: the shield is heavy).
@export var weight_cost := false

@export_group("Attack")
## Combo links: the action a light / heavy press goes to while CHAIN is open
## (or when this action ends). Empty = start of the chain (light_a / heavy_a).
@export var next_light := &""
@export var next_heavy := &""
## Context attacks: the action a light / heavy press starts while
## ATTACK_CANCEL is open (roll → roll_light). Empty = start of the chain.
@export var context_light := &""
@export var context_heavy := &""
@export_range(0.0, 200.0, 1.0) var damage := 0.0
@export var tier := Tier.LIGHT
## Stamina a guard loses blocking this attack (guard break when it runs out).
@export_range(0.0, 150.0, 1.0) var block_stamina := 0.0
## Stance (poise) damage dealt; a target's stance breaks at 0 (Phase 8).
@export_range(0.0, 100.0, 1.0) var stance_damage := 0.0
## A block of this attack costs the blocker × this stamina (the shield
## bash: 2, it bullies the guard).
@export_range(0.5, 4.0, 0.1) var guard_pressure := 1.0
## The hit line is the shield's face, not the weapon (the shield bash).
@export var strike_shield := false
## A hit staggers the target for this long (s), whatever its poise or
## hyperarmor (the shield bash: an opener for a follow-up light). 0 = the
## normal reaction.
@export_range(0.0, 2.0, 0.05) var stagger := 0.0
## Knocks a standing enemy down (charged heavy). Other heavies stagger it,
## so it stays on its feet and keeps taking stance damage.
@export var knockdown := false

@export_group("Charge")
## Holding the attack button through the CHARGE window slows the action to
## `charge_speed` (the windup stretches; hyperarmor). Reaching the window's
## end still held swaps in `charge_to` (same clip and timing, more damage);
## releasing earlier resumes this action from where it is. Empty = no charge.
@export var charge_to := &""
@export_range(0.05, 1.0, 0.05) var charge_speed := 0.2
## Enemies (Phase 16): a delayed swing holds its CHARGE window this much
## longer (s, random in delay_min..delay_max each swing; the clip slows in
## the window). 0 = the window runs at charge_speed.
@export_range(0.0, 2.0, 0.05) var delay_min := 0.0
@export_range(0.0, 2.0, 0.05) var delay_max := 0.0

@export_group("Air (jump, MEL-fmgw)")
## Runs airborne: no root motion; the body keeps its air velocity and falls
## (the jump's takeoff, the jump attacks). Touching down doesn't end it.
@export var air := false
## Jump attacks: the clip plays its wind-up normally up to `hang_at`, then
## runs at whatever rate (down to `hang_speed`, up to
## PlayerTuning.jump_attack_max_rate) brings it to `land_at` when the body
## touches down, so the strike meets the ground whatever the height.
## 0 = no hang.
@export_range(0.0, 3.0, 0.01) var hang_at := 0.0
@export_range(0.02, 1.0, 0.01) var hang_speed := 0.1
## Action time the body should land at (0 = hitbox_end).
@export_range(0.0, 3.0, 0.01) var land_at := 0.0

@export_group("Tracking (enemies)")
## Enemy swings turn toward their target fast while ROTATION_FREE is open (the
## opening pose), then at `track_speed` deg/s (the signal) until `track_until`,
## and not at all after: from the active frames through recovery, which is
## what lets a roll dodge and exposes the back. 0 = no slow tracking.
@export_range(0.0, 3.0, 0.01) var track_until := 0.0
@export_range(0.0, 720.0, 5.0) var track_speed := 0.0

@export_group("Foot IK")
## Foot IK weight while this action runs (Phase 12): 0 for rolls, backsteps
## and falls, where the feet leave the ground or the body lies on it.
@export_range(0.0, 1.0, 0.05) var foot_ik := 1.0

@export_group("Stance")
## Plays on the upper body over locomotion instead of owning the body (the
## weapon swaps, Phase 14): the legs keep their locomotion (run and sprint too).
@export var upper_body := false
## Weight of the stance's arm layer during this action (the shield arm at
## the side): 0 lets the clip move the arm (a guard break knocks it wide).
@export_range(0.0, 1.0, 0.05) var arm_hold := 1.0
## Weight of the stance's tuck pose during this action (`StanceData.tuck_clip`,
## the shield arm drawn in front: the roll).
@export_range(0.0, 1.0, 0.05) var arm_tuck := 0.0
## Weight of the held weapon's carry bend during this action
## (`WeaponData.carry_wrist`: the roll keeps the blade off the head).
@export_range(0.0, 1.0, 0.05) var carry := 0.0
## The action's own carry bend (hand local, euler deg), in place of the
## weapon's `carry_wrist` (zero: the weapon's): the sword-hand drink holds
## the blade down, not up behind the head.
@export var carry_wrist := Vector3.ZERO

@export_group("Effect")
## Action time (s) the action's effect happens (heal: the drink lands). An
## action interrupted before then has no effect.
@export_range(0.0, 3.0, 0.01) var effect_at := 0.0

@export_group("Windows (s from action start)")
@export_range(0.0, 3.0, 0.01) var iframes_start := 0.0
@export_range(0.0, 3.0, 0.01) var iframes_end := 0.0
@export_range(0.0, 3.0, 0.01) var cancel_roll_start := 0.0
@export_range(0.0, 3.0, 0.01) var cancel_roll_end := 0.0
@export_range(0.0, 3.0, 0.01) var cancel_move_start := 0.0
@export_range(0.0, 3.0, 0.01) var cancel_move_end := 0.0
@export_range(0.0, 3.0, 0.01) var rotation_free_start := 0.0
@export_range(0.0, 3.0, 0.01) var rotation_free_end := 0.0
@export_range(0.0, 3.0, 0.01) var hitbox_start := 0.0
@export_range(0.0, 3.0, 0.01) var hitbox_end := 0.0
## Attack presses go to next_light / next_heavy (or start a chain).
@export_range(0.0, 3.0, 0.01) var chain_start := 0.0
@export_range(0.0, 3.0, 0.01) var chain_end := 0.0
## Hits don't interrupt (Phase 6: flinch ignored, damage still taken).
@export_range(0.0, 3.0, 0.01) var hyperarmor_start := 0.0
@export_range(0.0, 3.0, 0.01) var hyperarmor_end := 0.0
## Attack presses start context_light / context_heavy (rolling / backstep
## attacks); unlike CHAIN, from an action that isn't an attack.
@export_range(0.0, 3.0, 0.01) var attack_cancel_start := 0.0
@export_range(0.0, 3.0, 0.01) var attack_cancel_end := 0.0
## Charge window (action time): see charge_to.
@export_range(0.0, 3.0, 0.01) var charge_start := 0.0
@export_range(0.0, 3.0, 0.01) var charge_end := 0.0

@export_group("Voice")
## The grunt it's done with (MEL-kpbc): the vocal event `vox_<voice>_<this>`
## of who does it (&"effort", &"heavy"; empty = silent). An attack's peaks at
## the hitbox (a critical's at `effect_at`), never during a held charge;
## anything else's starts with it.
@export var vocal := &""


## Every ActionData in `dir` (data/actions/ by default), by id.
static func load_dir(dir := "res://data/actions") -> Dictionary:
	var out := {}
	for f in ResourceLoader.list_directory(dir):
		if f.ends_with(".tres"):
			var a := load(dir.path_join(f)) as ActionData
			if a != null and a.id != &"":
				out[a.id] = a
	return out


func window(w: Win) -> Vector2:
	var n: String = WINDOW_NAMES[w]
	return Vector2(get(n + "_start"), get(n + "_end"))


func is_open(w: Win, t: float) -> bool:
	var r := window(w)
	return r.y > r.x and t >= r.x and t < r.y
