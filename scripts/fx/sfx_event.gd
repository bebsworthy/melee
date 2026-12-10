## One sound event of the SfxLibrary (Phase 11): its takes, played through an
## AudioStreamRandomizer (a random take and pitch each time), on a bus, with
## a priority and a voice limit for the pooled players (Sfx).
class_name SfxEvent
extends Resource

@export var id := &""
## The takes (4–8 per event).
@export var streams: Array[AudioStream] = []
@export_range(-40.0, 12.0, 0.5) var volume_db := 0.0
## AudioStreamRandomizer.random_pitch: 1.1 = ±10%.
@export_range(1.0, 2.0, 0.01) var random_pitch := 1.1
@export var bus := &"Combat"
## Higher steals voices from lower: deflect 7, guard break 6, player hurt and
## death cries 5, hit 4, block and hurt cries 3, grunt 2, swing 1, foley 0.
@export_range(0, 9, 1) var priority := 0
## At most this many voices of this event at once (the oldest is cut).
@export_range(1, 8, 1) var max_voices := 3
## Where the sound peaks in its takes (s): a whoosh is started this early so
## it peaks at the blade's fastest frame.
@export_range(0.0, 1.0, 0.01) var peak := 0.0
@export_range(1.0, 100.0, 1.0) var max_distance := 40.0
## Other events played with this one, at the same place (a blade scrape
## under a deflect).
@export var layers: Array[StringName] = []

var _random: AudioStreamRandomizer


## The randomizer over the takes (rebuilt when F4 changes the pitch range).
func stream() -> AudioStream:
	if _random == null or _random.streams_count != streams.size():
		_random = AudioStreamRandomizer.new()
		for s in streams:
			_random.add_stream(-1, s)
	_random.random_pitch = random_pitch
	return _random
