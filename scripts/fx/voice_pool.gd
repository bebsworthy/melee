## Voice allocation for the pooled sound players (Sfx), pure (unit-tested).
## A new sound takes a free voice; past its event's max_voices it replaces
## that event's oldest voice; with every voice busy it steals the oldest of
## the lowest priority at or below its own, else it is dropped (-1).
class_name VoicePool
extends RefCounted

var size := 0
## Per voice: {id, priority, start, end} or {} when free.
var voices: Array[Dictionary] = []


func _init(p_size: int) -> void:
	size = p_size
	voices.resize(size)
	for i in size:
		voices[i] = {}


## Frees voices whose sound ended by `now`.
func tick(now: float) -> void:
	for i in size:
		if not voices[i].is_empty() and voices[i].end <= now:
			voices[i] = {}


## A voice for a sound of `id` (`length` s), or -1 if dropped.
func allocate(id: StringName, priority: int, max_voices: int, now: float, length: float) -> int:
	tick(now)
	var i := -1
	if count(id) >= max_voices:
		i = _oldest(func(v: Dictionary) -> bool: return v.id == id)
	if i < 0:
		i = voices.find({})
	if i < 0:
		var low := 1 << 30
		for v in voices:
			low = mini(low, v.priority)
		if low <= priority:
			i = _oldest(func(v: Dictionary) -> bool: return v.priority == low)
	if i >= 0:
		voices[i] = {"id": id, "priority": priority, "start": now, "end": now + length}
	return i


func count(id: StringName = &"") -> int:
	var n := 0
	for v in voices:
		if not v.is_empty() and (id == &"" or v.id == id):
			n += 1
	return n


func _oldest(match_fn: Callable) -> int:
	var best := -1
	for i in size:
		var v: Dictionary = voices[i]
		if not v.is_empty() and match_fn.call(v) and (best < 0 or v.start < voices[best].start):
			best = i
	return best
