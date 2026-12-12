extends Node

var clips = {}
var wind = AudioStreamPlayer.new()
var players = []
var channel = 0
var beat = 0
var next = 1.0
const TUNE = [
	294,
	440,
	587,
	0,
	740,
	659,
	587,
	440,
	330,
	0,
	494,
	587,
	659,
	0,
	494,
	0,
	392,
	494,
	587,
	784,
	740,
	0,
	587,
	494,
	440,
	0,
	554,
	659,
	587,
	0,
	0,
	0
]


func _ready():
	add_child(wind)
	wind.stream = noise(3.2, false)
	wind.volume_db = -54
	if DisplayServer.get_name() != "headless":
		wind.play()
	clips["land"] = noise(0.29, true)
	for i in 8:
		var voice = AudioStreamPlayer.new()
		add_child(voice)
		players.append(voice)
	for hz in TUNE:
		if hz and not clips.has(hz):
			make(hz, [hz], 0.49)
	make("click", [550, 730], 0.055)
	make("pickup", [880, 1320], 0.079)
	make("bank", [523, 659, 784, 1047], 0.089)
	make("jump", [330, 440, 600], 0.048)
	make("ouch", [293, 220, 165, 110], 0.108)
	make("win", [392, 523, 659, 784, 1047, 1319], 0.15)
	make("perk", [740, 880, 1175], 0.09)
	make("ring", [784, 1175, 1568, 2093], 0.082)
	make("bounce", [220, 330, 494, 740, 1109], 0.059)
	make("pounce", [349, 261, 196, 130], 0.046)
	make("trap", [165, 110, 165], 0.067)
	make("bell", [1047, 784, 1047], 0.29)
	make("throw", [494, 622, 784], 0.035)


func make(key, notes, length):
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	var buffer = PackedByteArray()
	var count = int(stream.mix_rate * length)
	buffer.resize(count * notes.size() * 2)
	for n in notes.size():
		for i in count:
			var t = i / float(stream.mix_rate)
			var phase = t * TAU * notes[n]
			var wave = sin(phase) + 0.28 * sin(phase * 2.005) + 0.13 * sin(phase * 3)
			var envelope = minf(t * 140, 1.0) * exp(-t * 5.0 / length)
			buffer.encode_s16(2 * (n * count + i), int(15000 * wave * envelope))
	stream.data = buffer
	clips[key] = stream


func play(key, db = -7.0, pitch = 1.0):
	if DisplayServer.get_name() == "headless":
		return
	var voice = players[channel]
	voice.pitch_scale = pitch
	voice.stream = clips[key]
	voice.volume_db = db
	voice.play()
	channel = (channel + 1) % players.size()


func _process(dt):
	next -= dt
	if next <= 0:
		if TUNE[beat]:
			play(TUNE[beat], -24)
		if beat % 8 == 0:
			play(TUNE[beat], -22)
			players[(channel + 7) % 8].pitch_scale = 0.5
		else:
			players[channel].pitch_scale = 1.0
		beat = (beat + 1) % TUNE.size()
		next = 0.34 if beat else 12.0


func noise(length, landing):
	var clip = AudioStreamWAV.new()
	clip.mix_rate = 22050
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	var count = int(clip.mix_rate * length)
	var data = PackedByteArray()
	data.resize(count * 2)
	var rng = RandomNumberGenerator.new()
	rng.seed = 8725
	var low = 0.0
	var bass = 0.0
	for i in count:
		var t = i / float(clip.mix_rate)
		low = lerpf(low, rng.randf_range(-1, 1), 0.13)
		bass = lerpf(bass, low, 0.019)
		var sample = (low - bass) * 0.6 + bass * 2.1
		if landing:
			sample = (sample + 0.53 * sin(t * TAU * (108 - 160 * t))) * exp(-t * 23)
		else:
			sample *= 0.7 + 0.2 * sin(t * TAU / length * 3) + 0.09 * sin(t * TAU / length * 7)
			sample *= clampf(minf(t, length - t) * 65, 0, 1)
		data.encode_s16(i * 2, int(26000 * clampf(sample, -1, 1)))
	if not landing:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = count
		# Keep silence beyond the loop for the mixer when resampling at changing speeds.
		data.resize((count + 2048) * 2)
	clip.data = data
	return clip


func set_wind(speed, dt):
	wind.volume_db = lerpf(wind.volume_db, -54 + minf(speed, 31) * 1.39, 1 - exp(-dt * 6))
	wind.pitch_scale = 0.65 + speed * 0.023


func _exit_tree():
	wind.stop()
	for voice in players:
		voice.stop()
