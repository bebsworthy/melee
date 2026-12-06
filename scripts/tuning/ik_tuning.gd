## Foot IK and head look-at (Phase 12, data/tuning/ik_tuning.tres), shared by
## the player and the hollow (BodyIK).
class_name IkTuning
extends Resource

@export_group("Feet: ground")
## Rays start this far (m) above each animated foot and reach max_drop below
## the body's feet. Hits on surfaces steeper than max_slope (deg) are ignored.
@export_range(0.1, 1.5, 0.05) var ray_up := 0.5
@export_range(0.0, 1.0, 0.01) var max_drop := 0.40
@export_range(0.0, 1.0, 0.01) var max_raise := 0.35
@export_range(0.0, 89.0, 1.0) var max_slope := 50.0
## Ground differences under this (m) are taken as flat (no jitter).
@export_range(0.0, 0.05, 0.001) var dead_zone := 0.015
## Each foot's ground difference follows its target at this rate (1/s).
@export_range(1.0, 60.0, 0.5) var foot_rate := 25.0

@export_group("Feet: planted or swinging")
## A foot is planted under plant_height (m, ankle above the body's feet) and
## plant_speed (m/s); a swinging foot gets 1 - smoothstep(swing_low,
## swing_high, height) of its ground difference.
@export_range(0.0, 0.4, 0.005) var plant_height := 0.13
@export_range(0.0, 3.0, 0.05) var plant_speed := 0.4
@export_range(0.0, 0.5, 0.005) var swing_low := 0.12
@export_range(0.0, 0.6, 0.005) var swing_high := 0.25

@export_group("Feet: pelvis")
## The pelvis drops by the lower foot's difference, at most pelvis_max (m),
## following at pelvis_down (1/s) going down and pelvis_up going up.
@export_range(0.0, 0.6, 0.01) var pelvis_max := 0.35
@export_range(1.0, 60.0, 0.5) var pelvis_down := 15.0
@export_range(1.0, 60.0, 0.5) var pelvis_up := 10.0

@export_group("Feet: knees and ankles")
## Knee poles: this far (m) out along the animated knee's bend.
@export_range(0.1, 2.0, 0.05) var pole_distance := 0.7
## Feet tilt to the ground normal, at most tilt_max (deg), at tilt_rate (1/s).
@export_range(0.0, 60.0, 1.0) var tilt_max := 32.0
@export_range(1.0, 60.0, 0.5) var tilt_rate := 12.0

@export_group("Feet: fade")
## The feet weight rises over fade_in s (locomotion, strafing, planted
## actions) and falls over fade_out s (rolls, backsteps, falls, airborne,
## ragdoll); ActionData.foot_ik scales it per action.
@export_range(0.01, 1.0, 0.01) var feet_fade_in := 0.15
@export_range(0.01, 1.0, 0.01) var feet_fade_out := 0.08

@export_group("Head look-at")
## Full spans (deg) of yaw and pitch per bone (4.7 halves them), and each
## bone's share. The head finishes what the spine and neck leave.
@export_range(0.0, 180.0, 1.0) var spine_yaw := 40.0
@export_range(0.0, 180.0, 1.0) var spine_pitch := 20.0
@export_range(0.0, 1.0, 0.01) var spine_share := 0.35
@export_range(0.0, 180.0, 1.0) var neck_yaw := 60.0
@export_range(0.0, 180.0, 1.0) var neck_pitch := 40.0
@export_range(0.0, 1.0, 0.01) var neck_share := 0.5
@export_range(0.0, 240.0, 1.0) var head_yaw := 120.0
@export_range(0.0, 180.0, 1.0) var head_pitch := 70.0
## Below 1, the head eases into its limit (B-spline damping).
@export_range(0.0, 1.0, 0.01) var damp := 0.8
## The look target follows the lock point at target_rate (1/s); the modifiers
## blend over `duration` s when it jumps.
@export_range(1.0, 40.0, 0.5) var target_rate := 10.0
@export_range(0.0, 1.0, 0.01) var duration := 0.3
@export_range(0.01, 1.0, 0.01) var look_fade_in := 0.25
@export_range(0.01, 1.0, 0.01) var look_fade_out := 0.12
## Looking stops once the target has been outside the head's limits this long (s).
@export_range(0.0, 2.0, 0.05) var out_of_limits := 0.3
