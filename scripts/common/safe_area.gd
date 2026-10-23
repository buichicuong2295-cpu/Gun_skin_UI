class_name SafeArea
extends RefCounted
## SafeArea — the screen insets of the notch / Dynamic Island (top) and the home indicator (bottom), in canvas units
## (the 640-wide design space), and the shift of the HUD groups that hug a screen edge out of them. Backgrounds keep
## filling the whole screen; only the edge HUD (lobby top bar / bottom menu, room HUD...) moves.
## The JS client has no safe-area handling (Cocos draws under the notch); on iPhones the lobby currencies and the
## bottom menu were under the notch / home indicator.
## Local test without a phone: env SAFE_AREA="<top>,<bottom>" (canvas px; an iPhone 14: 47 + 34 pt at 390 pt wide = about 77,56; Dynamic Island 59 pt = 97),
## e.g. RUNNER_WINDOW=450x975 SAFE_AREA=77,56 godot --path . res://tests/runner.tscn -- res://tests/scene/visual_safe_area.gd <dir>

const META := &"_safeAreaShift"

static var _forced := Vector2(-1, -1)


## tests: force the insets (top, bottom) in canvas px; Vector2(-1, -1) = back to the device / env value
static func force(insets: Vector2) -> void:
	_forced = insets


## Vector2(top, bottom) in canvas px (0, 0 on a screen without notch / desktop)
static func insets() -> Vector2:
	if _forced.x >= 0:
		return _forced
	var env := OS.get_environment("SAFE_AREA")
	if env != "":
		var p := env.split(",")
		return Vector2(float(p[0]), float(p[1]) if p.size() > 1 else 0.0)
	if not (OS.has_feature("ios") or OS.has_feature("android")):
		return Vector2.ZERO
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return Vector2.ZERO
	var safe := DisplayServer.get_display_safe_area()  # screen pixels
	var screen := DisplayServer.screen_get_size()
	if safe.size.y <= 0 or screen.y <= 0:
		return Vector2.ZERO
	# screen pixels -> window pixels -> canvas units (stretch canvas_items: the root's final transform scales the canvas)
	var win := Vector2(tree.root.size)
	var toWin := win.y / float(screen.y) if win.y > 0 else 1.0
	var scale: float = absf(tree.root.get_final_transform().get_scale().y)
	if scale <= 0.0:
		scale = 1.0
	var top := float(safe.position.y) * toWin / scale
	var bottom := float(screen.y - safe.end.y) * toWin / scale
	return Vector2(maxf(top, 0.0), maxf(bottom, 0.0))


## moves a top-edge HUD group down by the top inset (offsets: the anchors stay); idempotent
static func applyTop(node: Control) -> void:
	_shift(node, insets().x)


## moves a bottom-edge HUD group up by the bottom inset; idempotent
static func applyBottom(node: Control) -> void:
	_shift(node, -insets().y)


static func _shift(node: Control, dy: float) -> void:
	if node == null:
		return
	var done: float = node.get_meta(META, 0.0)
	var d := dy - done
	if is_zero_approx(d):
		return
	node.offset_top += d
	node.offset_bottom += d
	node.set_meta(META, dy)
