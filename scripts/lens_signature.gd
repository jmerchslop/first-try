class_name LensSignature
extends CanvasLayer

## FT24C2: the Autograph killcam. While the marker signs during an Autograph killcam,
## a signature is drawn onto the "lens" (the screen), stroke by stroke, in time with the marker.
## It stays on the lens until the replay ends.

const INK := Color("#1D4ED8")
const INK_WIDTH_PX := 9.0
## Width of the signature as a share of the screen width.
const SIGN_WIDTH_FRAC := 0.46
## Where the middle of the signature sits, as a share of the screen (x, y).
const SIGN_CENTER := Vector2(0.62, 0.64)
## Height of the signature relative to its width.
const SIGN_ASPECT := 0.42

var _strokes: Array[Line2D] = []
var _active := false
var _progress := 0.0


func _ready() -> void:
	layer = 2
	for stroke in signature_strokes():
		var line := Line2D.new()
		line.name = "Stroke%d" % _strokes.size()
		line.width = INK_WIDTH_PX
		line.default_color = INK
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		line.antialiased = true
		add_child(line)
		_strokes.append(line)
	visible = false
	var viewport := get_viewport()
	if viewport != null:
		viewport.size_changed.connect(_layout)


## The signature, in a box from (-0.5, -0.5) to (0.5, 0.5): a big opening loop, a wavy name line,
## and an underline swoosh. Three pen strokes.
static func signature_strokes() -> Array:
	var loop := PackedVector2Array()
	for i in 25:
		var a := -PI * 0.5 + TAU * float(i) / 24.0 * 1.15
		loop.append(Vector2(-0.36 + 0.11 * cos(a) * 0.9, 0.02 + 0.36 * sin(a)))
	var name_line := PackedVector2Array([
		Vector2(-0.30, 0.22), Vector2(-0.24, -0.02), Vector2(-0.19, 0.20), Vector2(-0.13, -0.10),
		Vector2(-0.08, 0.18), Vector2(-0.02, -0.04), Vector2(0.04, 0.17), Vector2(0.10, -0.12),
		Vector2(0.16, 0.14), Vector2(0.23, -0.02), Vector2(0.30, 0.08), Vector2(0.40, -0.06),
	])
	var swoosh := PackedVector2Array()
	for i in 17:
		var u := float(i) / 16.0
		swoosh.append(Vector2(-0.46 + 0.92 * u, 0.40 - 0.10 * sin(PI * u) + 0.04 * u))
	return [loop, name_line, swoosh]


## Starts a new Autograph killcam with a clean lens.
func begin() -> void:
	_active = true
	clear()


func end() -> void:
	_active = false
	clear()


func clear() -> void:
	_progress = 0.0
	for line in _strokes:
		line.clear_points()
	visible = false


## Shows the signature up to progress (0 = nothing, 1 = finished). Never goes backwards.
func set_progress(progress: float) -> void:
	if not _active:
		return
	_progress = maxf(_progress, clampf(progress, 0.0, 1.0))
	_layout()


func progress() -> float:
	return _progress


func is_showing() -> bool:
	return visible and _progress > 0.0


func stroke_count() -> int:
	return _strokes.size()


func point_count() -> int:
	var total := 0
	for line in _strokes:
		total += line.get_point_count()
	return total


func _layout() -> void:
	if not _active or _progress <= 0.0:
		visible = false
		return
	var screen := Vector2(1280, 720)
	var viewport := get_viewport()
	if viewport != null:
		screen = viewport.get_visible_rect().size
	var width := screen.x * SIGN_WIDTH_FRAC
	var size := Vector2(width, width * SIGN_ASPECT)
	var center := screen * SIGN_CENTER
	var strokes := signature_strokes()
	var count := strokes.size()
	for s in count:
		var source: PackedVector2Array = strokes[s]
		var from := float(s) / float(count)
		var to := float(s + 1) / float(count)
		var share := clampf((_progress - from) / (to - from), 0.0, 1.0)
		var line := _strokes[s]
		line.clear_points()
		if share <= 0.0:
			continue
		var shown := share * float(source.size() - 1)
		var whole := int(floor(shown))
		for i in whole + 1:
			line.add_point(center + source[i] * size)
		if whole + 1 < source.size():
			var frac := shown - float(whole)
			if frac > 0.0:
				line.add_point(center + source[whole].lerp(source[whole + 1], frac) * size)
	visible = true
