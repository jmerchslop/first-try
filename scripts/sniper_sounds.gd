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
## FT28A: the Settings "Sniper volume" slider (0 to 1, default 1 = the volumes above). 0 mutes every sniper sound.
const MUTE_BELOW := 0.001
## FT28A: a live sniper sound still ringing when the killcam reaches the kill is faded out over this long, not cut.
const KILLCAM_FADE_S := 0.04

var fire_plays: int = 0
var bolt_plays: int = 0
var dry_plays: int = 0
var last_fire_take: int = 0
var last_fire_path: String = ""
var last_fire_volume_db: float = 0.0
var last_bolt_path: String = ""
var last_dry_path: String = ""
## FT28A: killcam replays of the kill shot.
var killcam_plays: int = 0
var last_killcam_take: int = 0
var last_killcam_path: String = ""
var last_killcam_volume_db: float = 0.0
## FT28A: Settings previews (fire take 01, played when the slider is let go).
var preview_plays: int = 0
var _fire_voices: Array[AudioStreamPlayer] = []
var _bolt_voice: AudioStreamPlayer
var _dry_voice: AudioStreamPlayer
var _streams: Dictionary = {}
var _warned: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _bolt_wait: float = -1.0
## FT28A: a sound that was playing when the killcam shot started, fading out: [voice, start_db, seconds_left].
var _fading: Array = []
## The sniper volume the playing voices were started with, so a slider move can rescale them.
var _applied_volume: float = -1.0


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
	_sync_volume()
	_tick_fades(delta)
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
	if muted():
		# Muted: nothing plays, but the take order still moves on so unmuting sounds the same as never muting.
		last_fire_take = next_take(last_fire_take, _rng.randf())
		_bolt_wait = BOLT_DELAY_S
		return false
	var take := next_take(last_fire_take, _rng.randf())
	var path := fire_path(take)
	var stream := _stream_for(path)
	_bolt_wait = BOLT_DELAY_S
	if stream == null or _fire_voices.is_empty():
		return false
	var voice := _pick_fire_voice()
	voice.stop()
	voice.stream = stream
	voice.volume_db = FIRE_VOLUME_DB + volume_offset_db()
	voice.pitch_scale = 1.0
	voice.play()
	fire_plays += 1
	last_fire_take = take
	last_fire_path = path
	last_fire_volume_db = voice.volume_db
	return true


func play_bolt() -> bool:
	if muted():
		return false
	var stream := _stream_for(bolt_path())
	if stream == null or _bolt_voice == null:
		return false
	_bolt_voice.stop()
	_bolt_voice.stream = stream
	_bolt_voice.volume_db = BOLT_VOLUME_DB + volume_offset_db()
	_bolt_voice.pitch_scale = 1.0
	_bolt_voice.play()
	bolt_plays += 1
	last_bolt_path = bolt_path()
	return true


func play_dry() -> bool:
	if muted():
		return false
	var stream := _stream_for(dry_path())
	if stream == null or _dry_voice == null:
		return false
	_dry_voice.stop()
	_dry_voice.stream = stream
	_dry_voice.volume_db = DRY_VOLUME_DB + volume_offset_db()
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



## FT28A: the slider value, 0 to 1.
func current_volume() -> float:
	if FirstTrySettings.live != null:
		return FirstTrySettings.live.sniper_volume
	return FirstTrySettings.DEFAULT_SNIPER_VOLUME


func muted() -> bool:
	return current_volume() <= MUTE_BELOW


## Added to each sound's own volume (fire -6, bolt -3, dry -2 dB). 100% adds 0, 50% adds about -6 dB.
func volume_offset_db() -> float:
	var volume := current_volume()
	if volume <= MUTE_BELOW:
		return -80.0
	return linear_to_db(volume)


func _all_voices() -> Array[AudioStreamPlayer]:
	var voices: Array[AudioStreamPlayer] = []
	voices.append_array(_fire_voices)
	if _bolt_voice != null:
		voices.append(_bolt_voice)
	if _dry_voice != null:
		voices.append(_dry_voice)
	return voices


## FT28A: moving the slider changes sounds that are already playing too (or stops them at 0).
func _sync_volume() -> void:
	var volume := current_volume()
	if is_equal_approx(volume, _applied_volume):
		return
	var first := _applied_volume < 0.0
	_applied_volume = volume
	if first:
		return
	for voice in _all_voices():
		if not voice.playing:
			continue
		if muted():
			voice.stop()
			continue
		var base := FIRE_VOLUME_DB
		if voice == _bolt_voice:
			base = BOLT_VOLUME_DB
		elif voice == _dry_voice:
			base = DRY_VOLUME_DB
		voice.volume_db = base + volume_offset_db()
	_fading.clear()


func _tick_fades(delta: float) -> void:
	if _fading.is_empty():
		return
	var keep: Array = []
	for entry in _fading:
		var voice := entry[0] as AudioStreamPlayer
		var left := float(entry[2]) - delta
		if left <= 0.0 or not voice.playing:
			voice.stop()
			continue
		voice.volume_db = float(entry[1]) + linear_to_db(left / KILLCAM_FADE_S)
		keep.append([voice, entry[1], left])
	_fading = keep


## FT28A: every sniper sound still playing fades out over KILLCAM_FADE_S and stops.
func fade_out_playing() -> void:
	for voice in _all_voices():
		if voice.playing and not _is_fading(voice):
			_fading.append([voice, voice.volume_db, KILLCAM_FADE_S])


func _is_fading(voice: AudioStreamPlayer) -> bool:
	for entry in _fading:
		if entry[0] == voice:
			return true
	return false


func fading_count() -> int:
	return _fading.size()


## FT28A: the killcam replays the kill shot with the same fire take that was heard live.
## It does not move the take order, does not queue the bolt, and plays at normal speed and pitch 1.0.
func play_killcam_fire(take: int) -> bool:
	if take < 1 or take > FIRE_TAKES or muted() or _fire_voices.is_empty():
		return false
	var path := fire_path(take)
	var stream := _stream_for(path)
	if stream == null:
		return false
	fade_out_playing()
	var voice := _pick_fire_voice_not_fading()
	voice.stop()
	voice.stream = stream
	voice.volume_db = FIRE_VOLUME_DB + volume_offset_db()
	voice.pitch_scale = 1.0
	voice.play()
	killcam_plays += 1
	last_killcam_take = take
	last_killcam_path = path
	last_killcam_volume_db = voice.volume_db
	return true


## FT28A: Settings preview. Fire take 01 at the current sniper volume, no bolt, take order untouched.
func play_preview() -> bool:
	if muted() or _fire_voices.is_empty():
		return false
	var stream := _stream_for(fire_path(1))
	if stream == null:
		return false
	var voice := _pick_fire_voice_not_fading()
	voice.stop()
	voice.stream = stream
	voice.volume_db = FIRE_VOLUME_DB + volume_offset_db()
	voice.pitch_scale = 1.0
	voice.play()
	preview_plays += 1
	return true


func _pick_fire_voice_not_fading() -> AudioStreamPlayer:
	for voice in _fire_voices:
		if not voice.playing:
			return voice
	for voice in _fire_voices:
		if _is_fading(voice):
			_drop_fade(voice)
			return voice
	return _pick_fire_voice()


func _drop_fade(voice: AudioStreamPlayer) -> void:
	var keep: Array = []
	for entry in _fading:
		if entry[0] != voice:
			keep.append(entry)
	_fading = keep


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
