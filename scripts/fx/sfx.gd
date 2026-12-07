## Pooled 3D sound players (Phase 11): `Sfx.emit(id, position)` plays one take
## of a library event (a random take and pitch) on its bus, through a
## VoicePool (per-event voice limit, priority stealing). A deflect ducks the
## other buses. The arena owns one (`Sfx.main`); without one, emit is a no-op.
class_name Sfx
extends Node3D

static var main: Sfx

const LIBRARY := "res://data/audio/sfx_library.tres"
## Private takes (git-ignored, prototype only, e.g. AI-generated clangs): an
## SfxLibrary whose events replace the library's events of the same id, used
## only when the file exists (a fresh clone plays the library's takes).
const PRIVATE := "res://assets/_private/sfx/sfx_private.tres"

## Loaded in _ready (a preload here keeps every take loaded wherever the
## script is parsed, the editor's import included).
@export var library: SfxLibrary
## The private overrides, if PRIVATE exists.
var overrides: SfxLibrary
var pool: VoicePool
var players: Array[AudioStreamPlayer3D] = []
## Plays per event id, sounds dropped (pool full) and the last plays
## ({frame, id}) for the smoke checks and F1.
var counts := {}
var dropped := 0
var recent: Array[Dictionary] = []
## Set by silence(): no more sounds (a scripted run about to quit).
var muted := false
var _duck_left := 0.0
var _ducked := false


func _enter_tree() -> void:
	main = self


func _exit_tree() -> void:
	if main == self:
		main = null
	silence()


## Stops every voice. Scripted runs call it a few frames before quitting: a
## sound still playing at quit keeps its playback (and takes) alive.
func silence() -> void:
	muted = true
	for p in players:
		p.stop()
		p.stream = null
	if pool != null:
		for i in pool.size:
			pool.voices[i] = {}


func _ready() -> void:
	if library == null:
		library = load(LIBRARY)
	if overrides == null and PrivateAssets.exists(PRIVATE):
		overrides = load(PRIVATE)
	pool = VoicePool.new(library.voices)
	for i in library.voices:
		var p := AudioStreamPlayer3D.new()
		p.name = "Voice%d" % i
		add_child(p)
		players.append(p)


static func emit(id: StringName, at: Vector3, own := false) -> void:
	if main != null:
		main.play(id, at, own)


## Plays a take of `id` at `at`; returns its voice (-1 if dropped).
func play(id: StringName, at: Vector3, own := false) -> int:
	if muted:
		return -1
	var e := event(id)
	if e == null or e.streams.is_empty():
		push_warning("Sfx: no takes for '%s'" % id)
		return -1
	var length := 0.0
	for s in e.streams:
		length = maxf(length, s.get_length())
	var i := pool.allocate(id, e.priority, e.max_voices, _now(), length * e.random_pitch)
	if i < 0:
		dropped += 1
		return -1
	var p := players[i]
	p.stop()
	p.stream = e.stream()
	p.volume_db = e.volume_db
	p.bus = e.bus if AudioServer.get_bus_index(e.bus) >= 0 else &"Master"
	p.panning_strength = library.own_panning if own else 1.0
	p.max_distance = e.max_distance
	p.global_position = at
	p.reset_physics_interpolation()
	p.play()
	counts[id] = counts.get(id, 0) + 1
	recent.append({"frame": Engine.get_physics_frames(), "id": id})
	if recent.size() > 64:
		recent.pop_front()
	if id == &"deflect":
		_duck_left = library.duck_time
		_set_duck(true)
	for l in e.layers:
		play(l, at, own)
	return i


## The event `id` plays: the private override if there is one, else the
## library's.
func event(id: StringName) -> SfxEvent:
	if overrides != null:
		var o := overrides.event(id)
		if o != null:
			return o
	return library.event(id)


## Stops voice `i` if it still plays one of `ids` (a whoosh cut by a hit).
func stop_voice(i: int, ids: Array) -> bool:
	if i < 0 or i >= players.size() or pool.voices[i].is_empty() or not pool.voices[i].id in ids:
		return false
	players[i].stop()
	pool.voices[i] = {}
	return true


## Plays of `id` on the current physics frame.
func played_now(id: StringName) -> int:
	var n := 0
	var f := Engine.get_physics_frames()
	for r in recent:
		if r.frame == f and r.id == id:
			n += 1
	return n


func _process(delta: float) -> void:
	if _duck_left > 0.0:
		_duck_left -= delta
		if _duck_left <= 0.0:
			_set_duck(false)


## Every bus but Master and Combat, down by duck_db (a deflect stands out).
func _set_duck(on: bool) -> void:
	if on == _ducked:
		return
	_ducked = on
	for b in AudioServer.bus_count:
		var n := AudioServer.get_bus_name(b)
		if n != &"Master" and n != &"Combat":
			AudioServer.set_bus_volume_db(b, AudioServer.get_bus_volume_db(b)
					+ (library.duck_db if on else -library.duck_db))


func readout() -> String:
	return "SFX voices %2d/%2d  dropped %d" % [pool.count(), pool.size, dropped]


func _now() -> float:
	return Time.get_ticks_usec() / 1e6
