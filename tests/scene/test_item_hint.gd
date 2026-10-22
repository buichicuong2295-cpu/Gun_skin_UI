## ItemHint (src/base/ui/ItemHint.js, JS update 847b77248c): the gift bundle marker (Event15Utils.getGiftBundleHint)
## -> title + grid of item cells (2 columns, bubble resized, the coupon boosted amount in green), a tap on a cell opens
## a nested hint over the bubble (the bubble stays shown), hide clears the grid + nested hint, a normal item after it
## gets the default width back; showGifts; the wings preview (+ super mode skins cycle). Also the shared utils of the
## update: ActionUtils.collectItems / GameUtils.collectItem still report done with nothing to fly, StrUtils.capitalizeFirst,
## HtmlText.getDefaultOutline.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_item_hint.gd [shot_dir]
extends Node

const IID := ItemConstants.ITEM_ID
const MARKER := -9001  # Event15Utils.GIFT_BUNDLE_MARKER_ID.OFFER_1ST

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _shot(file: String) -> void:
	if _shots == "":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_shots)
	get_viewport().get_texture().get_image().save_png(_shots.path_join(file))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	var screen := Control.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	var scene0 := get_tree().current_scene
	get_tree().root.add_child.call_deferred(screen)
	await get_tree().process_frame
	get_tree().current_scene = screen

	var delegate := ItemHintDelegate.new(screen)
	var hint := delegate.getHint()
	var originW: float = (hint._layoutContent.get_meta(&"_originSize") as Vector2).x

	# ---- the gift bundle marker
	Event15Utils._registerGiftBundleHint(MARKER, "Quà nạp lần đầu",
		[{"id": IID.GOLD, "amount": 110000, "isCouponBoosted": true}, {"id": IID.GEM, "amount": 50},
		{"id": IID.MEDAL, "amount": 3}])
	delegate.showItemHint(MARKER, -1, Vector2(240, 500))
	await _wait(0.5)
	var cells: Array = hint.getGiftBundleCells()
	_check("bundle: 3 cells in the grid, marker id, title", cells.size() == 3 and hint.getCurrentItemID() == MARKER
		and hint._txtItemName.text == "Quà nạp lần đầu" and is_instance_valid(hint._giftBundleGrid))
	_check("bundle: bubble 250 x (44 + 2 rows * 78 + 16)", is_equal_approx(hint._layoutContent.size.x, 250)
		and is_equal_approx(hint._layoutContent.size.y, 216))
	var c0: ItemCell = cells[0] if cells.size() > 0 else null
	var c1: ItemCell = cells[1] if cells.size() > 1 else null
	var c2: ItemCell = cells[2] if cells.size() > 2 else null
	_check("bundle: coupon boosted amount green, the others yellow", c0 and c1
		and Utility._settings(c0.getTxtAmount()).font_color.is_equal_approx(Color("#12ff00"))
		and Utility._settings(c1.getTxtAmount()).font_color.is_equal_approx(Color("#ffff00")))
	_check("bundle: 2 per row (row 1 side by side, the third centred below)", c0 and c1 and c2
		and is_equal_approx(c0.position.y, c1.position.y) and c2.position.y > c0.position.y
		and is_equal_approx(c1.position.x - c0.position.x, 110) and is_equal_approx(c2.position.x, 125))
	await _shot("item_hint_bundle.png")

	# ---- a tap on a cell: the nested hint over the bubble, the bubble stays
	if c1:
		var centre := c1.get_global_transform_with_canvas().origin
		_check("bundle: a press on an icon does not close the bubble",
			hint._isPressOnBundleIcon(c1.getImgItem().get_global_transform_with_canvas() * (c1.getImgItem().size * 0.5)))
		_check("bundle: a press elsewhere closes it", not hint._isPressOnBundleIcon(Vector2(5, 5)))
		hint._showNestedItemDesc(IID.GEM, c1.get_global_transform().origin)
		await _wait(0.5)
		var nested := hint.getNestedHint()
		_check("nested hint: own ItemHint child of the bubble, gem, z over the bubble, bubble still shown", nested != null
			and nested.get_parent() == hint and nested.getCurrentItemID() == IID.GEM and nested.z_index == ItemHint.NESTED_HINT_Z
			and nested.visible and hint.visible and hint._isShown and centre != Vector2.ZERO)
		await _shot("item_hint_bundle_nested.png")
	hint.quickHide()
	await get_tree().process_frame
	_check("hide: grid + nested hint cleared", hint.getGiftBundleCells().is_empty() and hint._giftBundleGrid == null
		and hint.getNestedHint() == null)

	# ---- a normal item after it: default width, no grid
	delegate.showItemHint(IID.GEM, -1, Vector2(240, 500))
	await _wait(0.4)
	_check("normal item: default width back, no grid", is_equal_approx(hint._layoutContent.size.x, originW)
		and hint._giftBundleGrid == null and hint.getPreview() == null)
	hint.quickHide()

	# ---- showGifts
	hint.position = Vector2(30, 300)
	hint.showGifts("Rewards", [{"id": IID.GOLD, "amount": 1000}, {"id": IID.GEM, "amount": 2}], 5)
	await _wait(0.4)
	_check("showGifts: 2 cells, below the anchor (bottom), shifted right at the left edge",
		hint.getGiftBundleCells().size() == 2 and hint._alignY == -1 and hint._alignX == 1
		and is_equal_approx(hint._layoutContent.size.y, 44 + 78 + 16))
	hint.quickHide()

	# ---- wings preview
	var wingId := 30070  # spine wings with super mode skins
	if ItemsManager.getInstance().checkItemCategory(wingId, ItemConstants.CATEGORY.WING) and Wings.has(wingId):
		hint.position = Vector2(240, 500)
		hint.show_hint(wingId, -1)
		await _wait(0.5)
		var preview := hint.getPreview()
		_check("wings: preview built (rotated -90, scale 0.45), the bubble 180 taller",
			preview != null and is_equal_approx((preview as Node2D).rotation_degrees, -90)
			and is_equal_approx((preview as Node2D).scale.x, 0.45)
			and hint._layoutContent.size.y >= 90 + 40 + 180 - 0.5)
		await _shot("item_hint_wings.png")
		hint.quickHide()
		_check("wings: preview cleared on hide", hint.getPreview() == null and hint._previewContainer == null)
	else:
		_check("wings item 30070 configured", false)

	# ---- utils
	var done := [0]
	ActionUtils.collectItems(screen, "x", ["gold.png"], 0, Vector2.ZERO, Vector2.ZERO, Callable(), 1.0, null, null,
		func(): done[0] += 1, Callable(), 0.1)
	GameUtils.collectItem(IID.GOLD, 100, Vector2.ZERO, null, screen, 0.1, func(): done[0] += 10)
	await _wait(0.4)
	_check("collectItems (amount 0) / collectItem (no target) still call back", done[0] == 11)
	_check("StrUtils.capitalizeFirst", StrUtils.capitalizeFirst("ăn cá") == "Ăn cá" and StrUtils.capitalizeFirst("") == ""
		and StrUtils.capitalizeFirst(null) == "")
	var html := HtmlText.new()
	html.setDefaultOutline(Color.RED, 2)
	var outline := html.getDefaultOutline()
	_check("HtmlText.getDefaultOutline", outline["color"] == Color.RED and outline["size"] == 2)
	html.free()

	get_tree().current_scene = scene0
	screen.queue_free()
	return _fail
