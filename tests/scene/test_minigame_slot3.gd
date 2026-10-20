## Offline test of the mini-game menu and Slot 3 (Oracle Sphere): fake server packets drive enter / spin (lose, x3
## small reward, x3 board, jackpot) / jackpot info / use item, checks the UI state; screenshots with a window.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/test_minigame_slot3.gd [shot_dir]
extends Node

const MID := MiniGameConstants.MINIGAME_ID

var _fail := 0
var _shots := ""
var _screen: Control = null


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


func _shot(name: String) -> void:
	if _shots == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(name + ".png"))


## server packet bytes: header (controller, cmd, error) + body written by fn(StreamPeerBuffer)
func _packet(cmd: int, fn: Callable) -> PackedByteArray:
	var b := StreamPeerBuffer.new()
	b.big_endian = true
	b.put_8(0)
	b.put_16(cmd)
	b.put_8(0)
	fn.call(b)
	return b.data_array


func _send(cmd: int, fn: Callable) -> void:
	SlotThreeNetworkHandler.getInstance().onGameMessage(cmd, _packet(cmd, fn))


func _enterBody(b: StreamPeerBuffer) -> void:
	b.put_double(5000000)  # jackpot
	b.put_double(1000000)  # max bet
	b.put_double(1000); b.put_double(1000000)  # min / max gold
	var bets := [1000, 10000, 100000, 1000000]
	b.put_16(bets.size())
	for v in bets:
		b.put_double(v)
	b.put_16(18)
	for i in range(1, 19):
		b.put_32(i); b.put_double(i * 2); b.put_8(1 if i == 12 else 0)
	b.put_32(3); b.put_32(40)  # level, exp %


func _spinBody(iconID: int, prize: float, numIcon: int) -> Callable:
	return func(b: StreamPeerBuffer):
		b.put_32(iconID); b.put_8(1 if iconID == 12 else 0); b.put_double(prize); b.put_double(1000)
		b.put_double(5100000); b.put_double(25); b.put_32(3); b.put_32(45); b.put_8(numIcon)


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	_screen = Control.new()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child.call_deferred(_screen)
	await get_tree().process_frame
	get_tree().current_scene = _screen

	var me := LobbyModule.getInstance().getMyUserInfo()
	me["gold"] = 2000000.0
	me["level"] = 60
	me["levelReborn"] = 0
	me["ticket"] = 100
	me["userId"] = 41
	UserData.currentUserId = 41
	var data: Dictionary = LobbyModule.getInstance()._data
	data["SLOT_THREE_AVAILABLE"] = true
	for k in ["MINIGAME1_LIMIT_LEVEL", "MINIGAME2_LIMIT_LEVEL", "MINIGAME3_LIMIT_LEVEL"]:
		data[k] = 10
	data["MINIGAME5_LIMIT_LEVEL"] = 100
	data["MIN_GOLD_MINIGAME"] = 1000
	data["MIN_GEM_MINIGAME"] = 1
	for k in ["USE_ENDLESS_BOSS", "MINIGAME2_TICKET", "MINIGAME2_GOLD", "MINIGAME3_SERVICE", "MINIGAME5_SERVICE"]:
		SystemModule.GAME_FUNCTION[k] = true
	UnlockFeatureNetworkHandler.getInstance().onGameMessage(PacketId.FEATURE_LEVEL_REQUIRE,
		_packet(PacketId.FEATURE_LEVEL_REQUIRE, func(b: StreamPeerBuffer):
			b.put_8(2); b.put_32(UnlockFeatureData.FEATURE_ID.SLOT3); b.put_32(50)
			b.put_32(UnlockFeatureData.FEATURE_ID.ENDLESS_BOSS); b.put_32(70)))

	# ── menu
	_check("unlock level slot3", UnlockFeatureData.getInstance().getLevelRequired(UnlockFeatureData.FEATURE_ID.SLOT3) == 50)
	var ids := MiniGameManager.getInstance().getMiniGameIds()
	_check("menu ids", ids == [MID.ENDLESS_BOSS, MID.SLOT_THREE, MID.DICE_GAME_GEM, MID.DICE_GAME_GOLD, MID.FLIP_FISH, MID.BINGO])
	ScreenMgr._current = _screen  # getCurrScreen for showMenu / collectItems
	MiniGameManager.getInstance().showMenu()
	await _wait(1.2)
	var menu: MiniGameMenu = MiniGameManager.getInstance().getMenu()
	_check("menu shown", menu != null and menu._items.size() == 6)
	var slotItem: MiniGameSingleItem = menu.getBtnMinigame(MID.SLOT_THREE) if menu else null
	var bingoItem: MiniGameSingleItem = menu.getBtnMinigame(MID.BINGO) if menu else null
	var boss: MiniGameSingleItem = menu.getBtnMinigame(MID.ENDLESS_BOSS) if menu else null
	_check("slot item unlocked", slotItem != null and not slotItem._textRequiredLevel.visible)
	_check("bingo item locked (lv 100)", bingoItem != null and bingoItem._textRequiredLevel.visible and bingoItem._btn.disabled)
	_check("endless boss locked (lv 70)", boss != null and boss._textRequiredLevel.visible)
	_check("grid: 2 columns", slotItem != null and boss != null and absf(slotItem.position.y - boss.position.y) < 1
		and slotItem.position.x > boss.position.x)
	_check("items inside screen", menu._items.all(func(it): return it.position.y >= -it.size.y * 0.5 and it.position.y + it.size.y <= menu.size.y))
	await _shot("1_menu")

	# ── enter slot 3 (the manager adds the scene on the lobby only: add it here like showFeature)
	_send(PacketId.SLOT_THREE_ENTER, _enterBody)
	var sd := SlotThreeData.getInstance()
	_check("enter: bets", sd.getMilestone() != null and sd.getMilestone().getListGoldBet().size() == 4)
	_check("enter: all-in = my gold", sd.getMilestone().getListGoldBet()[3] == 2000000.0)
	_check("enter: rewards / icons", sd.getListReward().size() == 18 and sd.getListIconId().size() == 12)
	await get_tree().process_frame
	_check("menu closed on enter", MiniGameManager.getInstance().getMenu() == null)
	var scene := OracleSphereScene.new()
	scene.name = SlotThreeManager.LAYER_NAME
	_screen.add_child(scene)
	scene.show_popup()
	await _wait(0.5)
	_check("scene registered", SlotThreeManager.getInstance().getScene() == scene)
	_check("gold label", (scene.ui("_txtGold") as Label).text == "2,000,000")
	_check("bet label = 1,000", (scene.ui("_txtGoldBet") as Label).text == "1,000")
	_check("decrease disabled at min", (scene.ui("_btnDecreaseBet") as BaseButton).disabled)
	_check("jackpot text", (scene.ui("_txtJackpotPrize") as HtmlText).getPlainString().contains("29,000"))
	await _shot("2_slot3")

	scene._onBtnIncreaseGoldBetClicked()
	_check("bet up -> 10,000", (scene.ui("_txtGoldBet") as Label).text == "10,000")
	scene._onBtnDecreaseGoldBetClicked()

	# ── lose
	scene._onTouchBtnSpinBegan()
	scene._onTouchBtnSpinEnded()  # a tap (holding 0.5 s would switch to auto spin)
	_check("spinning", scene._isRunning)
	_send(PacketId.SLOT_THREE_TURN, _spinBody(0, 0, 0))
	_check("gold spent", me["gold"] == 1999000.0)
	await _wait(3.5)
	_check("lose: speech shows miss", (scene.ui("_imgSpeech") as Control).visible)
	_check("lose: run ended", not scene._isRunning)
	await _shot("3_lose")

	# ── small reward x3 (rose): coins + exp fly, prize in the speech
	scene._onTouchBtnSpinBegan()
	scene._onTouchBtnSpinEnded()  # a tap (holding 0.5 s would switch to auto spin)
	_send(PacketId.SLOT_THREE_TURN, _spinBody(1, 2000, 3))
	await _wait(3.2)
	_check("x3 rose icons", scene._icon1Id == 1 and scene._icon2Id == 1 and scene._icon3Id == 1)
	await _wait(1.5)
	_check("rose: gold back", me["gold"] == 1998000.0 + 2000)
	_check("rose: run ended", not scene._isRunning)

	# ── x3 board (dragon, icon 11): result layer animation then the board
	scene._onTouchBtnSpinBegan()
	scene._onTouchBtnSpinEnded()  # a tap (holding 0.5 s would switch to auto spin)
	_send(PacketId.SLOT_THREE_TURN, _spinBody(11, 22000, 3))
	await _wait(3.3)
	_check("x3: result layer visible", scene._resultLayer.visible)
	await _shot("4_result_x3")
	var found := false
	for i in 40:
		await _wait(0.1)
		if scene.get_node_or_null("SlotThreeBoard"):
			found = true
			break
	_check("x3: dragon board shown", found)
	await _wait(0.6)
	await _shot("5_board")
	await _wait(6)
	_check("board removed + run ended", scene.get_node_or_null("SlotThreeBoard") == null and not scene._isRunning)

	# ── jackpot board (spine)
	var board := SlotThreeBoard.createById(12)
	scene.add_child(board)
	board.position = GameUtils.toLocal(scene, GameUtils.getWinSize(scene) * 0.5)  # like showRewardBoard
	board.setPrize(5000000)
	board.show_board()
	await _wait(1.0)
	_check("jackpot board prize", board._txtPrize.text == "5,000,000")
	await _shot("6_jackpot")
	board.queue_free()

	# ── jackpot info counts up
	_send(PacketId.SLOT_THREE_JACKPOT, func(b: StreamPeerBuffer): b.put_double(6000000))
	await _wait(2.5)
	_check("jackpot counted up", (scene.ui("_txtJackpotPrize") as HtmlText).getPlainString().contains("30,000"))

	# ── x2 exp item answer
	ItemsManager.getInstance().addItemInventoryAmount(ItemConstants.ITEM_ID.X2EXP, 3, -1, true)
	scene._itemSkill.setQuantity(3)
	var now := SystemModule.getInstance().getTimeServer() / 1000.0
	SlotThreeNetworkHandler.getInstance().onGameMessage(PacketId.MINIGAME_USE_ITEM, _packet(PacketId.MINIGAME_USE_ITEM,
		func(b: StreamPeerBuffer):
			b.put_32(1); b.put_32(41); b.put_32(ItemConstants.ITEM_ID.X2EXP); b.put_32(1); b.put_32(int(now) + 60)))
	await get_tree().process_frame
	_check("item used: quantity 2 + countdown", scene._itemSkill.quantity == 2 and scene._itemSkill._counting)

	# ── tutorial
	scene._onLayoutHelpPressed()
	await _wait(0.6)
	var tut := scene.get_node_or_null("info_layer") as SlotThreeTutorialPopup
	_check("tutorial prizes", tut != null and (tut.ui("_txtPrizeIcon_1") as Label).text == "x2")
	var tj: Label = tut.ui("_txtTutJackpot") if tut else null
	_check("tutorial jackpot text drawn", tj != null and tj.is_visible_in_tree() and tj.text.length() > 10)
	_check("tutorial list", tut != null and tut._scroll != null and tut._scroll.get_item_count() > 5)
	await _shot("7_tutorial")

	# ── leave
	scene.hide_popup()
	await _wait(0.8)
	_check("scene removed", not is_instance_valid(scene) and SlotThreeManager.getInstance().getScene() == null)
	_screen.queue_free()
	return _fail
