## Live (sandbox) check that the room item bar follows the server: log in (user 137), join the normal map, switch to a
## super mode whose items cost more than 1 a use, use an item, quick buy x(cost), and after each step ask the
## server's inventory (INVENTORY_LIST) and compare it with the bar / ItemsManager. Prints the raw INGAME_USE_ITEM /
## MEDAL_SHOP_BUY_ITEM answers. Spends shells (medal) on the quick buy: sandbox only.
## Run: godot --headless --path . res://tests/runner.tscn -- res://tests/scene/live_room_item_sync.gd [user_id]
extends Node

const DEFAULT_USER := 137
const ID := ItemConstants.ITEM_ID

var _fail := 0
var _log: Array = []  # [ms, id, info]
var _invCount := 0
var _serverInv := {}  # itemId -> quantity (the last INVENTORY_LIST)


func _check(name: String, ok: bool) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok:
		_fail += 1


func _waitFor(cond: Callable, timeout: float) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await get_tree().create_timer(0.1).timeout
		t += 0.1
	return cond.call()


## records the item packets (registered before the real handlers, never consumes them)
class Spy extends RootNetworkHandler:
	var owner_test = null

	func onGameMessage(id: int, data: PackedByteArray) -> bool:
		match id:
			PacketId.INGAME_USE_ITEM:
				var c := RoomPackets.CmdReceiveIngameUseItem.new(data)
				owner_test._log.append([Time.get_ticks_msec(), "USE_ITEM", "result=%d user=%d item=%d itemAmount=%d" % [c.result, c.userId, c.itemId, c.itemAmount]])
			PacketId.MEDAL_SHOP_BUY_ITEM:
				var b := MedalShopModule.BuyMedalShopItemResponse.new(data)
				owner_test._log.append([Time.get_ticks_msec(), "BUY", "code=%d shopId=%d amount=%d" % [b.returnCode, b.itemId, b.amount]])
			PacketId.INVENTORY_LIST:
				owner_test._invCount += 1
				owner_test._log.append([Time.get_ticks_msec(), "INVENTORY_LIST", ""])
			PacketId.INGAME_ZONE_INFO_NEW, PacketId.INGAME_OPEN_BOMB, PacketId.INGAME_SUPER_MODE_CHANGE:
				owner_test._log.append([Time.get_ticks_msec(), PacketId.getMessageName(id), ""])
		return false


func _dumpLog() -> void:
	for l in _log:
		print("  PKT %d %s %s" % l)
	_log.clear()


## the server's inventory now (INVENTORY_LIST -> ItemsManager, read right after it lands)
func _askServer(itemId: int) -> float:
	var n := _invCount
	LobbyModule.getInstance().sendUpdateInventory()
	await _waitFor(func(): return _invCount > n, 5.0)
	await get_tree().process_frame
	return ItemsManager.getInstance().getItemAmount(itemId)


func _bar(room: RoomScene, itemId: int) -> float:
	var b: ButtonItemSkill = room.guiSkillItemList.getSkillById(itemId)
	return b.getAmount() if b else -1.0


func run() -> int:
	if not FileAccess.file_exists("res://config_env.json") or GC.isLocal() or GC.isLive():
		print("SKIP: needs config_env.json pointing to dev/sandbox")
		return 0
	var args := OS.get_cmdline_user_args()
	var userId := int(args[1]) if args.size() > 1 else DEFAULT_USER
	var spy := Spy.new()
	spy.owner_test = self
	Net.addHandler(spy)
	add_child(load("res://scenes/main.tscn").instantiate())
	_check("login screen", await _waitFor(func(): return get_tree().current_scene is LoginScene, 5.0))
	GC.LOGIN_USER_ID = userId
	LoginManager.loginWithID(userId)
	_check("lobby", await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 15.0))
	if not get_tree().current_scene is LobbyLayer:
		return _fail
	var lobby: LobbyLayer = get_tree().current_scene
	await get_tree().create_timer(2.5).timeout
	lobby._funcsQueue.clear()
	# 5 x2 exp + shells for the quick buy (sandbox cheats)
	if ItemsManager.getInstance().getItemAmount(ID.X2EXP) < 5:
		CheatModule.getInstance().addItem(ID.X2EXP, 5)
	if float(LobbyModule.getInstance().getMyUserInfo().get("medal", 0)) < 2000:
		CheatModule.getInstance().addMedal(5000)
	await get_tree().create_timer(3.0).timeout
	var info := LobbyModule.getInstance().getMyUserInfo()
	print("  user gold=%s medal=%s" % [info.get("gold"), info.get("medal")])
	for it in ItemsManager.getInstance().getItemsInventoryByCategory(ItemConstants.CATEGORY.FREEMODE, false):
		print("  inv ", it.getId(), " x", it.getAmount())
	var mapId := RoomConstants.ROOM_TYPE.NORMAL
	lobby._onBtnMapClicked(mapId)
	await get_tree().create_timer(0.6).timeout
	lobby._onBtnPlayClicked()
	_check("room", await _waitFor(func(): return get_tree().current_scene is RoomScene, 10.0))
	var room = get_tree().current_scene
	if not room is RoomScene:
		Net.disconnectServer()
		return _fail
	await _waitFor(func(): return room.myGun != null, 20.0)
	await get_tree().create_timer(2.0).timeout
	_dumpLog()
	var rm := RoomModule.getInstance()
	print("  modes ", rm.listSuperMode, " config ", rm.superModeConfig, " rate ", rm.superModeUseRate)
	print("  guns ", rm.gunList.map(func(g): return g["gunPower"]), " my gun ", room.myGun.gunId, " gold ", room.myGun.userInfo.get("gold"))
	# a super mode config whose cost is > 1 and that I can afford
	var gold: float = room.myGun.userInfo.get("gold", 0)
	var pick = null
	if rm.superModeConfig:
		for c in rm.superModeConfig["configs"]:
			if c["itemNeed"] >= 2 and c["goldMin"] <= gold and (pick == null or c["goldMin"] < pick["goldMin"]):
				pick = c
	print("  pick ", pick)
	if pick == null:
		print("SKIP: no affordable super mode config")
		room._room.sendIngameLeaveZone(true)
		Net.disconnectServer()
		return _fail
	var gid := rm.getGunClientID(pick["gunUnlocked"])
	if room.myGun.gunId != gid:
		rm.doChangeGun(gid)
		await get_tree().create_timer(1.5).timeout
	var modeIdx := -1
	for i in rm.listSuperMode.size():
		if int(rm.listSuperMode[i]) == int(pick["modesUnlocked"]) or i == int(pick["modesUnlocked"]):
			modeIdx = i
	rm.changeSuperMode(int(pick["modesUnlocked"]))
	await _waitFor(func(): return room.myGun._superModeId > 0, 5.0)
	await get_tree().create_timer(1.0).timeout
	print("  super mode id ", room.myGun._superModeId, " gun ", room.myGun.gunId, " power ", room.myGun.getPower())
	_dumpLog()
	# the item to use: one of the super mode items on the bar with enough for a use
	var itemId := -1
	for id in rm.superModeConfig["items"]:
		var b: ButtonItemSkill = room.guiSkillItemList.getSkillById(id)
		if b and b.item.enoughAmount() and id in [ID.TRACKER, ID.X2EXP, ID.FREEZE, ID.SPEED_UP, ID.ANTI_BOMB]:
			itemId = id
			break
	var per := rm.getMyNumItemPerUse(itemId if itemId > 0 else ID.TRACKER)
	print("  item ", itemId, " per use ", per)
	var srv := await _askServer(itemId if itemId > 0 else ID.TRACKER)
	print("  start: bar=%s server=%s" % [_bar(room, itemId), srv])
	if itemId > 0:
		room.guiSkillItemList.getSkillById(itemId).useItem(false)
		await get_tree().create_timer(2.0).timeout
		var barAfterUse := _bar(room, itemId)
		var imAfterUse := ItemsManager.getInstance().getItemAmount(itemId)
		_dumpLog()
		srv = await _askServer(itemId)
		print("  after use: bar=%s itemsManager=%s server=%s" % [barAfterUse, imAfterUse, srv])
		_check("use: bar == server", barAfterUse == srv)
		_check("use: inventory == server", imAfterUse == srv)
	# quick buy x(per) of the item (or the tracker)
	var buyId := itemId if itemId > 0 else ID.TRACKER
	MedalShopModule.getInstance().sendMedalShopInfoRequest(MedalShopData.FROM_FREEMODE)
	await get_tree().create_timer(1.5).timeout
	var shop = null
	for s in MedalShopData.getInstance().getListItems():
		if s.getItemId() == buyId:
			shop = s
	if shop:
		var barB := _bar(room, buyId)
		MedalShopQuickBuyPopup.showPopup(room)
		await get_tree().create_timer(1.0).timeout
		var qb = MedalShopQuickBuyPopup.getCurrent()
		print("  quick buy popup ", qb != null, " shop ", shop.getId(), " price ", shop.getPrice(), " unit ", shop.getPriceUnit())
		MedalShopModule.getInstance().sendBuyMedalShopItemRequest(shop.getId(), per)
		await get_tree().create_timer(3.0).timeout
		var barAfterBuy := _bar(room, buyId)
		var imAfterBuy := ItemsManager.getInstance().getItemAmount(buyId)
		_dumpLog()
		srv = await _askServer(buyId)
		print("  buy x%d: bar %s -> %s itemsManager=%s server=%s" % [per, barB, barAfterBuy, imAfterBuy, srv])
		_check("buy: bar == server", barAfterBuy == srv)
		if qb and is_instance_valid(qb):
			qb.queue_free()
	else:
		print("  no shop item for ", buyId)
	await get_tree().create_timer(0.5).timeout
	print("  bar after the INVENTORY_LIST: ", _bar(room, buyId))
	_dumpLog()
	rm.changeSuperMode(RoomConstants.GunModeId.NORMAL)
	await get_tree().create_timer(1.0).timeout
	room._room.sendIngameLeaveZone(true)
	await _waitFor(func(): return get_tree().current_scene is LobbyLayer, 10.0)
	Net.disconnectServer()
	return _fail
