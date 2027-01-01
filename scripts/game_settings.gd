class_name GameSettings
extends Node
## Graphics and input settings. Every level changes something measurable.

signal changed

const LEVELS := ["Low", "Medium", "High"]

var quality := 1
var resolution_scale := 1.0
var particle_scale := 1.0
var mouse_sensitivity := 1.0
var master_volume := 0.8
## Separate levels, because music at the effect level is the usual way a mix
## goes wrong. Saved with the run.
var music_volume := 0.55
var sfx_volume := 0.85
var ambience_volume := 0.7


func quality_name() -> String:
	return LEVELS[clampi(quality, 0, 2)]


func set_quality(level: int) -> void:
	quality = clampi(level, 0, 2)
	match quality:
		0:
			resolution_scale = 0.7
			particle_scale = 0.45
		1:
			resolution_scale = 0.9
			particle_scale = 1.0
		_:
			resolution_scale = 1.0
			particle_scale = 1.5
	changed.emit()


func apply(viewport: Viewport, world: World, player: Player) -> void:
	if viewport:
		viewport.scaling_3d_scale = resolution_scale
	if world:
		world.apply_quality(quality)
		if world.weather:
			world.weather.amount = int(float(world.weather.amount) * particle_scale)
	if player:
		player.jet_particles.amount = int(90.0 * particle_scale)


func to_dict() -> Dictionary:
	return {"quality": quality, "resolution_scale": resolution_scale, "particle_scale": particle_scale,
		"mouse_sensitivity": mouse_sensitivity, "music_volume": music_volume,
		"sfx_volume": sfx_volume, "ambience_volume": ambience_volume}


## Steps one level up through 0, 10, ... 100 and wraps, so one key covers the
## whole range without a slider.
func step_volume(kind: String) -> float:
	match kind:
		"music":
			music_volume = snappedf(fmod(music_volume + 0.1, 1.1), 0.1)
			return music_volume
		"sfx":
			sfx_volume = snappedf(fmod(sfx_volume + 0.1, 1.1), 0.1)
			return sfx_volume
		"amb":
			ambience_volume = snappedf(fmod(ambience_volume + 0.1, 1.1), 0.1)
			return ambience_volume
	return 1.0


func from_dict(d: Dictionary) -> void:
	set_quality(int(d.get("quality", 1)))
	mouse_sensitivity = float(d.get("mouse_sensitivity", 1.0))
	music_volume = clampf(float(d.get("music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(d.get("sfx_volume", sfx_volume)), 0.0, 1.0)
	ambience_volume = clampf(float(d.get("ambience_volume", ambience_volume)), 0.0, 1.0)
