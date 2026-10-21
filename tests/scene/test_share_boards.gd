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
		var reward: Label = b._roles["_textReward"].get_child(0)
		_check("%s reward text" % n, reward.text == "98,765,432")
		if shots != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(shots.path_join("board_%s.png" % n))
		await get_tree().create_timer(1.4).timeout
		_check("%s hidden after its life time" % n, not is_instance_valid(b))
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
