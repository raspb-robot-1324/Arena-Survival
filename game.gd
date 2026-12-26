extends Node

const ARENA := Rect2(0,0,1920,1080)
const SETTINGS_PATH := "user://settings.cfg"

var shake: float = 0.0
var sounds: Dictionary = {}
var speakers: Array[AudioStreamPlayer] = []
var next_speaker: int = 0
var volumes: Dictionary = {"Music": 0.6, "Sfx": 0.8}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	setup_volume()

	sounds["shoot"] = make_sound(500.0, 120.0, 0.12, 0.5)
	sounds["launch"] = make_sound(220.0, 40.0, 0.4, 0.6)
	sounds["hit"] = make_sound(300.0, 200.0, 0.06,0.3)
	sounds["kill"] = make_sound(260.0,60.0,0.2,0.4)
	sounds["blocked"] = make_sound(1400.0,1100.0, 0.08,0.1)
	sounds["hurt"] = make_sound(180.0,60.0,0.3,0.3)
	sounds["wave"] = make_sound(400.0,900.0,0.35,0.0)
	sounds["pickup"] = make_sound(600.0, 1300.0, 0.18, 0.0)
	sounds["dash"] = make_sound(140.0, 420.0, 0.3, 0.5)
	sounds["rage"] = make_sound(90.0, 260.0, 0.7, 0.5)
	for i in 12:
		var speaker := AudioStreamPlayer.new()
		speaker.volume_db = -14.0
		speaker.bus = "Sfx"
		add_child(speaker)
		speakers.append(speaker)
	var music := AudioStreamPlayer.new()
	music.stream = make_music()
	music.bus = "Music"
	music.volume_db = -12.0
	add_child(music)
	music.play()

func setup_volume() -> void:
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH) # A missing file just keeps the defaults.
	for bus in volumes:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
		set_volume(bus, config.get_value("volume", bus, volumes[bus]))

func set_volume(bus: String, value: float) -> void:
	volumes[bus] = value
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(value, 0.001)))
	AudioServer.set_bus_mute(index, value <= 0.0)

func save_settings() -> void:
	var config := ConfigFile.new()
	for bus in volumes:
		config.set_value("volume", bus, volumes[bus])
	config.save(SETTINGS_PATH)

# A looping tune: 4 bars, each with a bass line and a soft melody on top.
func make_music() -> AudioStreamWAV:
	var rate := 11025
	var step := int(rate * 0.2) # Samples per note
	var bass := [110.0, 87.31, 130.81, 98.0] # A, F, C, G
	var melody := [2.0, 3.0, 4.0, 3.0, 5.0, 4.0, 3.0, 4.0]
	var data := PackedByteArray()
	data.resize(step * 32 * 2)
	for note in 32:
		var low: float = bass[note >> 3]
		var high: float = low * melody[note % 8]
		for i in step:
			var fade := 1.0 - float(i) / step
			var t := float(i) / rate
			var value := (absf(fmod(t * high, 1.0) * 4.0 - 2.0) - 1.0) * 0.22 * fade
			if note % 2 == 0:
				value += (0.3 if fmod(t * low, 1.0) < 0.5 else -0.3) * fade * fade
			if note % 4 == 0: # Kick drum
				value += sin(TAU * 55.0 * t) * 0.4 * pow(fade, 6.0)
			data.encode_s16((note * step + i) * 2, int(value * 24000.0))
	var music := AudioStreamWAV.new()
	music.format = AudioStreamWAV.FORMAT_16_BITS
	music.mix_rate = rate
	music.data = data
	music.loop_mode = AudioStreamWAV.LOOP_FORWARD
	music.loop_end = step * 32
	return music

func make_sound(start_hz: float, end_hz: float, length: float, noise:float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(length*rate)
	var data := PackedByteArray()
	data.resize(count*2)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		phase+= lerpf(start_hz, end_hz, t) / rate
		var tone := 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
		var value := lerpf(tone, randf_range(-1.0,1.0), noise) * (1.0-t)*(1.0-t)
		data.encode_s16(i*2, int(value * 20000.0))

	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate=rate 
	sound.data = data 
	return sound 

func play(sound_name: String) -> void:
	var speaker := speakers[next_speaker]
	next_speaker = (next_speaker+1)%speakers.size()
	speaker.stream = sounds[sound_name]
	speaker.pitch_scale = randf_range(0.92, 1.08)
	speaker.play()

func add_shake(amount: float) -> void:
	shake = maxf(shake, amount)

func burst(at: Vector2, color: Color, amount: int) -> void:
	var particles := CPUParticles2D.new()
	particles.emitting=false
	particles.one_shot=true
	particles.explosiveness=1.0
	particles.amount=amount
	particles.lifetime=0.4
	particles.spread=180.0
	particles.gravity=Vector2.ZERO
	particles.initial_velocity_min=100.0
	particles.initial_velocity_max=400.0
	particles.scale_amount_min=5.0
	particles.scale_amount_max=11.0
	particles.color=color
	particles.z_index=10
	particles.position=at 
	particles.finished.connect(particles.queue_free)
	get_tree().current_scene.add_child(particles)
	particles.emitting=true

# Text that floats up and fades out.
func popup(at: Vector2, text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 38)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 10)
	label.z_index = 20
	get_tree().current_scene.add_child(label)
	label.position = at - label.get_combined_minimum_size() / 2.0
	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y - 80.0, 0.8)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	tween.tween_callback(label.queue_free)
