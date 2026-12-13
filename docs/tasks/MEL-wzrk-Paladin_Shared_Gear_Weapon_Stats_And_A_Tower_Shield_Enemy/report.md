## Phase D: the paladin (2026-12-11)

Built to the spec, with three changes:

- `paladin_bash` has `block_stamina` 62, not 50: at 50 the guard regained enough between two bashes to hold the second.
- After a block it keeps the shield up for `counter_gap` before lowering it to swing. Without this, the second light mostly met a lowered guard and the counter rarely came.
- `backstep_chance` is 0: it doesn't back off after a swing.

Measured in the scripted run (`arena.tscn -- --smoke --only=gear`):

- The counter hits 0.67 s after the second block; a roll dodges it.
- The bash hits 0.50 s after it starts. Two take a full bar behind the heater shield (100 → 32 → broken), and the riposte follows.
- Sprinting round it reaches its back in about 2.3 s; circling locked on never gets more than 3° off its front.
- 12 heavies in the back kill it.

In a 60 s simulated fight, 8 of 10 three-light bursts into its shield were countered.

Frame time, windowed, vsync off, the paladin 3 m in front of the camera: 4.2 ms without it, 4.4 to 4.6 ms with it (108k → 235k triangles drawn, shadows included).


## Getting up: the charged-heavy loop (2026-12-11)

The playtest found that a charged heavy timed on the get-up floored all three enemies again and again. Boyd ruled out any immunity. Now the time on the floor varies (0.3 to 1.5 s), the knight and the paladin get up behind the shield, and the hollow usually rolls back 2.2 m.

Chance that a charged heavy at one fixed timing floors them again (30 falls per timing, 0.6 to 1.6 s after the fall): 100% before; now 7 to 17% on the hollow and 10 to 30% on the knight and the paladin.

## Three more playtests: turning, the back, the bash (2026-12-12 to 12-13)

Each playtest found a loop, and each fix is data that any enemy can turn on (spec §"The paladin", `docs/design/09-paladin-spec.md`):

- **It got up facing away and was backstabbed again.** Enemies now turn to face you while getting up (`wake_turn`).
- **Circling to its back, then backstabbing.** After 0.4 s with you at least 60° off its front and within 2.5 m, it turns and cuts (the back-check).
- **Strafing round it close, locked on.** Its swings went straight past. Now it aims ahead of you (`lead`), tracks twice as hard (`track_mult`) and turns again late in its recovery (`recover_turn`). In the scripted strafe, every swing lands, 2° off at the hit (30° before), and you never reach its back.
- **The shield bash cancelled its swings.** In one fight, 23 of its 59 swings were bashed and a heavy followed in the stagger. Now its shield stays up through each wind-up (`guard_windup`), a bash bounces off a tower shield (`GuardData.stops_bash`; you are thrown back and it counters), and armor shortens a bash's stagger (`ArmorRules.stagger`: 0.4 s on its plate, none once its swing is armored).

**Correction:** the "circling locked on never gets more than 3°" measured above was wrong. The scripted run steered the player the wrong way, so it spiralled instead of circling. Circling at 2 m actually gets to about 68° off its front.

**The last playtest** (about 13 minutes, knight fights included): you beat the paladin 5 times and it killed you twice. 7 of the 9 bashes on it bounced. Most of your damage came from parrying or blocking its swings and then landing a guard counter (29 times), plus 13 jump heavies.

**The combat log** now records what each of your hits did to the enemy (blocked, staggered, shrugged off; HP and stance lost) and, for every hit you take, your reaction, what you were doing, and the attacker's distance and angle. Each line starts with the game clock.
