class_name SafeArea
extends RefCounted
## SafeArea — iPhone notch / Dynamic Island and home indicator, as the JS client shows them: the whole game is drawn in
## the safe area and the notch / home bar are black bands (letterbox). The root window keeps its stretch (canvas_items,
## 640 wide) with the aspect of the safe area and KEEP: Godot centres the game and fills the rest in black, a band of
## (top + bottom) / 2 at each end, more than the notch / island itself (the safe inset also covers the status bar).
## Every screen / popup is covered at once (nothing to move per layout).
## Local test without a phone: env SAFE_AREA="<top>,<bottom>" in window pixels, e.g. an iPhone 15 Pro (59 + 34 pt,
## 393 pt wide) in a 450x975 window: SAFE_AREA=68,39 godot --path . --resolution 450x975

const DESIGN_WIDTH := 640


## (top, bottom) insets in window pixels: env SAFE_AREA, else the device's safe area (0, 0 on desktop)
static func windowInsets() -> Vector2:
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
	var toWin := float(tree.root.size.y) / float(screen.y) if tree.root.size.y > 0 else 1.0
	return Vector2(maxf(safe.position.y * toWin, 0.0), maxf((screen.y - safe.end.y) * toWin, 0.0))


## main._ready: the game in the safe area, black bands over the notch / home indicator (no-op without insets)
static func applyLetterbox() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var ins := windowInsets()
	if ins.x <= 0.0 and ins.y <= 0.0:
		return
	var win := Vector2(tree.root.size)
	var safeH := win.y - ins.x - ins.y
	if win.x <= 0.0 or safeH <= 0.0:
		return
	var root := tree.root
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = Vector2i(DESIGN_WIDTH, roundi(DESIGN_WIDTH * safeH / win.x))
	print("[SafeArea] insets top %.0f bottom %.0f px: game %s in the safe area, black bands" % [ins.x, ins.y,
		root.content_scale_size])
