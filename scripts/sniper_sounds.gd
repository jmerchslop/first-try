class_name SniperSounds
extends Node

## FT27D: Foley's sniper sounds. A real shot plays one of three fire takes (never the same take twice in a row),
## and the bolt sound follows BOLT_DELAY_S later. A dry click plays when fire is pressed but the rifle is locked.
## Same style as ComboSounds: a few AudioStreamPlayer voices, no pitch randomizing, streams loaded once.
## At most MAX_VOICES sniper sounds play at once (two fire voices so one shot's tail is not cut off by the next).

const FOLDER := "res://assets/audio/sniper/"
const FIRE_TAKES := 3
const BOLT_FILE := "sniper_bolt_01.ogg"
const DRY_FILE := "sniper_dryfire_01.ogg"
const FIRE_VOICES := 2
const MAX_VOICES := 4
## The fire files peak at about -1 dBFS and the combo stingers at about -7 dBFS (then 80 percent volume, about -9 dBFS).
## These trims keep the shot the loudest thing in the mix, and leave room so a shot, the bolt and two combo stingers
## played together stay under 0 dBFS (checked offline against every stinger pair and offset). No pitch changes.
const FIRE_VOLUME_DB := -6.0
const BOLT_VOLUME_DB := -3.0
const DRY_VOLUME_DB := -2.0
const BOLT_DELAY_S := SniperRecoil.BOLT_START_S

var fire_plays: int = 0
var bolt_plays: int = 0
var dry_plays: int = 0
var last_fire_take: int = 0
var last_fire_path: String = ""
var last_fire_volume_db: float = 0.0
var last_bolt_path: String = ""
var last_dry_path: String = ""
var _fire_voices: Array[AudioStreamPlayer] = []
var _bolt_voice: AudioStreamPlayer
var _dry_voice: AudioStreamPlayer
var _streams: Dictionary = {}
var _warned: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _bolt_wait: float = -1.0


func _ready() -> void:
	# Real time, even while the Settings menu has the game paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for index in FIRE_VOICES:
		var voice := AudioStreamPlayer.new()
		voice.name = "FireVoice%d" % (index + 1)
		add_child(voice)
		_fire_voices.append(voice)
	_bolt_voice = AudioStreamPlayer.new()
	_bolt_voice.name = "BoltVoice"
	add_child(_bolt_voice)
	_dry_voice = AudioStreamPlayer.new()
	_dry_voice.name = "DryVoice"
	add_child(_dry_voice)
	# Load everything now so the first shot does not hitch.
	for take in range(1, FIRE_TAKES + 1):
		_stream_for(fire_path(take))
	_stream_for(bolt_path())
	_stream_for(dry_path())


func _process(delta: float) -> void:
	if _bolt_wait < 0.0:
		return
	_bolt_wait -= delta
	if _bolt_wait <= 0.0:
		_bolt_wait = -1.0
		play_bolt()


static func fire_path(take: int) -> String:
	return "%ssniper_fire_%02d.ogg" % [FOLDER, clampi(take, 1, FIRE_TAKES)]


static func bolt_path() -> String:
	return FOLDER + BOLT_FILE


static func dry_path() -> String:
	return FOLDER + DRY_FILE


## Which fire take (1 to 3) comes next. roll is a number from 0 to just under 1.
## After take N it is always one of the other two, so the same shot never plays twice in a row.
static func next_take(last: int, roll: float) -> int:
	var r := clampf(roll, 0.0, 0.9999)
	if last < 1 or last > FIRE_TAKES:
		return 1 + int(r * float(FIRE_TAKES))
	var step := 1 + int(r * float(FIRE_TAKES - 1))
	return ((last - 1 + step) % FIRE_TAKES) + 1


## For tests: makes the take order repeatable.
func seed_rng(value: int) -> void:
	_rng.seed = value


## A real shot. Starts the fire sound and queues the bolt sound. Returns true if a fire sound started.
func play_fire() -> bool:
	var take := next_take(last_fire_take, _rng.randf())
	var path := fire_path(take)
	var stream := _stream_for(path)
	_bolt_wait = BOLT_DELAY_S
	if stream == null or _fire_voices.is_empty():
		return false
	var voice := _pick_fire_voice()
	voice.stop()
	voice.stream = stream
	voice.volume_db = FIRE_VOLUME_DB
	voice.pitch_scale = 1.0
	voice.play()
	fire_plays += 1
	last_fire_take = take
	last_fire_path = path
	last_fire_volume_db = voice.volume_db
	return true


func play_bolt() -> bool:
	var stream := _stream_for(bolt_path())
	if stream == null or _bolt_voice == null:
		return false
	_bolt_voice.stop()
	_bolt_voice.stream = stream
	_bolt_voice.volume_db = BOLT_VOLUME_DB
	_bolt_voice.pitch_scale = 1.0
	_bolt_voice.play()
	bolt_plays += 1
	last_bolt_path = bolt_path()
	return true


func play_dry() -> bool:
	var stream := _stream_for(dry_path())
	if stream == null or _dry_voice == null:
		return false
	_dry_voice.stop()
	_dry_voice.stream = stream
	_dry_voice.volume_db = DRY_VOLUME_DB
	_dry_voice.pitch_scale = 1.0
	_dry_voice.play()
	dry_plays += 1
	last_dry_path = dry_path()
	return true


## The queued bolt sound is dropped (a new clip, a reset, the warm-up ending).
func cancel_bolt() -> void:
	_bolt_wait = -1.0


func bolt_pending() -> bool:
	return _bolt_wait >= 0.0


func playing_count() -> int:
	var count := 0
	for voice in _fire_voices:
		if voice.playing:
			count += 1
	if _bolt_voice != null and _bolt_voice.playing:
		count += 1
	if _dry_voice != null and _dry_voice.playing:
		count += 1
	return count


func voice_count() -> int:
	return _fire_voices.size() + 2


func _pick_fire_voice() -> AudioStreamPlayer:
	var oldest := _fire_voices[0]
	for voice in _fire_voices:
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
		push_warning("SniperSounds: could not load %s" % path)
	_streams[path] = stream
	return stream
