## Critical attacks (Phase 9): riposte and backstab checks, the sync into
## position and the bonus on open targets. Spec: docs/design/06-m2-spec.md §3.
## Live copy data/tuning/crit_tuning.tres (tuning panel, F4). Damage and
## timing are on data/actions/{riposte,backstab}.tres.
class_name CritTuning
extends Resource

@export_group("Riposte (needs crit_open)")
## Centre to centre (m).
@export_range(0.5, 5.0, 0.05) var riposte_range := 2.0
## The player must stand within this angle (deg) of the victim's front.
@export_range(5.0, 180.0, 1.0) var riposte_front_angle := 50.0

@export_group("Backstab")
@export_range(0.5, 5.0, 0.05) var backstab_range := 1.5
## The player must stand within this angle (deg) of the victim's back (DS1: 60).
@export_range(5.0, 180.0, 1.0) var backstab_back_angle := 60.0

@export_group("Both")
## The player must face the victim within this angle (deg).
@export_range(5.0, 180.0, 1.0) var facing_angle := 45.0
## Max height difference (m).
@export_range(0.05, 2.0, 0.05) var height_band := 0.5
## Line of sight: a sphere of this radius (m) cast chest to chest must hit no wall.
@export_range(0.0, 0.5, 0.01) var los_radius := 0.2

@export_group("Sync")
## The attacker slides to its spot against the victim over this time (s).
@export_range(0.0, 0.5, 0.01) var sync_time := 0.15
## Where the attacker ends up: this far (m) in front of the victim (riposte)
## or behind it (backstab), facing it.
@export_range(0.3, 2.0, 0.05) var riposte_offset := 0.95
@export_range(0.3, 2.0, 0.05) var backstab_offset := 0.85

@export_group("Open target")
## Normal hits on a crit_open target (staggered by a deflect or a stance
## break) deal this much more damage (DS1 parry bonus: 1.4).
@export_range(1.0, 3.0, 0.05) var open_bonus := 1.4
