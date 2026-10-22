## Reward boards from board_layout.json: every captured board builds, takes a name / reward, shows and hides.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_share_boards.gd [shot_dir]
extends Node

var _fail := 0


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func run() -> int:
	var args := OS.get_cmdline_user_args()
	var shots: String = args[1] if args.size() > 1 and DisplayServer.get_name() != "headless" else ""
	ShareBoard.loadLayouts()
	var names: Array = ShareBoard._layouts.keys()
	_check("layouts loaded (%d)" % names.size(), names.size() >= 30)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.2, 0.35)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var built := 0
	var abstract := ["DragonBoard", "SnakeBoard"]  # bases without a board image (subclasses set it)
	for n in names:
		if n in abstract:
			continue
		var b := ShareBoard.create(n)
		if b == null or b._board == null:
			print("  no board node: ", n)
			continue
		root.add_child(b)
		b.setUserName("Ngư dân 123")
		b.setReward(1234567)
		built += 1
		b.queue_free()
	_check("boards built %d/%d" % [built, names.size() - abstract.size()], built == names.size() - abstract.size())
	# golden mermaid skins 4 .. 6 (MermaidBoard.setFishSkinId): their own board picture
	for i in 3:
		var sk := ShareBoard.create("MermaidBoard@%d" % (5404 + i))
		var tex: Texture2D = sk._board.texture if sk and sk._board is TextureRect else null
		_check("mermaid skin %d board" % (4 + i), tex != null and tex == ResMgr.getFrame("room_catch_tiencavang_%d.png" % (i + 1)))
		if sk:
			sk.free()
	for n in ["FrogBoard", "WhealthFishBoard", "MermaidBoard", "MermaidBoard@5405", "OctopusMermaidBoard", "KingDragonBoard", "FestivalFishBoard"]:
		var b := ShareBoard.create(n)
		root.add_child(b)
		b.setUserName("Ngư dân 123")
		b.setReward(98765432)
		b.show_board(0.6)
		await get_tree().create_timer(0.5).timeout
		var reward: Label = b.rewardLabel()
		_check("%s reward text" % n, reward.text == "98,765,432")
		if shots != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shots.path_join("board_%s.png" % n))
		await get_tree().create_timer(1.4).timeout
		_check("%s hidden after its life time" % n, not is_instance_valid(b))
	# the Than Long / Con Bang name style on the board (MemberShipNameEffect): bigger, the rank's shader; others plain
	var fb := ShareBoard.create("FestivalFishBoard")
	root.add_child(fb)
	fb.setUserName("Ngư dân 123")
	var nameLabel: Label = fb._roles["_textName"]
	var size0: int = Utility._settings(nameLabel).font_size
	_check("plain rank: no name effect", fb.setMemberShipLevel(2) == null and nameLabel.material == null)
	_check("Than Long name effect on the board", fb.setMemberShipLevel(MemberShipConstants.MEMBER_ID.THAN_LONG) == nameLabel
		and nameLabel.material != null and Utility._settings(nameLabel).font_size > size0)
	fb.queue_free()
	# MegalotBoard is a SpineBoard (025723b11d): the jelly spine waits on "animation" while scaling in, the info
	# fades in after
	var meg := ShareBoard.create("MegalotBoard")
	root.add_child(meg)
	meg.setUserName("Ngư dân 123")
	meg.setReward(5000000)
	meg.show_board(0.6)
	var title: Control = meg._roles.get("_title")
	_check("megalot board spine", meg.getBoardSpine() != null
		and meg.getBoardSpine().get_animation_state().get_current(0).get_animation().get_name() == "animation")
	_check("megalot info hidden while scaling in", title != null and title.modulate.a == 0.0
		and meg.getBoardSpine().get_animation_state().get_time_scale() == 0.0)
	await get_tree().create_timer(0.95).timeout
	_check("megalot info faded in, spine plays", is_instance_valid(meg) and title.modulate.a > 0.99
		and meg.getBoardSpine().get_animation_state().get_time_scale() == 1.0)
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("board_MegalotBoard.png"))
	await get_tree().create_timer(1.2).timeout
	_check("megalot board hidden", not is_instance_valid(meg))
	# a buff bonus: the "+50%" badge pops and the reward counts up from 2,000,000 to 3,000,000
	var mb := ShareBoard.create("MermaidBoard")
	root.add_child(mb)
	mb.setUserName("Ngư dân 123")
	mb.setReward(3000000)
	mb.show_board(4.0)
	mb.setBonusPercent(50, RoomConstants.FishType.FISH_TIENCAVANG)
	await get_tree().create_timer(0.3).timeout
	_check("bonus count starts at the reward without the bonus", mb.getHighlightGold() != null and mb.getHighlightGold().getText() == "2,000,000")
	await get_tree().create_timer(2.6).timeout
	_check("bonus badge +50%", mb.getBonusWidget().visible and (mb.getBonusWidget().ui("_txtPercent0") as Label).text == "+50%")
	_check("bonus count ends at the reward", mb.getHighlightGold().getText() == "3,000,000")
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shots.path_join("board_bonus.png"))
	mb.queue_free()
	return _fail
