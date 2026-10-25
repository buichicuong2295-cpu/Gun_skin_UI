## TutorialPopupRewards feature rows (tutorial v2 end, the lobby): 1 / 2 / 3 / 5 features, without and with gifts.
## The icons + names stay between the "unlocked" text and the OK button and inside the bubble; the streak icon has
## the lobby streak icon (EventItemStreak) inside.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_tutorial_rewards_layout.gd [shot_dir]
extends Node

const F := UnlockFeatureData.FEATURE_ID
const IID := ItemConstants.ITEM_ID

var _fail := 0
var _shots := ""


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


## the control's box on the canvas (scale included, no rotation)
func _rect(c: Control) -> Rect2:
	var t := c.get_global_transform_with_canvas()
	return Rect2(t.origin, t.basis_xform(c.size)).abs()


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 and args[1] != "-" else ""
	var cases := [
		["1", [F.QUEST], false],
		["2", [F.QUEST, F.STREAK], false],
		["3", [F.QUEST, F.STREAK, F.EVENT_23], false],
		["5", [F.QUEST, F.STREAK, F.EVENT_23, F.SHOP, F.WHEEL], false],
		["3_gifts", [F.QUEST, F.STREAK, F.EVENT_23], true],
	]
	var lobbyStreak := EventItemStreak.new()
	add_child(lobbyStreak)
	for c in cases:
		var tag: String = c[0]
		var popup := TutorialPopupRewards.showPopup(self, Callable())
		var gifts := []
		if c[2]:
			gifts = [ItemGiftData.create(IID.GOLD, 20000), ItemGiftData.create(IID.SPEED_UP, 3)]
		popup.setGifts(gifts)
		popup.setListFeature(c[1])
		await get_tree().create_timer(0.7).timeout
		var icons: Array = popup.getListIconFeature()
		var btn := _rect(popup.ui("_btnOk") as Control)
		var bubble := _rect(popup.ui("_imgPannel") as Control)
		var txt := popup.ui("_txtUnlocks") as Label
		var txtR := _rect(txt)
		var sy := txtR.size.y / txt.size.y
		var txtBottom := txtR.position.y + sy * TextUtils.wrappedHeight(txt, txt.text, txt.size.x, TextUtils.defaultFontSize(txt))
		var clearBtn := true
		var clearTxt := true
		var inBubble := true
		for icon in icons:
			var name := _rect(icon.ui("_txtName") as Control)
			var img := _rect(icon.ui("_imgIcon") as Control)
			var nameW := TextUtils.textWidth(icon.ui("_txtName"), icon.ui("_txtName").text,
				(icon.ui("_txtName") as Label).label_settings.font_size) * name.size.x / (icon.ui("_txtName") as Control).size.x
			var nameX := name.get_center().x
			clearBtn = clearBtn and name.end.y <= btn.position.y
			clearTxt = clearTxt and img.position.y >= txtBottom
			inBubble = inBubble and img.position.y >= bubble.position.y and name.end.y <= bubble.end.y \
				and nameX - nameW * 0.5 >= bubble.position.x and nameX + nameW * 0.5 <= bubble.end.x
		_check(tag + ": %d icons" % icons.size(), icons.size() == (c[1] as Array).size())
		_check(tag + ": names above the OK button", clearBtn)
		_check(tag + ": icons under the text", clearTxt)
		_check(tag + ": inside the bubble", inBubble)
		if (c[1] as Array).has(F.STREAK):
			var streak: Control = icons[(c[1] as Array).find(F.STREAK)]
			_check(tag + ": streak icon has the lobby streak icon", streak.ui("_imgIcon").get_children().any(
				func(n): return n is EventItemStreak))
			_check(tag + ": the lobby's streak icon stays StreakManager's", StreakManager.getInstance().getIcon() == lobbyStreak)
		await _shot("tut_rewards_" + tag)
		popup.queue_free()
		await get_tree().process_frame
	_check("the lobby's streak icon kept after the popups", StreakManager.getInstance().getIcon() == lobbyStreak)
	lobbyStreak.queue_free()
	return _fail
