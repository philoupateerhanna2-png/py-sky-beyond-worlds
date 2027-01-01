class_name AudioSynth
extends Node
## Every sound in the game is generated here at runtime: no sample packs.

const RATE := 22050

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _ambient: AudioStreamPlayer
var _ambient_b: AudioStreamPlayer
var _ambient_busy := false
var _jet: AudioStreamPlayer
var _engine: AudioStreamPlayer
var _ambient_key := ""
var _next := 0
var enabled := true


func _ready() -> void:
	_build()
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)
	_ambient = AudioStreamPlayer.new()
	_ambient.stream = _streams["ambient"]
	_ambient.volume_db = -19.0
	add_child(_ambient)
	# second bed player: the two crossfade, and each new bed starts at a random
	# point in the loop, so a biome change never lands on an audible seam
	_ambient_b = AudioStreamPlayer.new()
	_ambient_b.stream = _streams["ambient"]
	_ambient_b.volume_db = -60.0
	add_child(_ambient_b)
	_jet = AudioStreamPlayer.new()
	_jet.stream = _streams["jet"]
	_jet.volume_db = -20.0
	add_child(_jet)
	_engine = AudioStreamPlayer.new()
	_engine.stream = _streams["engine"]
	_engine.volume_db = -13.0
	add_child(_engine)


func start_ambient() -> void:
	if _ambient and not _ambient.playing:
		_ambient.play()


func stop_ambient() -> void:
	if _ambient and _ambient.playing:
		_ambient.stop()


## Swaps the looping ambience bed for the planet's biome.
func set_biome_ambience(biome: String) -> void:
	var key := "amb_verdant"
	match biome:
		"volcanic", "desert":
			key = "amb_volcanic"
		"oceanic":
			key = "amb_oceanic"
		"barren", "toxic":
			key = "amb_barren"
		"frozen":
			key = "amb_frozen"
		_:
			key = "amb_verdant"
	if key == _ambient_key and _ambient.playing:
		return
	# beds are generated the first time a biome is entered, not all at boot
	if not _streams.has(key):
		match key:
			"amb_volcanic":
				_streams[key] = _wav(_gen_amb_volcanic(7.0), true)
			"amb_oceanic":
				_streams[key] = _wav(_gen_amb_oceanic(7.0), true)
			"amb_barren":
				_streams[key] = _wav(_gen_amb_barren(7.0), true)
			"amb_frozen":
				_streams[key] = _wav(_gen_amb_frozen(7.0), true)
			_:
				_streams[key] = _wav(_gen_amb_verdant(7.0), true)
	_ambient_key = key
	var stream: AudioStream = _streams[key]
	var incoming := _ambient_b if _ambient.playing else _ambient
	var outgoing := _ambient if _ambient.playing else _ambient_b
	incoming.stream = stream
	incoming.volume_db = -60.0
	incoming.play()
	if stream is AudioStreamWAV:
		var w: AudioStreamWAV = stream
		var length := float(w.get_length())
		if length > 1.0:
			incoming.seek(randf() * length)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(incoming, "volume_db", -20.0, 2.2)
	if outgoing.playing:
		tw.tween_property(outgoing, "volume_db", -60.0, 2.2)
		tw.chain().tween_callback(outgoing.stop)


func set_jet(on: bool) -> void:
	if _jet == null:
		return
	if on and not _jet.playing:
		_jet.play()
	elif not on and _jet.playing:
		_jet.stop()


func set_engine(on: bool) -> void:
	if _engine == null:
		return
	if on and not _engine.playing:
		_engine.play()
	elif not on and _engine.playing:
		_engine.stop()


func has_stream(id: String) -> bool:
	return _streams.has(id)


func play(id: String, volume_db: float = -9.0, pitch: float = 1.0) -> void:
	if not enabled or not _streams.has(id):
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[id]
	p.volume_db = volume_db
	p.pitch_scale = clamp(pitch, 0.6, 1.6)
	p.play()


func _wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clamp(samples[i], -1.0, 1.0) * 32000.0)
		bytes.encode_s16(i * 2, v)
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = bytes
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = samples.size()
	return s


func _build() -> void:
	_streams["ambient"] = _wav(_gen_ambient(8.0), true)
	_streams["jet"] = _wav(_gen_jet(), true)
	_streams["engine"] = _wav(_gen_engine(3.0), true)
	_streams["footstep"] = _wav(_gen_step(), false)
	_streams["laser"] = _wav(_gen_laser(), false)
	_streams["mine"] = _wav(_gen_mine(), false)
	_streams["pickup"] = _wav(_gen_pickup(), false)
	_streams["creature"] = _wav(_gen_creature(), false)
	_streams["ship"] = _wav(_gen_ship(4.0), true)
	_streams["ui"] = _wav(_gen_ui(), false)
	_streams["link"] = _wav(_gen_link(), false)
	_streams["land"] = _wav(_gen_land(), false)
	_streams["lift"] = _wav(_gen_lift(), false)
	_streams["hit"] = _wav(_gen_hit(), false)
	_streams["blaster"] = _wav(_gen_blaster(), false)
	_streams["reload"] = _wav(_gen_reload(), false)
	_streams["impact"] = _wav(_gen_impact(), false)
	_streams["growl"] = _wav(_gen_growl(), false)
	_streams["swipe"] = _wav(_gen_swipe(), false)
	_streams["death"] = _wav(_gen_death(), false)


func _gen_ambient(dur: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var drone := sin(TAU * 55.0 * t) * 0.18
		drone += sin(TAU * 82.5 * t) * 0.10
		drone += sin(TAU * 110.0 * t + sin(TAU * 0.125 * t) * 2.0) * 0.06
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.995 + white * 0.005
		var wind := lp * 6.0 * (0.6 + 0.4 * sin(TAU * 0.25 * t))
		var env := 0.5 + 0.5 * sin(TAU * 0.125 * t - PI * 0.5)
		var v := (drone + wind) * (0.55 + 0.45 * env)
		# smooth the loop seam
		var edge: float = min(float(i), float(n - 1 - i)) / (0.25 * RATE)
		a[i] = v * clamp(edge, 0.0, 1.0)
	return a


## Soft broadband bed shared by the biome generators: filtered noise plus a
## slow swell, so each planet has air moving over the microphone.
func _bed(dur: float, seed_no: int, lowpass: float, gain: float, swell: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * lowpass + white * (1.0 - lowpass)
		lp2 = lp2 * 0.999 + white * 0.001
		var env := 0.6 + 0.4 * sin(TAU * swell * t - PI * 0.5)
		a[i] = (lp * gain + lp2 * 9.0) * env
	return a


func _seam(a: PackedFloat32Array, fade: float) -> PackedFloat32Array:
	var n := a.size()
	var f := int(fade * RATE)
	for i in mini(f, n):
		var k := float(i) / float(maxi(f, 1))
		a[i] *= k
		a[n - 1 - i] *= k
	return a


func _gen_amb_verdant(dur: float) -> PackedFloat32Array:
	var a := _bed(dur, 2001, 0.986, 1.1, 0.22)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2002
	# insects: a thin shimmer, and birds calling every couple of seconds
	for i in a.size():
		var t := float(i) / float(RATE)
		a[i] += sin(TAU * 4200.0 * t + sin(TAU * 6.0 * t) * 3.0) * 0.02
	var calls := [[0.9, 2100.0], [2.4, 2600.0], [4.1, 1850.0], [6.2, 2350.0], [7.6, 2900.0]]
	for c in calls:
		var at := int(float(c[0]) * RATE)
		var f0 := float(c[1])
		for k in int(0.18 * RATE):
			var idx := at + k
			if idx >= a.size():
				break
			var u := float(k) / float(RATE)
			var f := f0 * (1.0 + 0.35 * sin(TAU * 9.0 * u))
			var env := sin(PI * clampf(u / 0.18, 0.0, 1.0))
			a[idx] += sin(TAU * f * u) * env * 0.07
	return _seam(a, 0.3)


func _gen_amb_volcanic(dur: float) -> PackedFloat32Array:
	var a := _bed(dur, 2101, 0.994, 2.4, 0.14)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2102
	# deep ground rumble
	for i in a.size():
		var t := float(i) / float(RATE)
		a[i] += sin(TAU * 38.0 * t) * 0.1 + sin(TAU * 57.0 * t + sin(TAU * 0.2 * t)) * 0.05
	# ember crackle: sparse clicks with a bright tail
	for k in 26:
		var at := int(rng.randf_range(0.0, dur - 0.2) * RATE)
		var amp := rng.randf_range(0.05, 0.16)
		for j in int(0.06 * RATE):
			var idx := at + j
			if idx >= a.size():
				break
			var u := float(j) / float(RATE)
			a[idx] += rng.randf_range(-1.0, 1.0) * exp(-u * 70.0) * amp
	return _seam(a, 0.3)


func _gen_amb_oceanic(dur: float) -> PackedFloat32Array:
	var a := _bed(dur, 2201, 0.982, 2.0, 0.5)
	for i in a.size():
		var t := float(i) / float(RATE)
		# two long swells per loop, water washing over rock
		var wave := pow(maxf(0.0, sin(TAU * 0.22 * t - 0.6)), 2.2)
		a[i] *= 0.35 + 1.5 * wave
		a[i] += sin(TAU * 64.0 * t) * 0.02
	return _seam(a, 0.4)


func _gen_amb_barren(dur: float) -> PackedFloat32Array:
	var a := _bed(dur, 2301, 0.991, 2.6, 0.3)
	for i in a.size():
		var t := float(i) / float(RATE)
		# a thin whistle over the wind
		a[i] += sin(TAU * (720.0 + 60.0 * sin(TAU * 0.11 * t)) * t) * 0.012
	return _seam(a, 0.35)


func _gen_amb_frozen(dur: float) -> PackedFloat32Array:
	var a := _bed(dur, 2401, 0.993, 2.2, 0.18)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2402
	for i in a.size():
		var t := float(i) / float(RATE)
		a[i] += sin(TAU * 1100.0 * t + sin(TAU * 3.0 * t) * 1.5) * 0.01
	# ice cracking
	for k in 5:
		var at := int(rng.randf_range(0.2, dur - 0.4) * RATE)
		for j in int(0.09 * RATE):
			var idx := at + j
			if idx >= a.size():
				break
			var u := float(j) / float(RATE)
			a[idx] += rng.randf_range(-1.0, 1.0) * exp(-u * 45.0) * 0.12
	return _seam(a, 0.3)


func _gen_jet() -> PackedFloat32Array:
	var n := int(1.2 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2501
	var lp := 0.0
	for i in n:
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.82 + white * 0.18
		var t := float(i) / float(RATE)
		var v := lp * 0.5 + sin(TAU * 130.0 * t) * 0.05
		var edge: float = min(float(i), float(n - 1 - i)) / (0.06 * RATE)
		a[i] = v * clamp(edge, 0.0, 1.0)
	return a


func _gen_engine(dur: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2601
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.975 + white * 0.025
		var hum := sin(TAU * 58.0 * t) * 0.22 + sin(TAU * 116.0 * t) * 0.1 + sin(TAU * 174.0 * t) * 0.05
		var edge: float = min(float(i), float(n - 1 - i)) / (0.15 * RATE)
		a[i] = (hum + lp * 2.2) * clamp(edge, 0.0, 1.0)
	return a


func _gen_step() -> PackedFloat32Array:
	var n := int(0.16 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.72 + white * 0.28
		var env := exp(-t * 34.0)
		var thump := sin(TAU * 95.0 * t) * exp(-t * 26.0) * 0.5
		a[i] = (lp * 0.55 + thump) * env
	return a


func _gen_laser() -> PackedFloat32Array:
	var n := int(0.3 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var f := 1250.0 * exp(-t * 7.0) + 180.0
		phase += TAU * f / float(RATE)
		var saw := fmod(phase / TAU, 1.0) * 2.0 - 1.0
		var env := exp(-t * 11.0)
		a[i] = (saw * 0.5 + sin(phase) * 0.4) * env
	return a


func _gen_mine() -> PackedFloat32Array:
	var n := int(0.14 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf_range(-1.0, 1.0)
		var env := exp(-t * 40.0)
		a[i] = (white * 0.5 + sin(TAU * 320.0 * t) * 0.3) * env
	return a


func _gen_pickup() -> PackedFloat32Array:
	var n := int(0.28 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var f := 660.0 if t < 0.09 else 990.0
		var env := exp(-t * 9.0)
		a[i] = (sin(TAU * f * t) * 0.45 + sin(TAU * f * 2.0 * t) * 0.12) * env
	return a


func _gen_creature() -> PackedFloat32Array:
	var n := int(0.5 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var f := 320.0 + 140.0 * sin(TAU * 5.0 * t)
		phase += TAU * f / float(RATE)
		var env := sin(clamp(t / 0.5, 0.0, 1.0) * PI)
		a[i] = (sin(phase) * 0.4 + sin(phase * 2.02) * 0.18) * env
	return a


func _gen_ship(dur: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	var lp := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.99 + white * 0.01
		var hum := sin(TAU * 42.0 * t) * 0.25 + sin(TAU * 84.0 * t) * 0.1
		var edge: float = min(float(i), float(n - 1 - i)) / (0.2 * RATE)
		a[i] = (hum + lp * 3.0) * clamp(edge, 0.0, 1.0)
	return a


## The plan changing: two soft notes rising, longer and lower than a pickup so
## it reads as the game turning a page rather than another item in the satchel.
## Pads on the ground: a low thump with grit on the tail, so a landing lands.
func _gen_land() -> PackedFloat32Array:
	var n := int(0.45 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for i in n:
		var t := float(i) / float(RATE)
		var thump := sin(TAU * (70.0 - 26.0 * t) * t) * exp(-t * 9.0)
		var grit := rng.randf_range(-1.0, 1.0) * exp(-t * 22.0) * 0.16
		a[i] = thump * 0.55 + grit
	return a


## Leaving the pads: a low swell under the engines, gone almost as it starts.
func _gen_lift() -> PackedFloat32Array:
	var n := int(0.75 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7171
	for i in n:
		var t := float(i) / float(RATE)
		var f := 120.0 + 240.0 * (t / 0.75)
		var swell := sin(PI * clampf(t / 0.75, 0.0, 1.0))
		a[i] = (sin(TAU * f * t) * 0.28 + rng.randf_range(-1.0, 1.0) * 0.07) * swell
	return a


func _gen_link() -> PackedFloat32Array:
	var n := int(0.62 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		var f := 523.25 if t < 0.20 else 783.99
		var attack := minf(1.0, t / 0.03)
		var env := exp(-t * 4.2) * attack
		a[i] = (sin(TAU * f * t) * 0.36 + sin(TAU * f * 2.0 * t) * 0.08) * env
	return a


func _gen_ui() -> PackedFloat32Array:
	var n := int(0.08 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	for i in n:
		var t := float(i) / float(RATE)
		a[i] = sin(TAU * 880.0 * t) * exp(-t * 55.0) * 0.3
	return a


func _gen_hit() -> PackedFloat32Array:
	var n := int(0.35 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	for i in n:
		var t := float(i) / float(RATE)
		var white := rng.randf_range(-1.0, 1.0)
		var env := exp(-t * 13.0)
		a[i] = (white * 0.35 + sin(TAU * 150.0 * t) * 0.35) * env
	return a


func _gen_blaster() -> PackedFloat32Array:
	# a tight electrical report: pitched-down zap with a crack of noise on top
	var n := int(0.24 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4411
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var f := 1900.0 * exp(-t * 26.0) + 140.0
		phase += TAU * f / float(RATE)
		var sq := 1.0 if sin(phase) > 0.0 else -1.0
		var noise := rng.randf_range(-1.0, 1.0)
		a[i] = (sq * 0.32 + sin(phase * 0.5) * 0.3 + noise * exp(-t * 90.0) * 0.6) * exp(-t * 15.0)
	return a


func _gen_reload() -> PackedFloat32Array:
	# two mechanical clacks: cell out, cell seated
	var n := int(0.75 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5501
	for i in n:
		var t := float(i) / float(RATE)
		var v := 0.0
		for c: float in [0.05, 0.55]:
			var u: float = t - c
			if u >= 0.0:
				v += sin(TAU * 240.0 * u) * exp(-u * 38.0) * 0.6 + rng.randf_range(-1.0, 1.0) * exp(-u * 160.0) * 0.5
				v += sin(TAU * 1150.0 * u) * exp(-u * 60.0) * 0.18
		a[i] = v
	return a


func _gen_impact() -> PackedFloat32Array:
	var n := int(0.16 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6611
	for i in n:
		var t := float(i) / float(RATE)
		a[i] = rng.randf_range(-1.0, 1.0) * exp(-t * 48.0) * 0.7 + sin(TAU * 320.0 * t) * exp(-t * 40.0) * 0.35
	return a


func _gen_growl() -> PackedFloat32Array:
	# low throaty warning
	var n := int(0.7 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7711
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var f := 88.0 + sin(t * 21.0) * 12.0 - t * 30.0
		phase += TAU * f / float(RATE)
		var rough := sin(phase) * 0.6 + sin(phase * 2.02) * 0.3
		var env := sin(PI * clampf(t / 0.7, 0.0, 1.0))
		a[i] = (rough + rng.randf_range(-1.0, 1.0) * 0.22) * env * 0.8
	return a


func _gen_swipe() -> PackedFloat32Array:
	var n := int(0.3 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8811
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var f := 300.0 + 900.0 * t
		phase += TAU * f / float(RATE)
		a[i] = (rng.randf_range(-1.0, 1.0) * 0.6 + sin(phase) * 0.4) * sin(PI * clampf(t / 0.3, 0.0, 1.0))
	return a


func _gen_death() -> PackedFloat32Array:
	var n := int(0.9 * RATE)
	var a := PackedFloat32Array()
	a.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9911
	var phase := 0.0
	for i in n:
		var t := float(i) / float(RATE)
		var f := 210.0 * exp(-t * 2.6) + 45.0
		phase += TAU * f / float(RATE)
		var sq := 1.0 if sin(phase) > 0.0 else -1.0
		a[i] = (sq * 0.3 + sin(phase) * 0.45 + rng.randf_range(-1.0, 1.0) * 0.2) * exp(-t * 3.2)
	return a
