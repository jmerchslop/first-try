class_name LikeQuotaRun
extends RefCounted

## A ladder of clips. Beat the Like Quota or spend a try. Box Score tunes the numbers.

# Clip 1 is (300 + 250 + 150) x 3 = 2,100, so a 360 + Y-Y + any kill just clears it.
# A 360 no-scope with no settle bonus (1,800) is short.
const QUOTAS: Array[int] = [2100, 3500, 5000, 7500, 10000]
const QUOTA_STEP_AFTER := 2500
const TRIES_PER_CLIP := 3
const MISS_UNDER := "UNDER QUOTA"
const MISS_NO_KILL := "NO KILL"
const MISS_BAILED := "BAILED"

enum Result { PENDING, CLEARED, MISSED }

var clip_number := 1
var try_number := 1
var result := Result.PENDING
var miss_reason := ""
var clip_likes := 0
var run_likes := 0
var clips_cleared := 0
var run_over := false
var best_clips := 0
var best_run_likes := 0
var runs_started := 1
var last_note := ""


static func quota_for(clip: int) -> int:
	var number := maxi(clip, 1)
	if number <= QUOTAS.size():
		return QUOTAS[number - 1]
	return QUOTAS[4] + QUOTA_STEP_AFTER * (number - 5)


static func format_likes(value: int) -> String:
	var digits := str(absi(value))
	var text := ""
	var count := 0
	for index in range(digits.length() - 1, -1, -1):
		if count == 3:
			text = "," + text
			count = 0
		text = digits[index] + text
		count += 1
	return text


func quota() -> int:
	return quota_for(clip_number)


func resolve_kill(likes: int) -> bool:
	if result != Result.PENDING:
		return false
	clip_likes = likes
	last_note = ""
	if likes >= quota():
		result = Result.CLEARED
		clips_cleared += 1
		run_likes += likes
	else:
		result = Result.MISSED
		miss_reason = MISS_UNDER
	_note_resolve()
	return true


func resolve_no_kill(bailed := false) -> bool:
	if result != Result.PENDING:
		return false
	result = Result.MISSED
	miss_reason = MISS_BAILED if bailed else MISS_NO_KILL
	clip_likes = 0
	_note_resolve()
	return true


func on_teleport(left_pad: bool, airborne: bool) -> void:
	if result == Result.PENDING and not left_pad:
		return
	if result == Result.PENDING and left_pad:
		resolve_no_kill(airborne)
		if airborne:
			last_note = "BAILED - RUN OVER" if run_over else "BAILED - TRY USED"
	if result == Result.CLEARED:
		clip_number += 1
		try_number = 1
	elif result == Result.MISSED and not run_over:
		try_number += 1
	elif result == Result.MISSED and run_over:
		clip_number = 1
		try_number = 1
		run_likes = 0
		clips_cleared = 0
		runs_started += 1
	result = Result.PENDING
	miss_reason = ""
	clip_likes = 0
	run_over = false


func hud_line() -> String:
	return "CLIP %d   QUOTA %s   TRY %d/%d" % [clip_number, format_likes(quota()), try_number, TRIES_PER_CLIP]


func run_line() -> String:
	var word := "CLIP" if best_clips == 1 else "CLIPS"
	var body := "RUN %s   BEST %d %s" % [format_likes(run_likes), best_clips, word]
	if last_note != "":
		return "%s   %s" % [last_note, body]
	return body


func banner_title() -> String:
	if result == Result.CLEARED:
		return "CLIP %d CLEARED!" % clip_number
	if result == Result.MISSED and run_over:
		return "RUN OVER"
	return "QUOTA MISSED"


func banner_likes_line() -> String:
	return "LIKES %s / QUOTA %s" % [format_likes(clip_likes), format_likes(quota())]


func banner_run_line() -> String:
	if result == Result.CLEARED:
		var next_clip := clip_number + 1
		return "RUN %s   NEXT: CLIP %d  QUOTA %s" % [format_likes(run_likes), next_clip, format_likes(quota_for(next_clip))]
	if result == Result.MISSED and run_over:
		var word := "CLIP" if clips_cleared == 1 else "CLIPS"
		return "%s   CLEARED %d %s   RUN %s   BEST %d" % [miss_reason, clips_cleared, word, format_likes(run_likes), best_clips]
	var left := TRIES_PER_CLIP - try_number
	var left_word := "1 TRY LEFT" if left == 1 else "%d TRIES LEFT" % left
	return "%s   %s" % [miss_reason, left_word]


func retry_hint() -> String:
	if result == Result.CLEARED:
		return "R NEXT CLIP"
	if result == Result.MISSED and run_over:
		return "R NEW RUN"
	if result == Result.MISSED:
		return "R TRY AGAIN"
	return "R RETRY"


func _note_resolve() -> void:
	if result == Result.MISSED:
		run_over = try_number >= TRIES_PER_CLIP
	best_clips = maxi(best_clips, clips_cleared)
	best_run_likes = maxi(best_run_likes, run_likes)
