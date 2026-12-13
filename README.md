# Melee

A Souls-like melee combat prototype in Godot 4.7 (GDScript, Jolt physics). It aims at the feel of the genre's sword fighting: committed attacks, stamina, rolls, guarding and deflecting, criticals, and an enemy that fights back.

It is a prototype: a greybox arena, a mannequin, training dummies and one enemy. Feel values are data you can tune live in game.

## What's in it

- **Movement:** walk, run, sprint, turn and stop; a third-person camera; lock-on with strafing.
- **Attacks:**
  - a light chain and a heavy, with a charged version;
  - running, rolling and backstep attacks;
  - hitstop and hit reactions.
- **Loadouts and stances:** sword and shield, or the sword alone. The d-pad swaps the shield to your back and out again, and the stance follows: its own idle, guard and arm pose. The shield blocks all damage and parries, but it is heavy: rolls cost more and stamina comes back slower while it is in your hand. It also bashes, to break guards.
- **Defence:**
  - roll and backstep with i-frames, and stamina;
  - a guard, and a perfect guard (a deflect) that opens a guard counter;
  - stance (poise) breaks.
- **Criticals:** ripostes on a staggered enemy, and backstabs.
- **The hollow:** an enemy with spacing, attack selection, telegraphs, strafing and punish windows.
- **Sound and effects:** layered sounds coded by outcome (hit, block, deflect, guard break), weapon trails, sparks, blood and dust.
- **Body:** foot IK on stairs and slopes, a head look-at toward the lock target, and a death ragdoll.

## Run it

Install [Godot 4.7.2](https://godotengine.org/download) (on macOS: `brew install --cask godot`), then:

```bash
godot --path . res://scenes/arena/arena.tscn
```

The first run imports the assets, which takes a minute.

## Controls

| Action | Gamepad | Keyboard / mouse |
|---|---|---|
| Move / camera | left stick / right stick | WASD / mouse |
| Walk | | Alt (toggle) |
| Light attack | RB | left mouse |
| Heavy attack (hold to charge) | RT | F or Shift + left mouse |
| Roll (tap) / sprint (hold) | B | Space |
| Guard (tap just before a hit: deflect, or parry with the shield) | LB | right mouse |
| Shield bash (shield in hand) | LT | E or Shift + right mouse |
| Guard counter | RT right after a block or deflect | F |
| Lock on / switch target | R3 / flick the right stick | Q or middle mouse / mouse wheel |
| Heal | X | R |
| Shield in hand ↔ on your back | d-pad left | Left arrow |
| Right-hand weapon (one for now) | d-pad right | Right arrow |
| Riposte / backstab | RB on a staggered enemy in front / behind an enemy | left mouse |

Debug keys:
- F1 (or View): an overlay with the action timeline, input buffer, IK and AI state. H shows the controls help.
- F2: slow motion at 0.25×.
- F3: pause, and "." to step one frame while paused.
- F4 (or Menu): a tuning panel. "Save to data/" writes the values back.
- F5: turns the right dummy's attacks on and off.
- F6: forces the hollow's next act.
- F7: the input bar (top right, on by default): your last 6 presses, grey when they fired, yellow while buffered, red when rejected, with the reason. A press with no chip never reached the game. Every press is also logged to `logs/inputs.log`.
- F8: your gear: the knight set, the paladin set (longsword, tower shield), no armor.

## Tests

```bash
tools/run_tests.sh
```

This imports the project, runs each debug scene's scripted smoke check, and runs the gdUnit4 suites in `tests/`. Add `--no-private` to run it as a fresh clone would, without the git-ignored `assets/_private/` folder. Where `queue` (runqueue, a job queue for machines shared by several agents) is installed, each Godot run waits for room on the machine (`tools/q`); elsewhere they run directly.

## Docs

[docs/README.md](docs/README.md) indexes the research, the design (moveset, engine decision, implementation plan, specs) and the playtest logs. Contributor notes for the codebase are in [CLAUDE.md](CLAUDE.md).

## Licence and assets

The code and docs are [MIT](LICENSE). Everything in `assets/` is CC0, and so is everything else this repo needs to run:
- the animations and the mannequin are Quaternius's [Universal Animation Library](https://quaternius.com/) (Source editions);
- the recorded sounds are from [Kenney](https://kenney.nl/);
- the sword and shield are ours, built in code by `tools/make_sword.gd` and `tools/make_shield.gd`;
- the other sounds are synthesized by `tools/make_sfx.gd`.

The test framework, [gdUnit4](https://github.com/MikeSchulze/gdUnit4) in `addons/`, is MIT. Its licence files are next to it.
