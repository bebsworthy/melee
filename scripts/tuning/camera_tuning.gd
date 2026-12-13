## Third-person camera feel values. Defaults from docs/design/01-minimum-moveset.md §4
## and the research notes; live copy: data/tuning/camera_tuning.tres.
class_name CameraTuning
extends Resource

@export_group("Framing")
## Spring-arm length (m) and pivot height above the player's feet (m).
@export_range(1.5, 8.0, 0.05) var boom_length := 4.0
@export_range(0.8, 2.2, 0.01) var pivot_height := 1.6
## Vertical field of view (degrees).
@export_range(40.0, 90.0, 0.5) var fov := 60.0
## Pivot follow lag time constant (s); 0 = locked to the player.
@export_range(0.0, 0.5, 0.005) var follow_lag := 0.05
## Collision probe radius (m): keeps the camera this far from walls.
@export_range(0.05, 0.5, 0.01) var probe_radius := 0.25
## Pitch limits (degrees; negative = camera above the player looking down).
@export_range(-89.0, 0.0, 1.0) var pitch_min := -60.0
@export_range(0.0, 60.0, 1.0) var pitch_max := 35.0

@export_group("Look input")
@export_range(0.0, 0.5, 0.01) var look_inner_deadzone := 0.12
@export_range(0.5, 1.0, 0.01) var look_outer_deadzone := 0.95
## Response curve exponent (1 = linear; higher = finer near centre).
@export_range(1.0, 3.0, 0.05) var look_exponent := 1.8
## Full-tilt stick turn rates (degrees/s).
@export_range(60.0, 600.0, 5.0) var stick_yaw_speed := 220.0
@export_range(30.0, 400.0, 5.0) var stick_pitch_speed := 140.0
## Mouse: degrees per pixel.
@export_range(0.02, 0.5, 0.005) var mouse_sensitivity := 0.12
@export var invert_y := false

@export_group("Auto-recentre")
## Free camera (MEL-deya): with no look input for `auto_delay` s, the yaw
## drifts behind the moving player, at `auto_yaw_speed` deg/s when running
## sideways at run speed (less nearer ahead, and scaled by the pace).
@export var auto_recentre := true
@export_range(0.0, 5.0, 0.05) var auto_delay := 0.8
@export_range(0.0, 180.0, 1.0) var auto_yaw_speed := 50.0
## Time constant (s) the drift eases in and out with.
@export_range(0.01, 1.0, 0.01) var auto_ease := 0.25
## No drift within this angle (deg) of straight ahead, nor past `auto_back`
## (running at the camera).
@export_range(0.0, 30.0, 0.5) var auto_deadzone := 4.0
@export_range(95.0, 180.0, 1.0) var auto_back := 150.0

@export_group("Lock-on")
## Turn toward the target: time constant (s) and top speed (deg/s, so a target
## brushing past the player doesn't whip the camera round).
@export_range(0.01, 0.5, 0.005) var lock_turn_time := 0.1
@export_range(60.0, 1440.0, 10.0) var lock_max_turn_rate := 400.0
## Pitch: aims at the target's chest, plus this offset (deg, negative = look
## further down), within these limits.
@export_range(-40.0, 20.0, 1.0) var lock_pitch_offset := -12.0
@export_range(-60.0, 0.0, 1.0) var lock_pitch_min := -40.0
@export_range(-20.0, 30.0, 1.0) var lock_pitch_max := 5.0
## Lock press with nothing to lock: swing behind the player over this time (s).
@export_range(0.01, 0.5, 0.01) var recenter_time := 0.08
