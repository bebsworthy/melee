## Writes default_bus_layout.tres (Phase 11): Master (Compressor, then
## HardLimiter) with Combat, Foley, Voice, UI, Music and Ambience; Combat
## sidechains Foley, Ambience and Music (they dip under combat sounds).
##   godot --headless --path . -s res://tools/setup_audio_buses.gd
extends SceneTree


func _init() -> void:
	while AudioServer.bus_count > 1:
		AudioServer.remove_bus(1)
	var comp := AudioEffectCompressor.new()
	comp.threshold = -12.0
	comp.ratio = 3.0
	comp.attack_us = 2000.0
	comp.release_ms = 150.0
	AudioServer.add_bus_effect(0, comp)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)
	for n in ["Combat", "Foley", "Voice", "UI", "Music", "Ambience"]:
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, n)
		AudioServer.set_bus_send(i, &"Master")
		if n in ["Foley", "Music", "Ambience"]:
			var duck := AudioEffectCompressor.new()
			duck.sidechain = &"Combat"
			duck.threshold = -24.0
			duck.ratio = 4.0
			duck.attack_us = 1000.0
			duck.release_ms = 200.0
			AudioServer.add_bus_effect(i, duck)
	var err := ResourceSaver.save(AudioServer.generate_bus_layout(), "res://default_bus_layout.tres")
	print("setup_audio_buses: %d buses, %s" % [AudioServer.bus_count, error_string(err)])
	quit()
