## Replaced items offline: PROPHECY_CONVERT_BUFF (2 old buffs -> 1 new) and EXCHANGE_SKIN (1 upgrade, 1 exchange,
## rewards) before the first lobby enter -> the replace popup in the queue, then the skin exchange popup.
## Run: godot --path . res://tests/runner.tscn -- res://tests/scene/test_replace_items.gd [shot_dir]
extends Node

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


static func _proto(cmd: int, body: PackedByteArray) -> PackedByteArray:
	var b := PackedByteArray([1, cmd >> 8, cmd & 255, 0])
	var n := PackedByteArray()
	n.resize(4)
	n.encode_s32(0, body.size())
	return b + n + body


func _gunSkins() -> Array:
	var ids := []
	for c in ItemsManager.getInstance().getItemsConfigByCategories([ItemConstants.CATEGORY.GUN_SKIN]) if ItemsManager.getInstance().has_method(&"getItemsConfigByCategories") else []:
		ids.append(c.getId() if c.has_method(&"getId") else c.getID())
	return ids


func run() -> int:
	var args := OS.get_cmdline_user_args()
	_shots = args[1] if args.size() > 1 else ""
	var lm := LobbyModule.getInstance()
	lm.getMyUserInfo()["userId"] = 785000 + randi() % 1000
	lm.getMyUserInfo()["level"] = 120
	lm.getData()["timesEnterMenu"] = 0
	var net := ReplaceItemsManager.getInstance().getNetwork()
	var conv := Proto.encode("prophecy.ResponseConvertBuff", {"convertInfos": [
		{"fromItem": {"itemId": IID.BUFF_25, "amount": 2}, "toItem": {"itemId": IID.BUFF_50, "amount": 1}},
		{"fromItem": {"itemId": IID.BUFF_25, "amount": 1}, "toItem": {"itemId": IID.BUFF_50, "amount": 1}}]})
	_check("convert handled", net.onGameMessage(ProtoCmd.PROPHECY_CONVERT_BUFF, _proto(ProtoCmd.PROPHECY_CONVERT_BUFF, conv)))
	var m := ReplaceItemsManager.getInstance()
	_check("merged: 3 old, 2 new", m.getItemsRemoved().size() == 1 and m.getItemsRemoved()[0].getAmount() == 3 and m.getItemsReceived()[0].getAmount() == 2)
	var skins := _gunSkins()
	var a: int = skins[0] if skins.size() > 0 else 30001
	var b: int = skins[1] if skins.size() > 1 else 30002
	var ex := Proto.encode("exchange_skin.ResponseInfo", {
		"upgrades": [{"source": {"itemId": a, "amount": 1}, "target": {"itemId": b, "amount": 30}}],
		"exchanges": [{"source": {"itemId": b, "amount": 1}, "target": {"itemId": a, "amount": 7}}],
		"rewards": [{"itemId": IID.GOLD, "amount": 200000}]})
	net.onGameMessage(ProtoCmd.EXCHANGE_SKIN, _proto(ProtoCmd.EXCHANGE_SKIN, ex))
	ScreenMgr.registerScreen(ScreenMgr.SCREEN_ID.LOBBY, func(): return LobbyLayer.new())
	ScreenMgr.viewScreenById(ScreenMgr.SCREEN_ID.LOBBY)
	await get_tree().create_timer(1.6).timeout
	var lobby := get_tree().current_scene
	var rp := lobby.get_node_or_null("replaceItemsPopup") as ReplaceItemsPopup
	_check("replace popup", rp != null and rp.getRemovedWidgets().size() == 1 and rp.getRewardWidgets().size() == 1)
	_check("seen: data cleared", not m.canPopup())
	var ep := lobby.get_node_or_null(ExchangeSkinPopup.POPUP_NAME) as ExchangeSkinPopup
	_check("exchange popup after the queue started", ep != null and ep.getSkins().size() == 2 and ep.getRewards().size() == 1)
	if ep:
		ep.visible = false
	await _shot("replace_items")
	if ep:
		ep.visible = true
	if rp:
		rp.toClose()
		await get_tree().create_timer(1.0).timeout
	await _shot("exchange_skin")
	return _fail
