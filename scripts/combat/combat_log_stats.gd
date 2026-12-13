## Counts from combat logs (CombatLog's text, logs/combat.log), for the
## frame-data sheet's "from play" tables: how often each of the player's
## attacks lands, and what each enemy swing does to the player.
## Lines read:
##   #12 light_a start ...                  a player attack
##   #12 light_a HIT Hollow at ...          ... that landed
##   #12 light_a MISS ...                   ... that missed
##   #12 light_a ended at ... before ...    ... cancelled before its hitbox
##   knight: swing hollow_lunge at 4.0 m    an enemy swing (HollowAI)
##   took hollow_lunge from Knight: BLOCKED 7 damage   (Player.take_hit)
##   parried by Knight
class_name CombatLogStats
extends RefCounted

const RESULTS := ["HIT", "BLOCKED", "GUARD_BREAK", "DEFLECTED", "CRIT"]

## id → {swings, hit, miss, cancelled}
var player := {}
## id → {swings, HIT, BLOCKED, GUARD_BREAK, DEFLECTED, CRIT, damage}
var enemy := {}
var parried := 0
var files := 0

var _re_stamp := RegEx.create_from_string("^\\[\\s*[\\d.]+\\] ")
var _re_attack := RegEx.create_from_string("^#\\d+ (\\S+) (start|HIT|MISS|ended)\\b")
var _re_swing := RegEx.create_from_string("^\\S+: swing (\\S+)")
var _re_took := RegEx.create_from_string("^took (\\S+) from \\S+: (\\S+) (\\d+(?:\\.\\d+)?) damage")


func add_text(text: String) -> void:
	files += 1
	for line in text.split("\n"):
		_add_line(line.strip_edges())


func _add_line(line: String) -> void:
	var s := _re_stamp.search(line)  # "[ 123.45] " (logs from 2026-12-13 on)
	if s != null:
		line = line.substr(s.get_end())
	var m := _re_attack.search(line)
	if m != null:
		var p := _player(m.get_string(1))
		match m.get_string(2):
			"start": p.swings += 1
			"HIT": p.hit += 1
			"MISS": p.miss += 1
			"ended": p.cancelled += 1
		return
	m = _re_swing.search(line)
	if m != null:
		_enemy(m.get_string(1)).swings += 1
		return
	m = _re_took.search(line)
	if m != null:
		var e := _enemy(m.get_string(1))
		var r := m.get_string(2)
		if r in RESULTS:
			e[r] += 1
		e.damage += m.get_string(3).to_float()
		return
	if line.begins_with("parried by "):
		parried += 1


## Swings that reached the player (hit, blocked, broke the guard, deflected).
static func taken(e: Dictionary) -> int:
	var n := 0
	for r in RESULTS:
		n += e[r]
	return n


func _player(id: String) -> Dictionary:
	if not player.has(id):
		player[id] = {"swings": 0, "hit": 0, "miss": 0, "cancelled": 0}
	return player[id]


func _enemy(id: String) -> Dictionary:
	if not enemy.has(id):
		enemy[id] = {"swings": 0, "damage": 0.0}
		for r in RESULTS:
			enemy[id][r] = 0
	return enemy[id]
