class_name MenuMusic
extends Node
## The main menu's music: loops TRACK on the "MenuMusic" bus for as long as the main menu is
## open (its Glossary and the host/join waiting are part of that screen). The main menu adds
## one; leaving the menu frees it, which stops the music.

const TRACK := "res://music/gambit_menu_music_1.mp3"
const BUS := &"MenuMusic"
const FADE_IN := 1.0
const SILENT_DB := -40.0
const VOLUME_DB := 0.0
## How much quieter it plays while something covers the menu (the Glossary), and how fast it
## eases there and back.
const QUIET_DB := -6.0
const QUIET_FADE := 0.4

var _player: AudioStreamPlayer
var _tween: Tween
var _quieted := false


func _ready() -> void:
	if not KeepsakeVfx.enabled() or not ResourceLoader.exists(TRACK):
		return   # headless runs (tests, background copies) stay silent
	GameSettings.ensure_loaded()
	var stream := (load(TRACK) as AudioStream).duplicate() as AudioStream   # the shared file never changes
	if stream is AudioStreamMP3 or stream is AudioStreamOggVorbis:
		stream.loop = true
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = int(stream.get_length() * stream.mix_rate)
	_player = AudioStreamPlayer.new()
	_player.stream = stream
	_player.bus = BUS if AudioServer.get_bus_index(BUS) >= 0 else &"Master"
	_player.volume_db = SILENT_DB
	add_child(_player)
	_player.play()
	_fade_to(_target_db(), FADE_IN)


## Plays a little quieter (QUIET_DB) while `on`, easing there and back.
func set_quieted(on: bool) -> void:
	_quieted = on
	_fade_to(_target_db(), QUIET_FADE)


func _target_db() -> float:
	return VOLUME_DB + (QUIET_DB if _quieted else 0.0)


func _fade_to(db: float, time: float) -> void:
	if _player == null:
		return
	if _tween != null:
		_tween.kill()
	_tween = _player.create_tween()
	_tween.tween_property(_player, "volume_db", db, time)
