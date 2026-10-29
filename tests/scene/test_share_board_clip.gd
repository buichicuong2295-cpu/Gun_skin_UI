## Reward boards with long values: every board (board_layout.json + the 15 Dragon5Board layouts, a buff bonus count)
## shows a 999,999,999,999 reward and a 24-char Vietnamese name in full — a Cocos Text never clips its string.
## Each visible label: no clip_text cut, no wrap / overrun, its text on the screen; the Dragon5 gold icon after the
## number (user report: "1,320,000,000" read ",320,000,00").
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_share_board_clip.gd [shot_dir]
extends Node

const LONG_NAME := "Nguyễn Thị Hoàng Phượng9"  # 24 chars with diacritics
const BIG_REWARD := 999999999999.0
var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


## the drawn width of the label's string (its font, size and outline), whatever the label's box
static func _textWidth(l: Label) -> float:
	var ls := l.label_settings
	var font: Font = ls.font if ls and ls.font else l.get_theme_font("font")
	var fs: int = ls.font_size if ls else l.get_theme_font_size("font_size")
	return font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## every visible, non-empty label of the board is drawn whole and on the screen
func _checkLabels(tag: String, board: Control) -> void:
	var screen := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var bad := []
	for l in board.find_children("*", "Label", true, false):
		var lb := l as Label
		if not lb.is_visible_in_tree() or lb.text.strip_edges() == "" or lb.modulate.a < 0.01:
			continue
		var tw := _textWidth(lb)
		if lb.clip_text and tw > lb.size.x + 1:
			bad.append("%s clipped (%d > %d)" % [lb.name, tw, lb.size.x])
		if lb.autowrap_mode != TextServer.AUTOWRAP_OFF and lb.get_line_count() > 1:
			bad.append("%s wrapped" % lb.name)
		if lb.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING and tw > lb.size.x + 1:
			bad.append("%s trimmed" % lb.name)
		var r := lb.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, lb.size)
		if not screen.grow(1).encloses(r):
			bad.append("%s off screen %s" % [lb.name, r])
	# a rich text (JackpotBoard _txtReward): one line, inside its box
	for r in board.find_children("*", "RichTextLabel", true, false):
		var rt := r as RichTextLabel
		if not rt.is_visible_in_tree() or rt.get_parsed_text().strip_edges() == "":
			continue
		if rt.get_line_count() > 1 or rt.get_content_width() > rt.size.x + 1 or rt.get_content_height() > rt.size.y + 1:
			bad.append("%s rich text cut (%d lines, %dx%d in %s)" % [rt.name, rt.get_line_count(), rt.get_content_width(),
				rt.get_content_height(), rt.size])
	if not bad.is_empty():
		print("  ", tag, ": ", bad)
	_check("%s texts whole" % tag, bad.is_empty())


func _shot(shots: String, file: String) -> void:
	if shots == "":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shots.path_join(file))


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	ShareBoard.loadLayouts()
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.2, 0.35)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var abstract := ["DragonBoard", "SnakeBoard"]
	var i := 0
	for n in ShareBoard._layouts.keys():
		if n in abstract:
			continue
		var b := ShareBoard.create(n)
		root.add_child(b)
		b.setUserName(LONG_NAME)
		# every other board with the Than Long name style (a bigger font)
		if i % 2 == 0:
			b.setMemberShipLevel(MemberShipConstants.MEMBER_ID.THAN_LONG)
		b.setReward(BIG_REWARD)
		b.show_board(5.0)
		await get_tree().create_timer(0.5).timeout
		var reward := b.rewardLabel()
		_check("%s reward 999,999,999,999" % n, reward != null and reward.text == "999,999,999,999")
		if b._roles.has("_imgRewardBoard"):  # JackpotBoard: formatNumber(reward, 13) in the rich text
			var rt: CustomRichText = b._roles.get("_txtReward")
			_check("%s jackpot rich reward" % n, rt != null and rt.get_parsed_text().contains(MeowUtils.formatNumber(BIG_REWARD, 13, true)))
		_checkLabels(n, b)
		await _shot(shots, "clip_%s.png" % n.replace("@", "_"))
		b.free()
		i += 1
	# Dragon5Board (BoardConst board_12 .. 26): the ccs reward label (custom size 193 px) and its gold icon
	for bt in ShareBoard.DRAGON5_LAYOUTS:
		var tag := "Dragon5 %s" % ShareBoard.DRAGON5_LAYOUTS[bt]
		var b := ShareBoard.createDragon5(bt)
		# set up before it joins the tree, as showShareBoard (its ccs anchors not resolved yet)
		b.setUserName(LONG_NAME)
		b.setMemberShipLevel(MemberShipConstants.MEMBER_ID.CON_BANG if bt % 2 else 0)
		b.setReward(BIG_REWARD)
		root.add_child(b)
		b.show_board(5.0)
		await get_tree().create_timer(0.5).timeout
		var t: Label = b._roles["_textReward"]
		var icon: Control = b._roles["_iconGold"]
		var panel: Control = b._roles["_panelRewards"]
		_check("%s reward text" % tag, t.text == "999,999,999,999" and not t.clip_text)
		# layoutCenterXLabelWithIcon: label + 2 px + icon, centred on the panel
		var tr := t.get_global_rect()
		var ir := icon.get_global_rect()
		var pc := panel.get_global_rect().get_center().x
		_check("%s gold icon after the number" % tag, ir.position.x >= tr.end.x - 1
			and absf((tr.position.x + ir.end.x) * 0.5 - pc) < 2)
		_checkLabels(tag, b)
		await _shot(shots, "clip_dragon5_%s.png" % ShareBoard.DRAGON5_LAYOUTS[bt])
		b.free()
	# a buff bonus on a big reward: the counting label (ccs 175 px) draws the whole number
	for n in ["MermaidBoard", "KingDragonBoard"]:
		var b := ShareBoard.create(n)
		root.add_child(b)
		b.setUserName(LONG_NAME)
		b.setReward(BIG_REWARD)
		b.show_board(5.0)
		b.setBonusPercent(50, RoomConstants.FishType.FISH_TIENCAVANG)
		await get_tree().create_timer(3.0).timeout
		_check("%s bonus count ends at the reward" % n, b.getHighlightGold().getText() == "999,999,999,999")
		_checkLabels("%s bonus" % n, b)
		await _shot(shots, "clip_bonus_%s.png" % n)
		b.free()
	var d5 := ShareBoard.createDragon5(26)
	d5.setUserName(LONG_NAME)
	d5.setReward(1320000000)
	root.add_child(d5)
	d5.show_board(5.0)
	d5.setBonusPercent(20, RoomConstants.FishType.EARTH_DRAGON)
	await get_tree().create_timer(3.0).timeout
	_check("Dragon5 bonus hides the whole reward panel", not d5._roles["_panelRewards"].visible
		and d5.getHighlightGold().getText() == "1,320,000,000")
	_checkLabels("Dragon5 bonus", d5)
	await _shot(shots, "clip_bonus_Dragon5.png")
	d5.free()
	return _fail
