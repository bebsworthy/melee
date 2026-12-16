## Generates the combat sounds (Phase 11) as WAV takes in assets/audio/sfx/,
## and data/audio/sfx_library.tres if it doesn't exist yet (--library rewrites
## it). Synthesized, so they're ours (CC0). Events in RECORDED use Kenney
## recordings instead (CC0, copied in by tools/import_kenney.sh); the vox_*
## events play recorded voices (CC0, tools/import_voices.sh).
##   godot --headless --path . -s res://tools/make_sfx.gd [-- --library]
## Then import (godot --headless --path . --import) before using them.
##
## Each synthesized sound is layers that start together (a transient, a
## body, an optional falling sub, a short tail).
extends SceneTree

const RATE := 44100
const OUT := "res://assets/audio/sfx/"
const LIB := "res://data/audio/sfx_library.tres"
## Where the whooshes peak (s): SfxEvent.peak.
const WHOOSH_PEAK := 0.14

## id: [synthesized takes, volume_db, random_pitch, bus, priority, max_voices, peak]
const EVENTS := {
	&"hit_flesh": [6, -3.0, 1.1, &"Combat", 4, 3, 0.0],
	&"hit_heavy": [5, -1.0, 1.1, &"Combat", 4, 3, 0.0],
	&"hurt": [5, -2.0, 1.1, &"Combat", 5, 2, 0.0],
	&"block": [0, -4.0, 1.1, &"Combat", 3, 3, 0.0],
	&"deflect": [0, 0.0, 1.05, &"Combat", 7, 2, 0.0],
	&"deflect_scrape": [0, -6.0, 1.08, &"Combat", 7, 2, 0.0],
	&"block_shield": [0, -2.0, 1.1, &"Combat", 3, 3, 0.0],
	&"parry": [0, -1.0, 1.05, &"Combat", 7, 2, 0.0],
	&"guard_break": [0, 0.0, 1.1, &"Combat", 6, 2, 0.0],
	&"guard_break_boom": [4, -3.0, 1.1, &"Combat", 6, 2, 0.0],
	&"swing": [6, -12.0, 1.1, &"Combat", 1, 3, WHOOSH_PEAK],
	&"swing_heavy": [4, -9.0, 1.1, &"Combat", 1, 3, WHOOSH_PEAK],
	&"footstep": [0, -18.0, 1.1, &"Foley", 0, 4, 0.0],
	&"roll": [0, -10.0, 1.1, &"Foley", 0, 2, 0.0],
	&"roll_thud": [0, -14.0, 1.1, &"Foley", 0, 2, 0.0],
	&"body_fall": [5, -6.0, 1.1, &"Foley", 0, 2, 0.0],
	&"heal": [3, -9.0, 1.05, &"Foley", 2, 1, 0.0],
	# The trial arena's gates (MEL-emhh).
	&"gate_rise": [0, -8.0, 1.04, &"Foley", 3, 2, 0.0],
	&"gate_fall": [0, -4.0, 1.04, &"Foley", 4, 2, 0.0],
	# Voices (MEL-kpbc): vox_<ActorFx's actor.voice>_<ActionData.vocal, hurt, death>.
	&"vox_player_effort": [0, -15.0, 1.06, &"Voice", 2, 1, 0.0],
	&"vox_player_hurt": [0, -7.0, 1.06, &"Voice", 3, 1, 0.0],
	&"vox_player_death": [0, -6.0, 1.04, &"Voice", 5, 1, 0.0],
	&"vox_hollow_heavy": [0, -9.0, 1.08, &"Voice", 2, 2, 0.1],
	&"vox_hollow_hurt": [0, -9.0, 1.08, &"Voice", 3, 2, 0.0],
	&"vox_hollow_death": [0, -7.0, 1.05, &"Voice", 5, 2, 0.0],
	&"vox_knight_heavy": [0, -11.0, 1.06, &"Voice", 2, 2, 0.14],
	&"vox_knight_hurt": [0, -9.0, 1.06, &"Voice", 3, 2, 0.0],
	&"vox_knight_death": [0, -9.0, 1.04, &"Voice", 5, 2, 0.0],
}

const KENNEY := "res://assets/audio/kenney/"
## Voice takes (tools/import_voices.sh): every <event>_<n>.wav in here.
const VOICE := "res://assets/audio/voice/"
## Recorded takes (file names in KENNEY) for events that have no synthesized ones.
const RECORDED := {
	&"block": ["impactMetal_medium_000", "impactMetal_medium_001", "impactMetal_medium_002", "impactMetal_medium_003", "impactMetal_medium_004"],
	&"deflect": ["impactMetal_light_000", "impactMetal_light_001", "impactMetal_light_002", "impactMetal_light_003", "impactMetal_light_004"],
	&"deflect_scrape": ["drawKnife1", "drawKnife2", "drawKnife3"],
	# The shield (Phase 15): a wooden board with a steel rim.
	&"block_shield": ["impactWood_heavy_000", "impactWood_heavy_001", "impactWood_heavy_002", "impactWood_heavy_003", "impactWood_heavy_004"],
	&"parry": ["impactPlate_heavy_000", "impactPlate_heavy_001", "impactPlate_heavy_002", "impactPlate_heavy_003", "impactPlate_heavy_004"],
	&"guard_break": ["impactMetal_heavy_000", "impactMetal_heavy_001", "impactMetal_heavy_002", "impactMetal_heavy_003", "impactMetal_heavy_004"],
	&"footstep": ["footstep_concrete_000", "footstep_concrete_001", "footstep_concrete_002", "footstep_concrete_003", "footstep_concrete_004"],
	&"roll": ["cloth1", "cloth2", "cloth3", "cloth4", "clothBelt", "clothBelt2"],
	# Better ones (Woosh) are in assets/_private/ when present.
	&"gate_rise": ["creak1", "creak2", "creak3"],
	&"gate_fall": ["impactMetal_heavy_000", "impactMetal_heavy_001", "impactMetal_heavy_002", "impactMetal_heavy_003", "impactMetal_heavy_004"],
	&"roll_thud": ["impactSoft_medium_000", "impactSoft_medium_001", "impactSoft_medium_002", "impactSoft_medium_003", "impactSoft_medium_004"],
}

## Events played with another (SfxEvent.layers): the blade scraping off under
## a deflect, a boom and rattle under the guard break's clang, a body thud
## under the roll's cloth, the board's thud under a parry's rim ring.
const LAYERS := {
	&"roll": [&"roll_thud"],
	&"deflect": [&"deflect_scrape"],
	&"parry": [&"block_shield"],
	&"guard_break": [&"guard_break_boom"],
	&"gate_fall": [&"guard_break_boom"],
}

var rng := RandomNumberGenerator.new()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var files := 0
	for id: StringName in EVENTS:
		rng.seed = hash(id)  # each event's own seed: reworking one leaves the others alone
		for i in int(EVENTS[id][0]):
			_save("%s_%d" % [id, i], _make(id))
			files += 1
	var lib_written := false
	if "--library" in OS.get_cmdline_user_args() or not FileAccess.file_exists(LIB):
		_write_library()
		lib_written = true
	print("make_sfx: %d takes in %s%s" % [files, OUT, ", library written" if lib_written else ""])
	quit()


func _make(id: StringName) -> PackedFloat32Array:
	match id:
		&"hit_flesh": return _hit(false)
		&"hit_heavy": return _hit(true)
		&"hurt": return _hurt()
		&"guard_break_boom": return _boom()
		&"swing": return _whoosh(false)
		&"swing_heavy": return _whoosh(true)
		&"body_fall": return _body_fall()
		&"heal": return _heal()
	return PackedFloat32Array()


# --- recipes ---------------------------------------------------------------------

## Wet thud: a click, a falling low sine, lowpassed noise, a squelch, a tail;
## heavy adds a falling sub and weight. (Playtest 10: better than Kenney's
## punches, which sounded like a drum.)
func _hit(heavy: bool) -> PackedFloat32Array:
	var b := _buf(0.6 if heavy else 0.35)
	_add(b, _mul(_hp(_noise(0.02), 2500.0), _env(0.02, 0.0005, 0.005)), 0.0, 0.5)
	if heavy:
		_add(b, _sweep(0.4, rng.randf_range(120, 140), 48.0, 0.05, 0.15), 0.0, 1.0)
		_add(b, _sweep(0.5, 80.0, 30.0, 0.12, 0.25), 0.0, 0.8)
	else:
		_add(b, _sweep(0.25, rng.randf_range(150, 180), 72.0, 0.03, 0.08), 0.0, 0.9)
	_add(b, _mul(_lp(_noise(0.2), rng.randf_range(900, 1300)), _env(0.2, 0.002, 0.07 if heavy else 0.045)), 0.0, 0.9)
	var sq := _mul(_bp(_noise(0.2), rng.randf_range(650, 1100), 3.0), _env(0.2, 0.004, 0.07))
	_add(b, _am(sq, rng.randf_range(30, 45), 0.5), 0.005, 0.6)
	_add(b, _mul(_lp(_noise(0.3), 400.0), _env(0.3, 0.01, 0.1)), 0.02, 0.15)
	return _finish(b)


## The player hit: a flesh hit with a breathy grunt-like formant burst.
func _hurt() -> PackedFloat32Array:
	var b := _hit(false)
	var v := _bp(_noise(0.3), rng.randf_range(450, 650), 4.0)
	v = _mul(_add_ret(v, _bp(_noise(0.3), rng.randf_range(1100, 1400), 5.0), 0.6), _env(0.3, 0.03, 0.09))
	_add(b, v, 0.03, 0.5)
	return _finish(b)


## Under the guard break's clang: a low boom and a rattle.
func _boom() -> PackedFloat32Array:
	var b := _buf(1.2)
	_add(b, _sweep(0.9, 95.0, 32.0, 0.1, 0.4), 0.0, 1.0)
	_add(b, _mul(_lp(_noise(0.6), 250.0), _env(0.6, 0.005, 0.22)), 0.0, 0.7)
	var rattle := _mul(_bp(_noise(0.6), 2800.0, 4.0), _env(0.6, 0.01, 0.3))
	_add(b, _pulses(rattle, rng.randf_range(20, 28)), 0.03, 0.45)
	return _finish(b)


## Whoosh: noise through a band-pass that sweeps up to WHOOSH_PEAK and back.
func _whoosh(heavy: bool) -> PackedFloat32Array:
	var dur := 0.6 if heavy else 0.4
	var n := int(dur * RATE)
	var src := _noise(dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var lo := 200.0 if heavy else rng.randf_range(320, 420)
	var hi := 900.0 if heavy else rng.randf_range(1300, 1700)
	var decay := 0.11 if heavy else 0.07
	var f1 := _Biquad.new()
	var f2 := _Biquad.new()
	for i in n:
		var t := float(i) / RATE
		var bell := exp(-pow((t - WHOOSH_PEAK) / (0.09 if heavy else 0.06), 2.0))
		if i % 32 == 0:
			var fc := lo + (hi - lo) * bell
			f1.bandpass(fc, 1.2)
			f2.bandpass(fc * 2.2, 2.0)
		var env := pow(t / WHOOSH_PEAK, 2.0) if t < WHOOSH_PEAK else exp(-(t - WHOOSH_PEAK) / decay)
		out[i] = (f1.run(src[i]) + 0.3 * f2.run(src[i])) * env
	return _finish(out)


## A heavy thud, a bounce and a little gear rattle.
func _body_fall() -> PackedFloat32Array:
	var b := _buf(0.75)
	_add(b, _sweep(0.4, rng.randf_range(80, 95), 38.0, 0.05, 0.12), 0.0, 1.0)
	_add(b, _mul(_lp(_noise(0.2), 600.0), _env(0.2, 0.002, 0.07)), 0.0, 0.8)
	_add(b, _sweep(0.2, 90.0, 50.0, 0.03, 0.05), rng.randf_range(0.1, 0.15), 0.4)
	_add(b, _pulses(_mul(_bp(_noise(0.3), 2500.0, 3.0), _env(0.3, 0.005, 0.12)), 24.0), 0.01, 0.2)
	return _finish(b)


## Three gulps, then a soft rising chime.
func _heal() -> PackedFloat32Array:
	var b := _buf(1.3)
	for k in 3:
		var at := 0.27 * k + rng.randf_range(0.0, 0.03)
		_add(b, _sweep(0.12, rng.randf_range(300, 340), 180.0, 0.03, 0.05), at, 0.5)
		_add(b, _mul(_bp(_noise(0.1), 500.0, 3.0), _env(0.1, 0.005, 0.05)), at, 0.5)
	var n := int(1.0 * RATE)
	var chime := PackedFloat32Array()
	chime.resize(n)
	var ph := 0.0
	for i in n:
		var t := float(i) / RATE
		ph += TAU * 660.0 * pow(2.0, t * 0.6) / RATE
		var env := minf(t / 0.4, 1.0) * exp(-maxf(t - 0.4, 0.0) / 0.25)
		chime[i] = (sin(ph) + 0.35 * sin(ph * 2.0)) * env
	_add(b, chime, 0.2, 0.25)
	return _finish(b)


# --- DSP ---------------------------------------------------------------------------

func _buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(sec * RATE))
	return b


func _noise(sec: float) -> PackedFloat32Array:
	var b := _buf(sec)
	for i in b.size():
		b[i] = rng.randf_range(-1.0, 1.0)
	return b


## Linear attack, exponential decay (time constant `decay`).
func _env(sec: float, attack: float, decay: float) -> PackedFloat32Array:
	var b := _buf(sec)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = t / attack if t < attack else exp(-(t - attack) / decay)
	return b


func _mul(a: PackedFloat32Array, e: PackedFloat32Array) -> PackedFloat32Array:
	var n := mini(a.size(), e.size())
	var out := _buf(float(n) / RATE)
	for i in n:
		out[i] = a[i] * e[i]
	return out


## Amplitude modulation at `rate` Hz, `depth` 0..1.
func _am(a: PackedFloat32Array, rate: float, depth: float) -> PackedFloat32Array:
	for i in a.size():
		a[i] *= 1.0 - depth * 0.5 * (1.0 + sin(TAU * rate * i / RATE))
	return a


## Sharp pulses at `rate` Hz (a rattle).
func _pulses(a: PackedFloat32Array, rate: float) -> PackedFloat32Array:
	for i in a.size():
		a[i] *= pow(absf(sin(PI * rate * i / RATE)), 6.0)
	return a


func _lp(a: PackedFloat32Array, fc: float) -> PackedFloat32Array:
	var k := 1.0 - exp(-TAU * fc / RATE)
	var y := 0.0
	var out := a.duplicate()
	for i in a.size():
		y += k * (a[i] - y)
		out[i] = y
	return out


func _hp(a: PackedFloat32Array, fc: float) -> PackedFloat32Array:
	var low := _lp(a, fc)
	var out := a.duplicate()
	for i in a.size():
		out[i] = a[i] - low[i]
	return out


func _bp(a: PackedFloat32Array, fc: float, q: float) -> PackedFloat32Array:
	var f := _Biquad.new()
	f.bandpass(fc, q)
	var out := a.duplicate()
	for i in a.size():
		out[i] = f.run(a[i])
	return out


## A sine gliding from f0 toward f1 (time constant tau_f), decaying.
func _sweep(sec: float, f0: float, f1: float, tau_f: float, decay: float) -> PackedFloat32Array:
	var b := _buf(sec)
	var ph := 0.0
	for i in b.size():
		var t := float(i) / RATE
		ph += TAU * (f1 + (f0 - f1) * exp(-t / tau_f)) / RATE
		b[i] = sin(ph) * exp(-t / decay)
	return b


func _add(dst: PackedFloat32Array, src: PackedFloat32Array, at: float, gain: float) -> void:
	var o := int(at * RATE)
	for i in src.size():
		if o + i >= dst.size():
			break
		dst[o + i] += src[i] * gain


func _add_ret(dst: PackedFloat32Array, src: PackedFloat32Array, gain: float) -> PackedFloat32Array:
	_add(dst, src, 0.0, gain)
	return dst


## Peak to 0.9, 5 ms fade-out.
func _finish(b: PackedFloat32Array) -> PackedFloat32Array:
	var peak := 0.0
	for v in b:
		peak = maxf(peak, absf(v))
	var g := 0.9 / maxf(peak, 1e-6)
	var fade := int(0.005 * RATE)
	for i in b.size():
		b[i] *= g * minf(1.0, float(b.size() - 1 - i) / fade)
	return b


func _save(name: String, b: PackedFloat32Array) -> void:
	var data := PackedByteArray()
	data.resize(b.size() * 2)
	for i in b.size():
		data.encode_s16(i * 2, int(clampf(b[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	w.save_to_wav(OUT + name + ".wav")


## RBJ band-pass (constant peak gain).
class _Biquad:
	var b0 := 0.0
	var b2 := 0.0
	var a1 := 0.0
	var a2 := 0.0
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0

	func bandpass(fc: float, q: float) -> void:
		var w := TAU * clampf(fc, 20.0, RATE * 0.45) / RATE
		var alpha := sin(w) / (2.0 * q)
		var a0 := 1.0 + alpha
		b0 = alpha / a0
		b2 = -alpha / a0
		a1 = -2.0 * cos(w) / a0
		a2 = (1.0 - alpha) / a0

	func run(x: float) -> float:
		var y := b0 * x + b2 * x2 - a1 * y1 - a2 * y2
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		return y


# --- library ---------------------------------------------------------------------

func _write_library() -> void:
	var ext := PackedStringArray()
	var subs := PackedStringArray()
	var ids := PackedStringArray()
	var n := 2
	for id: StringName in EVENTS:
		var e: Array = EVENTS[id]
		var paths := PackedStringArray()
		for i in int(e[0]):
			paths.append("%s%s_%d.wav" % [OUT, id, i])
		for f: String in RECORDED.get(id, []):
			paths.append(KENNEY + f + ".wav")
		while FileAccess.file_exists("%s%s_%d.wav" % [VOICE, id, paths.size()]):
			paths.append("%s%s_%d.wav" % [VOICE, id, paths.size()])
		var refs := PackedStringArray()
		for path in paths:
			ext.append('[ext_resource type="AudioStream" path="%s" id="%d"]' % [path, n])
			refs.append('ExtResource("%d")' % n)
			n += 1
		var layers := PackedStringArray()
		for l: StringName in LAYERS.get(id, []):
			layers.append('&"%s"' % l)
		subs.append('[sub_resource type="Resource" id="ev_%s"]\nscript = ExtResource("1_ev")\nid = &"%s"\nstreams = Array[AudioStream]([%s])\nvolume_db = %.1f\nrandom_pitch = %.2f\nbus = &"%s"\npriority = %d\nmax_voices = %d\npeak = %.2f\nlayers = Array[StringName]([%s])\n' % [
			id, id, ", ".join(refs), e[1], e[2], e[3], e[4], e[5], e[6], ", ".join(layers)])
		ids.append('SubResource("ev_%s")' % id)
	var text := '[gd_resource type="Resource" script_class="SfxLibrary" load_steps=%d format=3]\n\n' % (n + subs.size() + 1)
	text += '[ext_resource type="Script" path="res://scripts/fx/sfx_library.gd" id="0_lib"]\n'
	text += '[ext_resource type="Script" path="res://scripts/fx/sfx_event.gd" id="1_ev"]\n'
	text += "\n".join(ext) + "\n\n" + "\n".join(subs) + "\n[resource]\nscript = ExtResource(\"0_lib\")\n"
	text += 'events = Array[ExtResource("1_ev")]([%s])\n' % ", ".join(ids)
	var f := FileAccess.open(LIB, FileAccess.WRITE)
	f.store_string(text)
	f.close()
