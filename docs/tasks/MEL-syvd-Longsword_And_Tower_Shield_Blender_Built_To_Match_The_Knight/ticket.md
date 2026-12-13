---
id: MEL-syvd

title: 'Longsword and tower shield, Blender-built to match the knight'

status: done
closed: 2026-12-10T07:19:55Z
status_changed: 2026-12-10T07:19:55Z

theme:

release:

created: 2026-12-10T06:43:31Z

blocks: []

related: []

parent:

rank:
---

# Description

A second sword and shield for the loadout system: a longsword and a tower shield, generated in Blender on the knight armor pipeline (`tools/blender/weapons/`, the knight's aged Steel / DarkSteel / Gilt / Etched shaders, baked to 1024px maps) instead of the Godot MeshKit route, exported to `assets/weapons/*.glb` with the same sockets and grip spaces as the arming sword / heater shield so the fitted grip transforms carry over. WeaponData in `data/weapons/longsword.tres` and `tower_shield.tres`; the tower shield has its own GuardData (stability 0.62, no parry, move cost ×1.35). Working file `blend/weapons.blend` (uncommitted).
