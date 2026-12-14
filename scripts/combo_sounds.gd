class_name ComboSounds
extends Node

## Plays Foley's combo stingers. One short sound each time a new trick joins the combo chain:
## the 1st trick plays take 01, the 2nd plays take 02, and the 3rd or later plays take 03.
## (The same trick twice in a row stays silent; the controller decides that.)
## Two sets are in the game (a = vinyl scratch, h = metal riff). FirstTrySettings.combo_set picks one.
## At most MAX_VOICES stingers play at once, so a fast chain never turns into a wall of noise.

const FOLDER := "res://assets/audio/combo/"
const SET_SCRATCH := "a"
const SET_METAL := "h"
const STEPS := 3
const MAX_VOICES := 2
const MUTE_BELOW := 0.001

var plays: int = 0
var last_step: int = 0
var last_path: String = ""
var last_volume_db: float = 0.0
var _voices: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _warned: Dictionary = {}


func _ready() -> void:
	# The Settings menu pauses the game; its preview sound must still play.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for index in MAX_VOICES:
		var voice := AudioStreamPlayer.new()
		voice.name = "Voice%d" % (index + 1)
		add_child(voice)
		_voices.append(voice)


static func step_for_count(trick_count: int) -> int:
	return clampi(trick_count, 1, STEPS)


static func path_for(set_id: String, step: int) -> String:
	return "%scombo_%s_%02d.ogg" % [FOLDER, set_id, clampi(step, 1, STEPS)]


func current_set() -> String:
	if FirstTrySettings.live != null:
		return FirstTrySettings.live.combo_set
	return FirstTrySettings.DEFAULT_COMBO_SET


func current_volume() -> float:
	if FirstTrySettings.live != null:
		return FirstTrySettings.live.combo_volume
	return FirstTrySettings.DEFAULT_COMBO_VOLUME


## trick_count is how many tricks are in the chain right now. Returns true if a stinger started.
func play_step(trick_count: int) -> bool:
	var step := step_for_count(trick_count)
	var volume := current_volume()
	if volume <= MUTE_BELOW or _voices.is_empty():
		return false
	var path := path_for(current_set(), step)
	var stream := _stream_for(path)
	if stream == null:
		return false
	var voice := _pick_voice()
	voice.stop()
	voice.stream = stream
	voice.volume_db = linear_to_db(volume)
	voice.play()
	plays += 1
	last_step = step
	last_path = path
	last_volume_db = voice.volume_db
	return true


func playing_count() -> int:
	var count := 0
	for voice in _voices:
		if voice.playing:
			count += 1
	return count


func voice_count() -> int:
	return _voices.size()


## A free voice if there is one, otherwise the voice that has been playing the longest.
func _pick_voice() -> AudioStreamPlayer:
	var oldest := _voices[0]
	for voice in _voices:
		if not voice.playing:
			return voice
		if voice.get_playback_position() > oldest.get_playback_position():
			oldest = voice
	return oldest


func _stream_for(path: String) -> AudioStream:
	if _streams.has(path):
		return _streams[path] as AudioStream
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	if stream == null and not _warned.has(path):
		_warned[path] = true
		push_warning("ComboSounds: could not load %s" % path)
	_streams[path] = stream
	return stream
