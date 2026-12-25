extends Node

const ARENA := Rect2(0,0,1920,1080)

var shake: float = 0.0
var sounds: Dictionary = {}
var speakers: Array[AudioStreamPlayer] = []
var next_speaker: int = 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	sounds["shoot"] = make_sound(500.0, 120.0, 0.12, 0.5)
	sounds["launch"] = make_sound(220.0, 40.0, 0.4, 0.6)
	sounds["hit"] = make_sound(300.0, 200.0, 0.06,0.3)
	sounds["kill"] = make_sound(260.0,60.0,0.2,0.4)
	sounds["blocked"] = make_sound(1400.0,1100.0, 0.08,0.1)
	sounds["hurt"] = make_sound(180.0,60.0,0.3,0.3)
	sounds["wave"] = make_sound(400.0,900.0,0.35,0.0)
	for i in 12:
		var speaker := AudioStreamPlayer.new()
		speaker.volume_db = -14.0
		add_child(speaker)
		speakers.append(speaker)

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
