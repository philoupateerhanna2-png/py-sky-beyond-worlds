class_name AudioSynth
extends Node
## The sound bank. Every cue is a real CC0 recording from res://audio, played
## through four buses so music, effects and ambience have their own level.
## Nothing here synthesises anything any more.

const DIR := "res://audio/"
const BUS_MUSIC := "Music"
const BUS_SFX := "SFX"
const BUS_AMB := "Ambience"

## name -> loop
const FILES := {
	"step_gravel": false, "step_stone": false, "step_wood": false, "step_snow": false, "step_snow2": false,
	"step_grass": false, "step_mud": false,
	"mine_break": false, "pickup_clink": false, "death_fall": false,
	"land_thump": false, "ui_move": false, "ui_confirm": false,
	"ui_switch": false, "upgrade": false, "link": false, "mission": false,
	"blaster": false, "growl": false, "hit": false, "impact": false,
	"swipe": false, "reload": false,
	"engine_loop": true, "amb_wind": true, "amb_ocean": true,
	"amb_birds": true, "amb_fire": true, "amb_outdoor": true, "amb_drone": true, "lift": false,
	"music_a": true, "music_b": true,
}

## No cue name is translated any more: every call site asks for the file it
## wants by name. The map stays empty so a stale name fails a test rather than
## quietly playing the wrong sound.
const ALIASES := {}

## Which footfall sample a world's ground sounds like. All seven are real
## recordings: grass, mud, stone, gravel, wood, and two snow steps.
const SURFACES := {
	"verdant": ["step_grass", "step_mud", "step_grass", "step_stone"],
	"oceanic": ["step_mud", "step_grass", "step_mud", "step_stone"],
	"volcanic": ["step_gravel", "step_stone", "step_gravel", "step_gravel"],
	"desert": ["step_gravel", "step_mud", "step_gravel", "step_stone"],
	"barren": ["step_stone", "step_gravel", "step_stone", "step_mud"],
	"frozen": ["step_snow", "step_snow2", "step_snow", "step_stone"],
	"toxic": ["step_mud", "step_gravel", "step_mud", "step_stone"],
}

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _pool3d: Array[AudioStreamPlayer3D] = []
var _ambient: AudioStreamPlayer
var _ambient_b: AudioStreamPlayer
var _ambient_key := ""
var _music: AudioStreamPlayer
var _music_key := ""
var _jet: AudioStreamPlayer
var _engine: AudioStreamPlayer
var _next := 0
var _next3d := 0
var _recent_steps: Array = []
var _surface := []
var enabled := true
var settings: GameSettings


func _ready() -> void:
	_make_buses()
	for k in FILES.keys():
		var path := DIR + String(k) + ".ogg"
		if not ResourceLoader.exists(path):
			push_warning("missing sound " + path)
			continue
		var s = load(path)
		if s is AudioStreamOggVorbis and bool(FILES[k]):
			var o: AudioStreamOggVorbis = s
			o.loop = true
		_streams[String(k)] = s
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_SFX
		add_child(p)
		_pool.append(p)
	for i in 8:
		var q := AudioStreamPlayer3D.new()
		q.bus = BUS_SFX
		q.unit_size = 9.0
		q.max_distance = 90.0
		q.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(q)
		_pool3d.append(q)
	_ambient = AudioStreamPlayer.new()
	_ambient.bus = BUS_AMB
	add_child(_ambient)
	_ambient_b = AudioStreamPlayer.new()
	_ambient_b.bus = BUS_AMB
	_ambient_b.volume_db = -60.0
	add_child(_ambient_b)
	_jet = AudioStreamPlayer.new()
	_jet.bus = BUS_SFX
	_jet.stream = _streams.get("engine_loop")
	_jet.volume_db = -18.0
	_jet.pitch_scale = 1.25
	add_child(_jet)
	_engine = AudioStreamPlayer.new()
	_engine.bus = BUS_SFX
	_engine.stream = _streams.get("engine_loop")
	_engine.volume_db = -13.0
	_engine.pitch_scale = 0.78
	add_child(_engine)
	_music = AudioStreamPlayer.new()
	_music.bus = BUS_MUSIC
	_music.volume_db = -6.0
	add_child(_music)
	_surface = SURFACES["verdant"]


func _make_buses() -> void:
	for b in [BUS_MUSIC, BUS_SFX, BUS_AMB]:
		if AudioServer.get_bus_index(b) != -1:
			continue
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, b)
		AudioServer.set_bus_send(idx, "Master")


## Volumes live in the settings and in the save, so they survive a reload.
func setup(s: GameSettings) -> void:
	settings = s
	apply_volumes()


func apply_volumes() -> void:
	if settings == null:
		return
	_set_bus(BUS_MUSIC, settings.music_volume)
	_set_bus(BUS_SFX, settings.sfx_volume)
	_set_bus(BUS_AMB, settings.ambience_volume)


func _set_bus(name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, linear <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear, 0.001, 1.0)))


func start_ambient() -> void:
	if _ambient != null and not _ambient.playing:
		_ambient.stream = _streams.get("amb_wind")
		_ambient.volume_db = -22.0
		_ambient.play()


func stop_ambient() -> void:
	if _ambient != null and _ambient.playing:
		_ambient.stop()
	if _ambient_b != null and _ambient_b.playing:
		_ambient_b.stop()


## The bed for a world, crossfaded rather than cut. There are two field
## recordings: wind and shore. The rest are the wind bed pitched per biome,
## which is honest about what is in the bank.
func set_biome_ambience(biome: String) -> void:
	_surface = SURFACES.get(biome, SURFACES["verdant"])
	var key := "amb_wind"
	var pitch := 1.0
	match biome:
		"oceanic":
			key = "amb_ocean"
		"verdant":
			key = "amb_birds"
		"volcanic":
			key = "amb_fire"
		"barren", "toxic":
			key = "amb_outdoor"
		"desert":
			key = "amb_drone"
		"frozen":
			key = "amb_wind"
	if key == _ambient_key and _ambient.playing:
		return
	_ambient_key = key
	var incoming := _ambient_b if _ambient.playing else _ambient
	var outgoing := _ambient if _ambient.playing else _ambient_b
	incoming.stream = _streams.get(key)
	incoming.pitch_scale = pitch
	incoming.volume_db = -60.0
	incoming.play()
	var length := float(incoming.stream.get_length()) if incoming.stream != null else 0.0
	if length > 1.0:
		incoming.seek(randf() * length)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(incoming, "volume_db", -20.0, 2.4)
	if outgoing.playing:
		tw.tween_property(outgoing, "volume_db", -60.0, 2.4)
		tw.chain().tween_callback(outgoing.stop)


## Music starts once and keeps running. A link completing does not touch it.
func start_music(key: String = "music_a") -> void:
	if _music == null:
		return
	if _music.playing and _music_key == key:
		return
	_music_key = key
	_music.stream = _streams.get(key)
	_music.volume_db = -6.0
	_music.play()


func set_music(key: String) -> void:
	if key == _music_key:
		return
	var tw := create_tween()
	tw.tween_property(_music, "volume_db", -40.0, 2.0)
	tw.tween_callback(func() -> void: start_music(key))
	tw.tween_property(_music, "volume_db", -6.0, 2.0)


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


## Quitting while a loop plays leaves the decoded stream alive: stop everything
## and drop the streams before the tree goes away.
func _exit_tree() -> void:
	enabled = false
	for p in _pool:
		p.stop()
		p.stream = null
	for p in _pool3d:
		p.stop()
		p.stream = null
	for p in [_ambient, _ambient_b, _jet, _engine, _music]:
		if p != null:
			p.stop()
			p.stream = null
	_streams.clear()


func _id(id: String) -> String:
	return String(ALIASES.get(id, id))


func has_stream(id: String) -> bool:
	return _streams.has(_id(id))


func play(id: String, volume_db: float = -9.0, pitch: float = 1.0) -> void:
	var key := _id(id)
	if not enabled or not _streams.has(key):
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = _streams[key]
	p.volume_db = volume_db
	p.pitch_scale = clampf(pitch, 0.6, 1.6)
	p.play()


## A sound that comes from somewhere: a predator on his left is heard on his
## left, and quietens with distance.
func play_at(id: String, at: Vector3, volume_db: float = -6.0, pitch: float = 1.0) -> void:
	var key := _id(id)
	if not enabled or not _streams.has(key):
		return
	var p := _pool3d[_next3d]
	_next3d = (_next3d + 1) % _pool3d.size()
	p.stream = _streams[key]
	p.global_position = at
	p.volume_db = volume_db
	p.pitch_scale = clampf(pitch, 0.6, 1.6)
	p.play()


## A footfall on whatever he is standing on, never the same sample twice in a
## row, so walking does not turn into a loop.
func play_step(volume_db: float = -13.0) -> void:
	var set := _surface
	if set.is_empty():
		set = SURFACES["verdant"]
	# the sample before this one is never played again: a retry loop could still
	# land on it, so the candidate list is built without it instead
	var last := String(_recent_steps[_recent_steps.size() - 1]) if not _recent_steps.is_empty() else ""
	var pool: Array[String] = []
	for s in set:
		if String(s) != last:
			pool.append(String(s))
	if pool.is_empty():
		pool.append(last)
	var pick := String(pool[randi() % pool.size()])
	_recent_steps.append(pick)
	if _recent_steps.size() > 2:
		_recent_steps.pop_front()
	play(pick, volume_db, randf_range(0.94, 1.07))


func surface_name() -> String:
	return "dry"
